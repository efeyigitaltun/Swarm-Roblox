--!strict
-- Oyuncu profili: ProfileStore ile yükleme, oturum kilidi, otomatik kayıt, çıkışta kayıt, migration.
--
--   * Anahtar "Player_<UserId>"; profil UserId ile ilişkilendirilir (Roblox'un otomatik veri silme
--     isteği / RTBF için).
--   * Oturum kilidi: aynı profil iki sunucuda aynı anda açık olamaz. Yeni sunucu açınca eski sunucu
--     kendi oturumunu kaydedip kapatır (lobi -> run teleportunda olan budur). Eski sunucudaki oyuncu
--     hâlâ oradaysa atılır, böylece iki kopya oluşmaz.
--   * Otomatik kayıt ProfileStore'da (birkaç dakikada bir) + oyuncu çıkınca + sunucu kapanınca.
--   * Yüklenince önce migration (Data/Migrations), sonra eksik alanlar Default()'tan doldurulur
--     (Reconcile). Profil bu sunucunun şemasından yeniyse oyuncu atılır, veri değiştirilmez.
--   * Studio: varsayılan olarak sahte (mock) DataStore kullanılır, gerçek veriye dokunulmaz.
--     Gerçek DataStore ile denemek için Workspace "SwarmUseRealData" = true (Studio'da API erişimi açık olmalı).
--
-- Diğer servisler profile sadece buradan erişir: GetData, WaitForData, OnLoaded.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Schema = require(ServerScriptService.Server.Data.Schema)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local migrate = require(ServerScriptService.Server.Data.Migrations)

local STORE_NAME = "PlayerProfiles" -- DataStore adı; ASLA değişmez (değişirse herkesin verisi sıfırlanır)

type Profile = ProfileStore.Profile<Schema.Profile>
type LoadedCallback = (player: Player, data: Schema.Profile) -> ()

local DataService = {
	Name = "DataService",
}

local store: any
local profiles: { [Player]: Profile } = {}
local loadedCallbacks: { LoadedCallback } = {}

local function keyOf(userId: number): string
	return `Player_{userId}`
end

local function useMock(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("SwarmUseRealData") ~= true
end

-- Kayıttaki ID'ler oyunda artık yoksa (içerik kaldırıldı) profili oynanabilir tutar.
-- Veriyi silmez: sahip olunan listeler korunur, sadece kuşanılı olan geçerli birine döner.
local function repair(data: Schema.Profile)
	-- Run'da kart olarak sadece sahip olunan silahlar çıkar: başlangıç silahları herkeste olmalı.
	for _, weaponId in Config.Account.StartingWeapons do
		if table.find(data.OwnedWeapons, weaponId) == nil then
			table.insert(data.OwnedWeapons, weaponId)
		end
	end
	local equipped = data.EquippedWeapon
	if Config.Weapons[equipped] == nil or table.find(data.OwnedWeapons, equipped) == nil then
		data.EquippedWeapon = Config.Account.StartingEquippedWeapon
	end
	if data.EquippedSoul and (Config.Souls[data.EquippedSoul] == nil or data.Souls[data.EquippedSoul] == nil) then
		data.EquippedSoul = nil
	end
end

local function onPlayerAdded(player: Player)
	local source = if useMock() then store.Mock else store
	local profile = source:StartSessionAsync(keyOf(player.UserId), {
		-- Oyuncu yüklenirken çıkarsa beklemeyi bırak.
		Cancel = function()
			return player.Parent ~= Players
		end,
	}) :: Profile?
	if profile == nil then
		if player.Parent == Players then
			player:Kick(Text.GetFor(player, "UI.Data.LoadFailed"))
		end
		return
	end

	profile:AddUserId(player.UserId)
	local ok, err = pcall(migrate, profile.Data)
	if not ok then
		warn(`[Data] {player.UserId} migration başarısız: {err}`)
		-- Veriye dokunmadan bırak. (Daha yeni bir sunucu sürümünün yazdığı profil olabilir.)
		profile:EndSession()
		if player.Parent == Players then
			player:Kick(Text.GetFor(player, "UI.Data.NewerVersion"))
		end
		return
	end
	profile:Reconcile()
	repair(profile.Data)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(Text.GetFor(player, "UI.Data.SessionEnded"))
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	print(
		`[Data] {keyOf(player.UserId)} yüklendi (oturum {profile.SessionLoadCount}, şema v{profile.Data.SchemaVersion})`
	)
	DataService:PublishCurrency(player)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile.Data)
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Para birimlerini istemciye gösterir: oyuncunun "Gold", "RollTickets", "ReviveStones" ve "Chests" (toplam açılmamış) nitelikleri (sadece gösterim,
-- sunucu bunları okumaz). Gold'u veya RollTickets'ı değiştiren servis değişiklikten sonra çağırır.
function DataService.PublishCurrency(_self: typeof(DataService), player: Player)
	local profile = profiles[player]
	if profile then
		player:SetAttribute("Gold", profile.Data.Gold)
		player:SetAttribute("RollTickets", profile.Data.RollTickets)
		player:SetAttribute("ReviveStones", profile.Data.ReviveStones)
		local chests = 0
		for _, count in profile.Data.Chests do
			chests += count
		end
		player:SetAttribute("Chests", chests)
	end
end

-- Yüklenmiş profil verisi; yüklenmediyse nil. Dönen tabloyu değiştirmek kaydedilir.
-- Para/ödül gibi değişiklikleri yapan servis değeri sunucuda hesaplar (istemciden asla).
function DataService.GetData(_self: typeof(DataService), player: Player): Schema.Profile?
	local profile = profiles[player]
	return if profile and profile:IsActive() then profile.Data else nil
end

-- Profil yüklenene kadar bekler (en fazla timeout sn). Oyuncu çıkarsa veya süre dolarsa nil.
function DataService.WaitForData(self: typeof(DataService), player: Player, timeout: number?): Schema.Profile?
	local deadline = os.clock() + (timeout or 30)
	while player.Parent == Players and os.clock() < deadline do
		local data = self:GetData(player)
		if data then
			return data
		end
		task.wait(0.1)
	end
	return nil
end

-- Profil her yüklendiğinde (oyuncu sunucuya girince) çağrılır.
function DataService.OnLoaded(_self: typeof(DataService), callback: LoadedCallback)
	table.insert(loadedCallbacks, callback)
end

-- Değişikliği hemen DataStore'a yazdırır (ör. satın almadan sonra). Normalde gerekmez.
function DataService.Save(_self: typeof(DataService), player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Profili hemen kaydettirir ve isSaved(LastSavedData) true olana kadar bekler (satın alma onayı).
-- Oturum biterse false döner. ProfileStore belgelerindeki Developer Product deseni.
function DataService.SaveConfirmed(_self: typeof(DataService), player: Player, isSaved: (any) -> boolean): boolean
	local profile = profiles[player]
	while profile and profile:IsActive() do
		if isSaved(profile.LastSavedData) then
			return true
		end
		local lastSaved = profile.LastSavedData
		profile:Save()
		if profile.LastSavedData == lastSaved then
			profile.OnAfterSave:Wait()
		end
		if isSaved(profile.LastSavedData) then
			return true
		end
		if profile:IsActive() then
			task.wait(10)
		end
	end
	return false
end

-- Profil son başarılı kayıttaki hali (satın alma onayı için: PurchaseGranted ancak bu
-- tabloda görünce dönülür).
function DataService.GetLastSavedData(_self: typeof(DataService), player: Player): Schema.Profile?
	local profile = profiles[player]
	return if profile then profile.LastSavedData else nil
end

function DataService:Init()
	store = ProfileStore.New(STORE_NAME, Schema.Default())
end

function DataService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		profiles[player] = nil
		if profile then
			profile:EndSession() -- kaydeder ve kilidi bırakır
		end
	end)
	-- Sunucu kapanışında ProfileStore açık oturumları kendisi kaydeder.
end

return DataService
