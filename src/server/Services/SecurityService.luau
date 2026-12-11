--!strict
-- Hile koruması (iş planı F2-11). Ayarlar Config/Security.
--
--   * Remote'lar: istemciden gelen her remote SecurityService:Guard ile bağlanır. Oyuncu başına
--     jeton kovasıyla hız sınırı uygulanır; sınırı aşan istek yok sayılır ve ihlal sayılır. İşleyici
--     pcall ile çalışır: bozuk argüman sunucuyu hata verdirmez. Argümanın tipi ve aralığı yine
--     işleyicide kontrol edilir (kural 1). Sadece sunucudan istemciye giden remote'lara gelen
--     istekler de yakalanır (kuyrukta birikmez) ve ihlal sayılır.
--   * Hız: karakterin yatay yer değiştirmesi WalkSpeed'e göre (sunucudaki değer; istemcinin
--     değiştirdiği WalkSpeed sunucuya gelmez) art arda aşılırsa oyuncu son geçerli yerine geri alınır.
--     Sunucunun kendi ışınlamaları (diriltme, hızlı katıl, run başı) AllowTeleport ile bildirilir.
--   * Pencere içinde çok fazla ihlal yapan oyuncu atılır.
-- Hasar, XP, altın gibi değerler zaten istemciden hiç alınmaz (kural 1); bunun için remote yoktur.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)

local SETTINGS = Config.Security

local SecurityService = {
	Name = "SecurityService",
}

type Bucket = { Tokens: number, Last: number }
type Motion = {
	Last: Vector3?,
	Valid: Vector3?,
	Time: number,
	Strikes: number,
	Target: Vector3?, -- sunucunun ışınladığı yer; istemci kabul edene kadar dolu
	GraceUntil: number?,
	Retries: number?,
}

local buckets: { [Player]: { [string]: Bucket } } = {}
local violations: { [Player]: { number } } = {}
local motion: { [Player]: Motion } = {}
local guarded: { [string]: boolean } = {}
local stats = { Dropped = 0, Errors = 0, Unexpected = 0, SpeedResets = 0, Kicks = 0 }
local accumulator = 0

local function violation(player: Player, reason: string)
	local list = violations[player]
	if list == nil then
		list = {}
		violations[player] = list
	end
	local now = os.clock()
	local times = list :: { number }
	while #times > 0 and now - times[1] > SETTINGS.ViolationWindow do
		table.remove(times, 1)
	end
	table.insert(times, now)
	if #times == 1 then
		-- Pencerede ilk ihlal: konsolu doldurmadan bir kez yaz.
		warn(`[Security] {player.Name}: {reason}`)
	end
	local limit = SETTINGS.KickAfterViolations
	if limit > 0 and #times >= limit and player.Parent == Players then
		stats.Kicks += 1
		warn(`[Security] {player.Name} atıldı: {#times} ihlal / {SETTINGS.ViolationWindow} sn ({reason})`)
		player:Kick(Text.GetFor(player, "UI.Security.Kicked"))
	end
end

-- Jeton kovası: Rate jeton/sn dolar, en fazla Burst.
local function allow(player: Player, name: string): boolean
	local limit = SETTINGS.Remotes[name]
	if limit == nil then
		return false
	end
	local perPlayer = buckets[player]
	if perPlayer == nil then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = (perPlayer :: { [string]: Bucket })[name]
	if bucket == nil then
		bucket = { Tokens = limit.Burst, Last = now }
		(perPlayer :: { [string]: Bucket })[name] = bucket
	end
	local b = bucket :: Bucket
	b.Tokens = math.min(limit.Burst, b.Tokens + (now - b.Last) * limit.Rate)
	b.Last = now
	if b.Tokens < 1 then
		return false
	end
	b.Tokens -= 1
	return true
end

-- İstemciden gelen remote'u korumalı bağlar. name = Remotes'taki ad (Config.Security.Remotes anahtarı).
function SecurityService.Guard(
	_self: typeof(SecurityService),
	remote: RemoteEvent,
	name: string,
	handler: (player: Player, ...unknown) -> ()
)
	assert(SETTINGS.Remotes[name], `[Security] {name} için Config.Security.Remotes'ta sınır yok`)
	guarded[name] = true
	remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
		if not allow(player, name) then
			stats.Dropped += 1
			violation(player, `{name} hız sınırı aşıldı`)
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			stats.Errors += 1
			warn(`[Security] {name} işleyicisi hata verdi ({player.Name}): {err}`)
		end
	end)
end

