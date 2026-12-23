--!strict
-- Oyuncu statları: taban + kart + ekipman + Soul, tavanlarla (shared/Stats/StatCalculator).
--
--   * Her kaynak ayrı tutulur; bir kaynak değişince toplam bir kez yeniden hesaplanır ve önbelleğe
--     yazılır. Sıcak döngü (silah, hasar, orb) sadece önbelleği okur.
--   * Kaynakları kim verir:
--       Cards     -> ProgressionService (run içindeki pasif kartlar; run bitince sıfırlanır)
--       Equipment -> EquipmentService (kuşanılan item'lar)
--       Soul      -> profil: EquippedSoul ve Tier'ı (DataService yükleyince); SetSoul ile de değişir
--       Tree      -> PassiveTreeService (açılmış pasif ağaç düğümleri)
--   * Karaktere uygulanan statlar: MaxHealth -> Humanoid.MaxHealth (can oranı korunur),
--     MoveSpeed -> Humanoid.WalkSpeed (Core/PlayerSpeed; taban hız lobide ve run'da farklı).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(ServerScriptService.Server.Services.DataService)
local PlayerSpeed = require(ServerScriptService.Server.Core.PlayerSpeed)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local StatCalculator = require(ReplicatedStorage.Shared.Stats.StatCalculator)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)
local Types = require(ReplicatedStorage.Shared.Types)

type PlayerStats = {
	Sources: { [Types.StatSource]: Types.StatBonuses },
	Stats: Types.Stats,
	-- Antrenman alanında denenen Soul'un bonusları: varsa kuşanılan Soul'unkinin (Sources.Soul) yerine geçer.
	TrialSoul: Types.StatBonuses?,
	-- Süreli bonuslar (Soul yetenekleri, ctx.BuffPlayer): id -> bonus. Süreyi veren motor tutar.
	Buffs: { [string]: Types.StatBonuses }?,
}

local StatService = {
	Name = "StatService",
}

local EMPTY: Types.StatBonuses = table.freeze({})
local BASE: Types.Stats = StatCalculator.Compute({})
local players: { [Player]: PlayerStats } = {}

local function applyToCharacter(player: Player, stats: Types.Stats)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	local maxHealth = stats.MaxHealth or 100
	if humanoid.MaxHealth ~= maxHealth then
		local ratio = if humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 1
		humanoid.MaxHealth = maxHealth
		humanoid.Health = math.clamp(maxHealth * ratio, if humanoid.Health > 0 then 1 else 0, maxHealth)
	end
	-- Sersemletilmiş oyuncu (SwarmService StunPlayer) süre bitene kadar durur; hızı orada geri verilir.
	local stunnedUntil = character:GetAttribute("StunnedUntil")
	if type(stunnedUntil) == "number" and os.clock() < stunnedUntil then
		humanoid.WalkSpeed = 0
	else
		humanoid.WalkSpeed = PlayerSpeed.Get(stats)
	end
end

local function recompute(player: Player, entry: PlayerStats)
	local list: { Types.StatBonuses } = {}
	for source, bonuses in entry.Sources do
		if source ~= "Soul" or entry.TrialSoul == nil then
			table.insert(list, bonuses)
		end
	end
	if entry.TrialSoul then
		table.insert(list, entry.TrialSoul)
	end
	for _, bonuses in entry.Buffs or {} do
		table.insert(list, bonuses)
	end
	entry.Stats = StatCalculator.Compute(list)
	applyToCharacter(player, entry.Stats)
end

local function entryOf(player: Player): PlayerStats
	local entry = players[player]
	if entry == nil then
		entry = { Sources = {}, Stats = BASE }
		players[player] = entry
	end
	return entry :: PlayerStats
end

-- Herkese açık API -------------------------------------------------------------------------

-- Oyuncunun hesaplanmış statları (önbellek; dondurulmuş tablo, değiştirmeyin).
function StatService.Get(_self: typeof(StatService), player: Player): Types.Stats
	local entry = players[player]
	return if entry then entry.Stats else BASE
end

-- Bir kaynağın bonuslarını değiştirir (nil = kaynağı kaldır). Toplam hemen yeniden hesaplanır.
function StatService.SetSource(
	_self: typeof(StatService),
	player: Player,
	source: Types.StatSource,
	bonuses: Types.StatBonuses?
)
	local entry = entryOf(player)
	entry.Sources[source] = if bonuses and next(bonuses) ~= nil then table.clone(bonuses) else nil
	recompute(player, entry)
end

function StatService.GetSource(_self: typeof(StatService), player: Player, source: Types.StatSource): Types.StatBonuses
	local entry = players[player]
	return entry and entry.Sources[source] or EMPTY
end

-- Kuşanılan Soul (nil = yok). Tier 1..#Tiers; Tier N'de 1..N bonusları toplanır.
function StatService.SetSoul(self: typeof(StatService), player: Player, soulId: string?, tier: number?)
	if soulId == nil then
		self:SetSource(player, "Soul", nil)
		return
	end
	assert(Config.Souls[soulId], `Bilinmeyen Soul: {soulId}`)
	self:SetSource(player, "Soul", StatCalculator.SoulBonuses(soulId, tier or 1))
end

-- Antrenman alanı: kuşanılan Soul'un statları yerine bunlar uygulanır (boş tablo = Soul'suz). nil = deneme bitti.
-- Kuşanılan Soul'un kaynağına dokunmaz; oyuncu bu sırada Soul değiştirirse deneme bitince yenisi geçerli olur.
function StatService.SetTrialSoul(_self: typeof(StatService), player: Player, bonuses: Types.StatBonuses?)
	if bonuses == nil and players[player] == nil then
		return -- oyuncu çıkmış
	end
	local entry = entryOf(player)
	entry.TrialSoul = bonuses
	recompute(player, entry)
