--!strict
-- Lobi bölgeleri (Config/Lobby Zones): Soul Tapınağı, Mağaza, Envanter, Sandık Açma, Ödül Köşesi ...
--   * Oyuncu yuvarlağın içine girince bağlı ekran açılır, çıkınca kapanır.
--   * bind: sağdaki menü düğmesi oyuncuyu bölgeye ışınlatır (Remotes.ZoneTeleport; ışınlamayı sunucu
--     yapar). Oyuncu zaten içindeyse ya da bölge yoksa düğme ekranı doğrudan açar/kapar.
--   * watch: sadece girince aç / çıkınca kapat; menü düğmesi ekranı her yerde açmaya devam eder.
-- Bölgenin yeri sunucudan ReplicatedStorage'ın "LobbyZone_<Id>" niteliğiyle gelir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local CHECK_INTERVAL = 0.25 -- sn; bölge kontrolü (her kare gerekmez)
local RADIUS = Config.Lobby.ZoneRadius
local FULL_SCREEN_LEAVE = 3 -- kat

type Binding = {
	Id: string,
	Frame: GuiObject,
	Inside: boolean,
	LeaveRadius: number, -- içerideyken bundan uzağa gidince kapanır
}

local localPlayer = Players.LocalPlayer
local bindings: { Binding } = {}
local running = false

local LobbyZones = {}

local function zonePosition(id: string): Vector3?
	local value = ReplicatedStorage:GetAttribute(`LobbyZone_{id}`)
	return if typeof(value) == "Vector3" then value else nil
end

local function playerPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character.PrimaryPart
	return root and root.Position
end

local function isInside(id: string, position: Vector3?, radius: number): boolean
	local center = zonePosition(id)
	if center == nil or position == nil or ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
		return false
	end
	local dx, dz = position.X - center.X, position.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

local function check()
	local position = playerPosition()
	for _, binding in bindings do
		local inside = isInside(binding.Id, position, if binding.Inside then binding.LeaveRadius else RADIUS)
		if inside ~= binding.Inside then
			binding.Inside = inside
			binding.Frame.Visible = inside
		end
	end
end

local function startLoop()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			check()
		end
	end)
end

-- Ekranı bölgeye bağlar: içeri girince açılır, çıkınca kapanır; menü düğmesi bölgeye ışınlar.
-- fullScreen: oyuncu tam ekranda yürüyemez, kenarda durup hafifçe kayınca ekran kapanmasın diye çıkış sınırı geniş.
function LobbyZones.bind(id: string, frame: GuiObject, openButton: GuiButton, fullScreen: boolean?)
	local binding: Binding = {
		Id = id,
		Frame = frame,
		Inside = false,
		LeaveRadius = if fullScreen then RADIUS * FULL_SCREEN_LEAVE else RADIUS,
	}
	table.insert(bindings, binding)
	openButton.Activated:Connect(function()
		if zonePosition(id) == nil or isInside(id, playerPosition(), RADIUS) then
			frame.Visible = not frame.Visible
		else
			Remotes.ZoneTeleport:FireServer(id)
		end
	end)
	startLoop()
end

-- Ekranı bölgeye bağlar ama menü düğmesine dokunmaz (Envanter, Sandık, Günlük: düğme her yerde açar).
-- Aynı ekran birden çok bölgeye bağlanabilir (Envanter ve Sandık Açma aynı ekran).
function LobbyZones.watch(id: string, frame: GuiObject)
	table.insert(bindings, { Id = id, Frame = frame, Inside = false, LeaveRadius = RADIUS })
	startLoop()
end

return LobbyZones