-- Sunucunun kendisi oyuncuyu ışınladı: hız kontrolü yeni yerden başlar.
-- target verilirse: karakteri istemci yönettiği için ışınlanma istemciye gecikmeyle ulaşır ve o arada
-- istemci eski konumu göndermeye devam eder. Bu eski konum "son geçerli yer" sayılırsa hız kontrolü
-- oyuncuyu ışınlandığı yerden eski yerine geri atar (run başında lobiye düşme). Bu yüzden
-- TeleportGrace boyunca hedefin uzağındaki konumlar yok sayılır; istemci hâlâ kabul etmediyse
-- oyuncu hedefe yeniden konur.
function SecurityService.AllowTeleport(_self: typeof(SecurityService), player: Player, target: Vector3?)
	if target == nil then
		motion[player] = nil
		return
	end
	motion[player] = {
		Last = target,
		Valid = target,
		Time = os.clock(),
		Strikes = 0,
		Target = target,
		GraceUntil = os.clock() + SETTINGS.TeleportGrace,
		Retries = 0,
	}
end

-- Test ve hata ayıklama için sayaçlar.
function SecurityService.GetStats(_self: typeof(SecurityService)): { [string]: number }
	local copy = table.clone(stats)
	local players = 0
	for _ in violations do
		players += 1
	end
	copy.PlayersWithViolations = players
	return copy
end

local function checkSpeed(player: Player, now: number)
	local character = player.Character
	local root = character and character.PrimaryPart
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		motion[player] = nil
		return
	end
	local position = root.Position
	local state = motion[player]
	local target = state and state.Target
	if state and target then
		local dx, dz = position.X - target.X, position.Z - target.Z
		if dx * dx + dz * dz <= SETTINGS.TeleportDistance * SETTINGS.TeleportDistance then
			-- İstemci ışınlanmayı kabul etti: kontrol buradan devam eder.
			state.Target, state.GraceUntil = nil, nil
			state.Last, state.Valid, state.Time, state.Strikes = position, position, now, 0
		elseif now >= (state.GraceUntil or 0) then
			local retries = (state.Retries or 0) + 1
			if retries > SETTINGS.TeleportRetries then
				-- Vazgeç: oyuncu nerede ise oradan devam (sonsuz döngüye girmesin).
				warn(`[Security] {player.Name} ışınlanmayı kabul etmedi, bulunduğu yerden devam`)
				state.Target, state.GraceUntil = nil, nil
				state.Last, state.Valid, state.Time, state.Strikes = position, position, now, 0
			else
				state.Retries = retries
				state.GraceUntil = now + SETTINGS.TeleportGrace
				character:PivotTo(CFrame.new(target) * root.CFrame.Rotation)
			end
		end
		return
	end
	if state == nil or state.Last == nil then
		motion[player] = { Last = position, Valid = position, Time = now, Strikes = 0 }
		return
	end
	local last = state.Last :: Vector3
	local dt = now - state.Time
	local dx, dz = position.X - last.X, position.Z - last.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	local allowed = humanoid.WalkSpeed * dt * SETTINGS.SpeedTolerance + SETTINGS.SpeedSlack
	state.Last = position
	state.Time = now
	if distance <= allowed then
		state.Strikes = 0
		state.Valid = position
		return
	end
	state.Strikes += 1
	local teleported = distance > allowed + SETTINGS.TeleportDistance
	if (teleported or state.Strikes >= SETTINGS.SpeedStrikes) and state.Valid then
		stats.SpeedResets += 1
		violation(player, `hız aşımı ({math.floor(distance / dt)} stud/sn, izin {humanoid.WalkSpeed})`)
		local valid = state.Valid :: Vector3
		character:PivotTo(CFrame.new(valid) * root.CFrame.Rotation)
		state.Last = valid
		state.Strikes = 0
	end
end

local function onHeartbeat(dt: number)
	accumulator += dt
	if accumulator < SETTINGS.SpeedCheckInterval then
		return
	end
	accumulator = 0
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		checkSpeed(player, now)
	end
end

function SecurityService:Init() end

function SecurityService:Start()
	-- Korumasız kalan remote'lar (sunucudan istemciye gidenler): gelen istek ihlaldir.
	-- SERVICE_ORDER'da en sonda olduğu için diğer servisler Guard'ı çoktan çağırmıştır.
	for name, remote in Remotes :: { [string]: Instance } do
		if not guarded[name] and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
			(remote :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
				stats.Unexpected += 1
				violation(player, `beklenmeyen remote: {name}`)
			end)
		end
	end
	RunService.Heartbeat:Connect(onHeartbeat)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		violations[player] = nil
		motion[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			motion[player] = nil
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			motion[player] = nil
		end)
	end
end

return SecurityService