end

-- Süreli bonus (nil = kalktı). Süreyi çağıran (Core/SoulRuntime) tutar.
function StatService.SetBuff(_self: typeof(StatService), player: Player, id: string, bonuses: Types.StatBonuses?)
	if bonuses == nil and players[player] == nil then
		return -- oyuncu çıkmış
	end
	local entry = entryOf(player)
	local buffs = entry.Buffs or {}
	buffs[id] = bonuses
	entry.Buffs = buffs
	recompute(player, entry)
end

function StatService:Init()
	SwarmService:SetBuffHandler(function(player, id, bonuses)
		self:SetBuff(player, id, bonuses)
	end)
	SwarmService:SetStatsProvider(function(player)
		local entry = players[player]
		return if entry then entry.Stats else BASE
	end)
	-- Run bitince kart bonusları sıfırlanır (ekipman ve Soul kalır).
	SwarmService:OnRunChanged(function()
		for player, entry in players do
			if entry.Sources.Cards then
				entry.Sources.Cards = nil
				recompute(player, entry)
			end
		end
	end)
end

function StatService:Start()
	DataService:OnLoaded(function(player, data)
		local soulId = data.EquippedSoul
		if soulId and data.Souls[soulId] then
			StatService:SetSoul(player, soulId, data.Souls[soulId].Tier)
		end
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			applyToCharacter(player, StatService:Get(player))
		end)
		if player.Character then
			applyToCharacter(player, StatService:Get(player))
		end
	end
	-- Studio'da lobi aynı sunucuda run'a (ve geri) dönüşür: taban hız değişir.
	ServerRole.Changed:Connect(function()
		for _, player in Players:GetPlayers() do
			applyToCharacter(player, StatService:Get(player))
		end
	end)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	-- HealthRegen (taban + pasif kart Regen): run sürerken saniyede bu kadar can yeniler; ölü karakter yenilenmez.
	local regenElapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		regenElapsed += dt
		if regenElapsed < 0.25 then
			return
		end
		local step = regenElapsed
		regenElapsed = 0
		if not SwarmService.Running or SwarmService.Paused then
			return
		end
		for player, entry in players do
			local regen = entry.Stats.HealthRegen or 0
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if regen > 0 and humanoid and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = math.min(humanoid.Health + regen * step, humanoid.MaxHealth)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		players[player] = nil
	end)
end

return StatService
