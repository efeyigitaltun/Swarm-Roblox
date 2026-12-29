--!strict
-- Lobi sunucusu: portallar ve run sunucusuna teleport.
--
--   * Her portal bir odadır (Config.Lobby.PortalRadius, XZ). Boş odaya giren lider ya da tek oyuncu
--     tuşa basmadan odanın sahibi olur ve ekranında oda penceresi açılır (RoomState): harita ve
--     zorluk seçer, "Başlat"a basar. Dolu odaya girmek için "Katıl"a (ProximityPrompt,
--     Config.Lobby.PortalPrompt) basılır. Alandan çıkan sıradan düşer, en fazla MaxPlayers. Sahip
--     çıkarsa sıradaki lider sahip olur. Başlatılınca geri sayım başlar; oda dolunca
--     FullCountdown'a kısalır; alan boşalınca oda sıfırlanır (zorluk Config'teki varsayılana döner).
--   * Geri sayım bitince portaldaki herkes TEK bir TeleportAsync çağrısıyla, yeni bir GUID'li
--     ayrılmış (reserved) sunucuya gider: aynı portaldaki oyuncular hep aynı run'da buluşur.
--   * Teleport başarısız olursa TeleportRetries kez artan beklemeyle tekrar denenir; yine olmazsa
--     portal açılır ve oyuncular tekrar sıraya girebilir.
--   * Studio'da teleport yoktur: geri sayım bitince run bu sunucuda başlar (MatchService:BeginLocalRun).
--
-- Lobi bölgeleri (Config.Lobby.Zones): Soul Tapınağı, Mağaza, Envanter, Sandık, Ödül Köşesi ...
-- yuvarlakları. İçine giren oyuncunun ekranı istemcide açılır (Util/LobbyZones); Soul ve Mağaza'nın
-- menü düğmesi ZoneTeleport ile oyuncuyu bölgeye ışınlar. Doğma noktası güneyde (Config.Lobby.SpawnPosition).
-- Portal görseli: Workspace.Lobby.Portals.<Id> (Kişi 3'ün modeli; kökü "Root" olan Model ya da Part).
-- Yoksa yer tutucu bir disk yaratılır. Durum yazısı portalın üstündeki "StatusLabel"a yazılır.
-- Lobi haritası (Config.Lobby.MapModelName, Workspace kökünde): lobide içindeki SpawnLocation doğma noktasıdır;
-- run sunucusunda harita ve istemci mesh modülü (MapClientModule) açılışta silinir.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Difficulty = require(ReplicatedStorage.Shared.Progression.Difficulty)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local DataService = require(ServerScriptService.Server.Services.DataService)
local MapService = require(ServerScriptService.Server.Services.MapService)
local MatchService = require(ServerScriptService.Server.Services.MatchService)
local PartyService = require(ServerScriptService.Server.Services.PartyService)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)

local SETTINGS = Config.Lobby
local UPDATE_INTERVAL = 0.25 -- sn; portal alanı kontrolü (her kare gerekmez)
local TELEPORT_TIMEOUT = 20 -- sn; bu sürede sunucudan çıkmayan oyuncular için portal yeniden açılır
local PORTAL_LABEL_HEIGHT = 6.5 -- stud; oda durum yazısının portal merkezinden yüksekliği
local PORTAL_LABEL_SIZE = UDim2.fromScale(11, 3.5) -- stud; pedler 12.3 aralıklı, yazılar birbirine girmesin

type PortalState = "Idle" | "Countdown" | "Teleporting"

type Portal = {
	Id: string,
	Position: Vector3,
	DefaultDifficulty: string, -- Config'teki; oda boşalınca buna döner
	Difficulty: string, -- odanın seçili zorluğu (sahip değiştirir)
	DifficultyName: string, -- zorluk adının anahtarı (Difficulty.Easy.Name)
	Map: string, -- odanın seçili haritası
	Owner: Player?, -- odayı açan (seçimi yapan) lider/tek oyuncu
	Started: boolean, -- sahip "Başlat"a bastı: geri sayım sürer
	SentState: string, -- odadakilere son gönderilen durum (aynısını tekrar göndermez)
	Prompt: ProximityPrompt?, -- "Katıl" istemi: sadece oda açıkken görünür
	Label: TextLabel?,
	Queue: { Player }, -- giriş sırasına göre
	State: PortalState,
	Deadline: number, -- geri sayımın bittiği an (os.clock)
	EndsAt: number?, -- aynı an, istemcinin geri sayımı için sunucu saatiyle (GetServerTimeNow)
	LastText: string,
}

local LobbyService = {
	Name = "LobbyService",
}

local portals: { Portal } = {}
local portalOf: { [Player]: Portal } = {} -- teleport bekleyen oyuncular dahil
local warnedAt: { [Player]: Portal } = {} -- kilitli portal uyarısı bu portal için gönderildi
local armed: { [Player]: Portal } = {} -- bu portalda "Katıl"a bastı (alandan çıkınca düşer)
local pendingDifficulty: { [Player]: string } = {} -- rehber: boş odaya gönderilen oyuncunun açacağı zorluk
local viewers: { [Player]: Portal } = {} -- odanın durumu gönderilen oyuncular (sahip ve odadakiler)
local accumulator = 0
local zonePositions: { [string]: Vector3 } = {} -- lobi bölgelerinin yeri (Config.Lobby.Zones)

-- Portal yazısı her oyuncunun dilinde istemcide çizilir: etikete anahtar ("TextKey") ve argümanlar
-- ("TextArgs", JSON) yazılır, LanguageController çevirir. Text ise İngilizce yedek.
local function setText(portal: Portal, key: string, ...: any)
	local args = { ... }
	local encoded = HttpService:JSONEncode(args)
	local signature = key .. encoded
	if portal.LastText == signature then
		return
	end
	portal.LastText = signature
	local label = portal.Label
	if label then
		label:SetAttribute("TextKey", key)
		label:SetAttribute("TextArgs", encoded)
		label.Text = Text.FormatKeyed(key, table.unpack(args))
	end
end

-- Portalın "Katıl" istemi. Yazısını istemci kendi dilinde yazar (LanguageController: ActionKey/ObjectKey).
local function buildPrompt(root: BasePart): ProximityPrompt
	local prompt = root:FindFirstChildOfClass("ProximityPrompt")
	if prompt == nil then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "JoinPrompt"
		prompt.Parent = root
	end
	local p = prompt :: ProximityPrompt
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = SETTINGS.PortalRadius + 4
	p.HoldDuration = SETTINGS.PortalPromptHold
	p.ActionText = Text.GetIn("en", "UI.Lobby.PortalJoin")
	p.ObjectText = Text.GetIn("en", "UI.Lobby.Room")
	p:SetAttribute("ActionKey", "UI.Lobby.PortalJoin")
	p:SetAttribute("ObjectKey", "UI.Lobby.Room")
	return p
end

-- Yer tutucu portal: düz bir disk + üstünde yazı. Sadece Init'te (oyun başlamadan) yaratılır.
-- Kişi 3'ün modeli varsa odanın alanı modelin yerindedir (Config'teki Position değil).
local function buildPortal(parent: Instance, config: Types.LobbyPortal): (TextLabel, BasePart, Vector3)
	local existing = parent:FindFirstChild(config.Id)
	local root: BasePart
	if existing and existing:IsA("Model") and existing:FindFirstChild("Root") then
		root = existing:FindFirstChild("Root") :: BasePart
	elseif existing and existing:IsA("BasePart") then
		root = existing
	else
		local disk = Instance.new("Part")
		disk.Name = config.Id
		disk.Shape = Enum.PartType.Cylinder
		disk.Size = Vector3.new(0.4, SETTINGS.PortalRadius * 2, SETTINGS.PortalRadius * 2)
		disk.CFrame = CFrame.new(config.Position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		disk.Anchored = true
		disk.CanCollide = false
		disk.CanQuery = false
		disk.Material = Enum.Material.Neon
		disk.Color = Color3.fromRGB(120, 90, 255)
		disk.Transparency = 0.4
		disk.Parent = parent
		root = disk
	end
	local position = if existing == nil then config.Position else root.Position
	local label = root:FindFirstChild("StatusLabel", true)
	if label and label:IsA("TextLabel") then
		return label, root, position
	end
	-- Yazı portalın üstündeki bir Attachment'a bağlanır (bölgelerdeki gibi): yer tutucu disk yan yatırıldığı
	-- için StudsOffset diskin ekseninde yana kayıyor, yazılar yerde ve üst üste duruyordu.
	local anchor = Instance.new("Attachment")
	anchor.Name = "StatusAttachment"
	anchor.Parent = root
	anchor.WorldPosition = position + Vector3.new(0, PORTAL_LABEL_HEIGHT, 0)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StatusGui"
	billboard.Size = PORTAL_LABEL_SIZE
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 80
	billboard.Parent = root
	local text = Instance.new("TextLabel")
	text.Name = "StatusLabel"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.Parent = billboard
	return text, root, position
end

-- Lobi bölgesi (Soul Çağırma, Mağaza): Kişi 3'ün modeli ya da yer tutucu disk + adı. Yeri istemciye
-- ReplicatedStorage'ın "LobbyZone_<Id>" niteliğiyle gider (StreamingEnabled'da parça istemcide olmayabilir).
local function buildZone(parent: Instance, config: Types.LobbyZone): Vector3
	local existing = parent:FindFirstChild(config.Id)
	local root: BasePart? = nil
	if existing and existing:IsA("Model") then
		local found = existing:FindFirstChild("Root")
		root = if found and found:IsA("BasePart") then found else nil
	elseif existing and existing:IsA("BasePart") then
		root = existing
	end
	if root then
		return root.Position
	end
	local radius = SETTINGS.ZoneRadius
	local disk = Instance.new("Part")
	disk.Name = config.Id
	disk.Shape = Enum.PartType.Cylinder
	disk.Size = Vector3.new(0.4, radius * 2, radius * 2)
	disk.CFrame = CFrame.new(config.Position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disk.Anchored = true
	disk.CanCollide = false
	disk.CanQuery = false
	disk.Material = Enum.Material.Neon
	disk.Color = config.Color
	disk.Transparency = 0.4
	disk.Parent = parent
	-- Yazı diskin ortasının üstündeki bir Attachment'a bağlanır: disk (silindir) yan yatırıldığı için
	-- diske verilen ofset diskin kendi eksenine göre uygulanıp yazıyı yere gömüyordu.
	local anchor = Instance.new("Attachment")
	anchor.Name = "NameAttachment"
	anchor.Parent = disk
	anchor.WorldPosition = config.Position + Vector3.new(0, SETTINGS.ZoneLabelHeight, 0)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameGui"
	billboard.Size = UDim2.fromOffset(200, 50)
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Parent = disk
	local text = Instance.new("TextLabel")
	text.Name = "NameLabel"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text:SetAttribute("TextKey", config.NameKey)
	text:SetAttribute("TextArgs", "[]")
	text.Text = Text.GetIn("en", config.NameKey)
	text.Parent = billboard
	return config.Position
end

-- Lobi haritası modeli (Workspace kökünde; yoksa nil).
local function lobbyMap(): Instance?
	local name = SETTINGS.MapModelName
	return if name then workspace:FindFirstChild(name) else nil
end

-- Lobi doğma noktalarının durduğu yerler: Workspace.Lobby ve lobi haritası.
local function spawnContainers(lobby: Instance): { Instance }
	local list = { lobby }
	local map = lobbyMap()
	if map then
		table.insert(list, map)
	end
	return list
end

-- Lobinin çimi Terrain'dir ve modelle birlikte dışa aktarılamaz: haritanın içinde "LobiCimi" (TerrainRegion)
-- olarak gelir, burada yerine serilir. Place'te arazi zaten varsa dokunulmaz. Çim telleri için place'te
-- Terrain.Decoration açık olmalı (koddan ayarlanamaz; Rojo projesinde açık).
local function layLobbyGrass(map: Instance)
	local terrain = workspace.Terrain
	local region = map:FindFirstChild("LobiCimi")
	if region == nil or not region:IsA("TerrainRegion") or terrain:CountCells() > 0 then
		return
	end
	local corner = region:GetAttribute("Corner")
	if typeof(corner) ~= "Vector3" then
		return
	end
	local color = region:GetAttribute("GrassColor")
	if typeof(color) == "Color3" then
		terrain:SetMaterialColor(Enum.Material.Grass, color)
	end
	terrain:PasteRegion(region, Vector3int16.new(corner.X, corner.Y, corner.Z), true)
end

-- Lobi haritası istemcide tam gelsin: mesh modülü parçaları gizlerken yarısı daha gelmemişse gelenler
-- gizlenmeden kalıyordu (StreamingEnabled). Harita kalıcı (Persistent) akar; istemci parça sayısı
-- "PartCount"a ulaşınca modülü çağırır (LobbyMapController).
local function prepareLobbyMap()
	local map = lobbyMap()
	if map == nil or not map:IsA("Model") then
		return
	end
	map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local count = 0
	for _, object in map:GetDescendants() do
		if object:IsA("BasePart") then
			count += 1
		end
	end
	map:SetAttribute("PartCount", count)
	layLobbyGrass(map)
end

local function isInside(object: Instance, containers: { Instance }): boolean
	for _, container in containers do
		if object:IsDescendantOf(container) then
			return true
		end
	end
	return false
end

-- Lobi doğma noktası (güney): Workspace.Lobby'de ya da lobi haritasında SpawnLocation yoksa yer tutucu kurulur.
local function buildSpawn(lobby: Instance)
	for _, container in spawnContainers(lobby) do
		for _, object in container:GetDescendants() do
			if object:IsA("SpawnLocation") then
				return
			end
		end
	end
	local point = Instance.new("SpawnLocation")
	point.Name = "LobbySpawn"
	point.Size = Vector3.new(12, 1, 12)
	point.CFrame = CFrame.new(SETTINGS.SpawnPosition - Vector3.new(0, 0.5, 0))
	point.Anchored = true
	point.Neutral = true
	point.Duration = 0
	point.Material = Enum.Material.SmoothPlastic
	point.Color = Color3.fromRGB(100, 210, 110)
	point.Parent = lobby
end

-- Lobideyken sadece Workspace.Lobby ve lobi haritası içindeki doğma noktaları açık: oyuncu hep güneyden girer.
-- (Studio'da run bitip sunucu lobiye dönünce de çağrılır; run haritasının PlayerSpawn'ı kapanır.)
local function useLobbySpawns(lobby: Instance)
	local containers = spawnContainers(lobby)
	local hasOwn = false
	for _, container in containers do
		for _, object in container:GetDescendants() do
			if object:IsA("SpawnLocation") then
				object.Enabled = true
				hasOwn = true
			end
		end
	end
	if not hasOwn then
		return
	end
	for _, object in workspace:GetDescendants() do
		if object:IsA("SpawnLocation") and not isInside(object, containers) then
			object.Enabled = false
		end
	end
end

-- Run sunucusu: lobi haritası ve istemci mesh modülü gerekmez (binlerce parça ve MB'larca veri
-- oyunculara yüklenmesin). Init'te, oyuncular gelmeden silinir.
local function removeLobbyMap()
	local map = lobbyMap()
	if map then
		map:Destroy()
	end
	workspace.Terrain:Clear() -- lobinin çimi
	local moduleName = SETTINGS.MapClientModule
	local module = if moduleName then ReplicatedStorage:FindFirstChild(moduleName) else nil
	if module then
		module:Destroy()
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		lobby:Destroy()
	end
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character.PrimaryPart
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return root.Position
end

local function inside(portal: Portal, position: Vector3): boolean
	local dx, dz = position.X - portal.Position.X, position.Z - portal.Position.Z
	return dx * dx + dz * dz <= SETTINGS.PortalRadius * SETTINGS.PortalRadius
end

-- Grubun herkesi bu portalın zorluk modunu açmış mı (profil yüklenmemişse hayır).
local function canEnter(portal: Portal, group: { Player }): boolean
	for _, member in group do
		local data = DataService:GetData(member)
		if data == nil or not Difficulty.IsUnlocked(data.ClearedDifficulties, portal.Difficulty) then
			return false
		end
	end
	return true
end

-- Kilitli portala giren lider/tek oyuncuya bir kez (alandan çıkıp girene kadar) bildirim.
local function warnLocked(portal: Portal, player: Player, group: { Player })
	if warnedAt[player] == portal then
		return
	end
	warnedAt[player] = portal
	local data = DataService:GetData(player)
	if data and not Difficulty.IsUnlocked(data.ClearedDifficulties, portal.Difficulty) then
		local index = Difficulty.IndexOf(portal.Difficulty) or 1
		local previous = Config.Difficulty.Modes[math.max(index - 1, 1)]
		Remotes.Notice:FireClient(player, "UI.Notice.DifficultyLocked", portal.DifficultyName, previous.NameKey)
	elseif #group > 1 then
		Remotes.Notice:FireClient(player, "UI.Notice.PartyDifficultyLocked", portal.DifficultyName)
	end
end

local function release(portal: Portal)
	for _, player in portal.Queue do
		if portalOf[player] == portal then
			portalOf[player] = nil
		end
	end
	table.clear(portal.Queue)
	portal.State = "Idle"
	portal.Started = false
end

-- Bir oyuncu listesinin hepsinin bitirdiği modlar (profil yüklenmemişse boş liste).
local function clearedOf(players: { Player }): { { string } }
	local lists = {}
	for _, member in players do
		local data = DataService:GetData(member)
		table.insert(lists, if data then data.ClearedDifficulties else {})
	end
	return lists
end

local function setDifficulty(portal: Portal, id: string)
	portal.Difficulty = id
	portal.DifficultyName = (Difficulty.Get(id) :: Types.DifficultyMode).NameKey
end

-- Odanın durumu sıradaki HERKESE gider: sahip seçim penceresini görür, diğerlerinin ekranı sadece geri sayım
-- başlayınca açılır (RoomController). Değişmediyse tekrar gönderilmez; odadan çıkanın ekranı kapanır (nil).
local function sendRoomState(portal: Portal)
	local owner = if portal.State == "Teleporting" then nil else portal.Owner
	for player, room in viewers do
		if room == portal and (owner == nil or table.find(portal.Queue, player) == nil) then
			viewers[player] = nil
			Remotes.RoomState:FireClient(player, nil)
		end
	end
	if owner == nil then
		portal.SentState = ""
		return
	end
	local lists = clearedOf(portal.Queue)
	local allowed = {}
	for _, mode in Config.Difficulty.Modes do
		if Difficulty.Resolve(mode.Id, lists) == mode.Id then
			table.insert(allowed, mode.Id)
		end
	end
	local members = {}
	for index, member in portal.Queue do
		local data = DataService:GetData(member)
		members[index] = { UserId = member.UserId, Soul = if data then data.EquippedSoul else nil }
	end
	local state = {
		Room = portal.Id,
		Map = portal.Map,
		Difficulty = portal.Difficulty,
		Allowed = allowed,
		Started = portal.Started,
		EndsAt = if portal.Started and portal.State == "Countdown" then portal.EndsAt else nil,
		Owner = owner.UserId,
		Players = members,
		Max = SETTINGS.MaxPlayers,
	}
	local signature = HttpService:JSONEncode(state)
	local changed = signature ~= portal.SentState
	portal.SentState = signature
	for _, player in portal.Queue do
		if changed or viewers[player] ~= portal then
			viewers[player] = portal
			Remotes.RoomState:FireClient(player, state)
		end
	end
end

-- Odanın sahibi olur: zorluk grubun açtığı, istenene en yakın mod; harita oyuncunun lobide seçtiği.
local function takeRoom(portal: Portal, player: Player)
	portal.Owner = player
	portal.Started = false
	local requested = pendingDifficulty[player] or portal.DefaultDifficulty
	pendingDifficulty[player] = nil
	setDifficulty(portal, Difficulty.Resolve(requested, clearedOf(PartyService:GetGroup(player))))
	portal.Map = MapService:GetSelected(player)
end

local function teleport(portal: Portal, group: { Player })
	-- Harita: oda sahibinin seçtiği.
	local mapId = portal.Map
	if RunService:IsStudio() then
		print(`[Lobby] Studio: teleport yok, run bu sunucuda başlıyor ({#group} oyuncu, {portal.Id}, {mapId})`)
		MatchService:BeginLocalRun(group, portal.Difficulty, mapId)
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData({ Portal = portal.Id, Expected = #group, Difficulty = portal.Difficulty, Map = mapId })
	for attempt = 1, SETTINGS.TeleportRetries + 1 do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, group, options)
		end)
		if ok then
			-- Oyuncular sunucudan çıkınca PlayerRemoving sırayı temizler. Çıkmazlarsa portal açılır.
			task.delay(TELEPORT_TIMEOUT, function()
				if portal.State == "Teleporting" then
					release(portal)
				end
			end)
			return
		end
		warn(`[Lobby] Teleport başarısız ({attempt}. deneme): {err}`)
		if attempt <= SETTINGS.TeleportRetries then
			task.wait(2 ^ attempt)
		end
	end
	release(portal)
	setText(portal, "UI.Lobby.TeleportFailed")
end

local function updatePortal(portal: Portal, now: number)
	if portal.State == "Teleporting" then
		setText(portal, "UI.Lobby.PortalTeleporting")
		return
	end
	-- Sırada kalanlar: alanın içindeki lider/tek oyuncular ve onların parti üyeleri (üyeler
	-- nerede olursa olsun liderle gider). Diğerleri sıradan düşer.
	local old = portal.Queue
	local queue: { Player } = {}
	for _, player in old do
		local position = rootPosition(player)
		if position and inside(portal, position) and PartyService:IsLeaderOrSolo(player) then
			for _, member in PartyService:GetGroup(player) do
				if #queue < SETTINGS.MaxPlayers and not table.find(queue, member) then
					table.insert(queue, member)
				end
			end
		end
	end
	for _, player in old do
		if not table.find(queue, player) and portalOf[player] == portal then
			portalOf[player] = nil
		end
	end
	portal.Queue = queue
	-- Yeni gelenler: alana giren lider ya da tek oyuncu, grubu sığıyorsa grubuyla birlikte.
	for _, player in Players:GetPlayers() do
		if #queue >= SETTINGS.MaxPlayers then
			break
		end
		if portalOf[player] == nil and PartyService:IsLeaderOrSolo(player) then
			local position = rootPosition(player)
			local group = PartyService:GetGroup(player)
			local here = position ~= nil and inside(portal, position :: Vector3)
			if not here and armed[player] == portal then
				armed[player] = nil
			end
			-- Boş odaya girmek için tuş gerekmez (giren sahip olur); dolu odaya "Katıl"a basılır.
			local empty = #queue == 0
			local pressed = empty or not SETTINGS.PortalPrompt or armed[player] == portal
			if here and pressed and empty then
				takeRoom(portal, player)
			end
			local allowed = here and pressed and canEnter(portal, group)
			if here and pressed and not allowed then
				warnLocked(portal, player, group)
			elseif not here and warnedAt[player] == portal then
				warnedAt[player] = nil
			end
			if allowed and #queue + #group <= SETTINGS.MaxPlayers then
				for _, member in group do
					local previous = portalOf[member]
					if previous and previous ~= portal then
						local index = table.find(previous.Queue, member)
						if index then
							table.remove(previous.Queue, index)
						end
					end
					table.insert(queue, member)
					portalOf[member] = portal
				end
			end
		end
	end

	-- Sahip: sırada değilse (çıktı) sıradaki ilk lider/tek oyuncu; sıra boşsa oda sıfırlanır.
	local owner = portal.Owner
	if owner == nil or not table.find(portal.Queue, owner) then
		owner = nil
		for _, player in portal.Queue do
			if PartyService:IsLeaderOrSolo(player) then
				owner = player
				break
			end
		end
		portal.Owner = owner
		if owner == nil then
			portal.Started = false
			if portal.Difficulty ~= portal.DefaultDifficulty then
				setDifficulty(portal, portal.DefaultDifficulty)
			end
		end
	end
	sendRoomState(portal)
	local prompt = portal.Prompt
	if prompt then
		prompt.Enabled = #portal.Queue > 0 and #portal.Queue < SETTINGS.MaxPlayers
	end

	local count = #portal.Queue
	if count == 0 then
		portal.State = "Idle"
		setText(portal, "UI.Lobby.RoomIdle")
		return
	end
	if count < SETTINGS.MinPlayers or not portal.Started then
		portal.State = "Idle"
		setText(
			portal,
			"UI.Lobby.RoomChoosing",
			if owner then owner.DisplayName else "",
			count,
			SETTINGS.MaxPlayers,
			portal.DifficultyName,
			Maps.Resolve(portal.Map).NameKey
		)
		return
	end
	if portal.State == "Idle" then
		portal.State = "Countdown"
		portal.Deadline = now + SETTINGS.Countdown
		portal.EndsAt = workspace:GetServerTimeNow() + SETTINGS.Countdown
	end
	if count >= SETTINGS.MaxPlayers and portal.Deadline > now + SETTINGS.FullCountdown then
		portal.Deadline = now + SETTINGS.FullCountdown
		portal.EndsAt = workspace:GetServerTimeNow() + SETTINGS.FullCountdown
	end
	local remaining = portal.Deadline - now
	if remaining > 0 then
		setText(
			portal,
			"UI.Lobby.PortalCountdown",
			count,
			SETTINGS.MaxPlayers,
			math.ceil(remaining),
			portal.DifficultyName,
			Maps.Resolve(portal.Map).NameKey
		)
		return
	end
	portal.State = "Teleporting"
	setText(portal, "UI.Lobby.PortalTeleporting")
	task.spawn(teleport, portal, table.clone(portal.Queue))
end

local function onHeartbeat(dt: number)
	if ServerRole.Get() ~= "Lobby" then
		return
	end
	accumulator += dt
	if accumulator < UPDATE_INTERVAL then
		return
	end
	accumulator = 0
	local now = os.clock()
	for _, portal in portals do
		updatePortal(portal, now)
	end
end

-- Hızlı katıl: dolmamış bir portala (önce en kalabalık, geri sayımdaki) oyuncuyu taşır; partisi
-- liderle birlikte sıraya girer. Partideki üye (lider değil) hızlı katılamaz, lideri bekler.
local function quickJoin(player: Player)
	if ServerRole.Get() ~= "Lobby" or portalOf[player] or not PartyService:IsLeaderOrSolo(player) then
		return
	end
	local character = player.Character
	if character == nil or rootPosition(player) == nil then
		return
	end
	local group = PartyService:GetGroup(player)
	local size = #group
	local best: Portal? = nil
	-- Önce kalabalık (açılmış) odalar; hiçbiri uymazsa boş bir oda (oyuncu sahibi olur).
	for _, portal in portals do
		local empty = #portal.Queue == 0
		if
			portal.State ~= "Teleporting"
			and #portal.Queue + size <= SETTINGS.MaxPlayers
			and (empty or canEnter(portal, group))
		then
			if best == nil or #portal.Queue > #(best :: Portal).Queue then
				best = portal
			end
		end
	end
	if best then
		local angle = math.random() * math.pi * 2
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * SETTINGS.PortalRadius * 0.4
		armed[player] = best -- hızlı katıl zaten bir seçim: ayrıca "Katıl"a basmak gerekmez
		local spot = best.Position + offset + Vector3.new(0, 3, 0)
		SecurityService:AllowTeleport(player, spot)
		character:PivotTo(CFrame.new(spot))
	end
end

-- Oyuncuyu (ve partisini) verilen zorluk modunun portalına taşır (ör. yeni oyuncu rehberi).
-- Hızlı katıl ile aynı kurallar: lobide, sırada değil, lider ya da tek, mod herkese açık ve yer var.
function LobbyService.SendToPortal(_self: typeof(LobbyService), player: Player, difficultyId: string): boolean
	if ServerRole.Get() ~= "Lobby" or portalOf[player] or not PartyService:IsLeaderOrSolo(player) then
		return false
	end
	local character = player.Character
	if character == nil or rootPosition(player) == nil then
		return false
	end
	local group = PartyService:GetGroup(player)
	-- Önce bu zorlukta açılmış ve yer olan oda, yoksa boş oda (oyuncu bu zorlukla açar).
	local target: Portal? = nil
	for _, portal in portals do
		if
			portal.State ~= "Teleporting"
			and #portal.Queue > 0
			and portal.Difficulty == difficultyId
			and #portal.Queue + #group <= SETTINGS.MaxPlayers
			and canEnter(portal, group)
		then
			target = portal
			break
		end
	end
	if target == nil then
		for _, portal in portals do
			if portal.State ~= "Teleporting" and #portal.Queue == 0 then
				target = portal
				break
			end
		end
	end
	local portal = target
	if portal == nil then
		return false
	end
	armed[player] = portal
	if #portal.Queue == 0 then
		pendingDifficulty[player] = difficultyId
	end
	local spot = portal.Position + Vector3.new(0, 3, 0)
	SecurityService:AllowTeleport(player, spot)
	character:PivotTo(CFrame.new(spot))
	return true
end

-- Menü düğmesi (Soul Çağırma, Mağaza): oyuncuyu bölgeye ışınlar; ekranı istemci bölgeye girince açar.
-- Teleport'a giden sıradaki oyuncu ışınlanamaz.
local function onZoneTeleport(player: Player, zoneId: unknown)
	if typeof(zoneId) ~= "string" or ServerRole.Get() ~= "Lobby" then
		return
	end
	local center = zonePositions[zoneId]
	local portal = portalOf[player]
	local character = player.Character
	if center == nil or character == nil or rootPosition(player) == nil then
		return
	end
	if portal and portal.State == "Teleporting" then
		return
	end
	local angle = math.random() * math.pi * 2
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * SETTINGS.ZoneRadius * 0.4
	local spot = center + offset + Vector3.new(0, 3, 0)
	SecurityService:AllowTeleport(player, spot)
	character:PivotTo(CFrame.new(spot))
end

-- Lobi bölgesinin merkezi (model varsa modelin yeri); bölge yoksa ya da sunucu run ise nil.
function LobbyService.GetZonePosition(_self: typeof(LobbyService), zoneId: string): Vector3?
	return zonePositions[zoneId]
end

-- Oda penceresi: sahip harita ve zorluk seçer (sıradakilerin hepsi o zorluğu açmış olmalı).
local function onRoomSelect(player: Player, roomId: unknown, mapId: unknown, difficultyId: unknown)
	local portal = viewers[player]
	if
		portal == nil
		or portal.Owner ~= player
		or portal.Id ~= roomId
		or portal.State == "Teleporting"
		or type(mapId) ~= "string"
		or type(difficultyId) ~= "string"
	then
		return
	end
	local map = Maps.Get(mapId)
	local mode = Difficulty.Get(difficultyId)
	if map == nil or mode == nil then
		return
	end
	if Difficulty.Resolve(mode.Id, clearedOf(portal.Queue)) ~= mode.Id then
		return -- sıradakilerden biri bu zorluğu açmamış
	end
	portal.Map = map.Id
	setDifficulty(portal, mode.Id)
	sendRoomState(portal)
end

-- "Başlat" (true) geri sayımı başlatır; "İptal" (false) durdurur.
local function onRoomStart(player: Player, roomId: unknown, start: unknown)
	local portal = viewers[player]
	if portal == nil or portal.Owner ~= player or portal.Id ~= roomId or type(start) ~= "boolean" then
		return
	end
	if portal.State == "Teleporting" then
		return
	end
	portal.Started = start
	if not start then
		portal.State = "Idle"
	end
	sendRoomState(portal)
end

-- Test ve hata ayıklama için: portal durumları.
function LobbyService.GetPortals(_self: typeof(LobbyService)): { { [string]: any } }
	local list = {}
	for _, portal in portals do
		local names = {}
		for _, player in portal.Queue do
			table.insert(names, player.Name)
		end
		table.insert(list, {
			Id = portal.Id,
			Difficulty = portal.Difficulty,
			Map = portal.Map,
			Owner = if portal.Owner then portal.Owner.Name else nil,
			Started = portal.Started,
			State = portal.State,
			Count = #portal.Queue,
			Players = names,
		})
	end
	return list
end

function LobbyService:Init()
	if ServerRole.Get() ~= "Lobby" then
		removeLobbyMap()
		return
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby == nil then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = workspace
	end
	local folder = (lobby :: Instance):FindFirstChild("Portals")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Portals"
		folder.Parent = lobby
	end
	local zones = (lobby :: Instance):FindFirstChild("Zones")
	if zones == nil then
		zones = Instance.new("Folder")
		zones.Name = "Zones"
		zones.Parent = lobby
	end
	for _, config in SETTINGS.Zones do
		local position = buildZone(zones :: Instance, config)
		zonePositions[config.Id] = position
		ReplicatedStorage:SetAttribute(`LobbyZone_{config.Id}`, position)
	end
	prepareLobbyMap()
	buildSpawn(lobby :: Instance)
	useLobbySpawns(lobby :: Instance)
	for _, config in SETTINGS.Portals do
		local label, root, portalPosition = buildPortal(folder :: Instance, config)
		local portal: Portal = {
			Id = config.Id,
			Position = portalPosition,
			DefaultDifficulty = config.Difficulty,
			Difficulty = config.Difficulty,
			DifficultyName = (Difficulty.Get(config.Difficulty) :: Types.DifficultyMode).NameKey, -- anahtar: istemci çevirir
			Map = Config.Maps.Default,
			Owner = nil,
			Started = false,
			SentState = "",
			Prompt = nil,
			Label = label,
			Queue = {},
			State = "Idle",
			Deadline = 0,
			LastText = "",
		}
		table.insert(portals, portal)
		if SETTINGS.PortalPrompt then
			-- ProximityPrompt.Triggered sunucuda gelir (RemoteEvent değil); yine de alan kontrol edilir.
			local prompt = buildPrompt(root)
			prompt.Enabled = false
			portal.Prompt = prompt
			prompt.Triggered:Connect(function(player: Player)
				local position = rootPosition(player)
				if ServerRole.Get() == "Lobby" and position and inside(portal, position) then
					armed[player] = portal
				end
			end)
		end
	end
end

function LobbyService:Start()
	if #portals == 0 then
		return
	end
	RunService.Heartbeat:Connect(onHeartbeat)
	PartyService:SetQuickJoinHandler(quickJoin)
	SecurityService:Guard(Remotes.RoomSelect, "RoomSelect", onRoomSelect)
	SecurityService:Guard(Remotes.RoomStart, "RoomStart", onRoomStart)
	SecurityService:Guard(Remotes.ZoneTeleport, "ZoneTeleport", onZoneTeleport)
	Players.PlayerRemoving:Connect(function(player)
		local portal = portalOf[player]
		warnedAt[player] = nil
		armed[player] = nil
		pendingDifficulty[player] = nil
		viewers[player] = nil
		portalOf[player] = nil
		if portal then
			local index = table.find(portal.Queue, player)
			if index then
				table.remove(portal.Queue, index)
			end
			if portal.State == "Teleporting" and #portal.Queue == 0 then
				portal.State = "Idle"
			end
		end
	end)
	-- Teleport tek bir oyuncu için başlamazsa (ör. ağ hatası) o oyuncu sıradan çıkar, tekrar girebilir.
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		warn(`[Lobby] {player.Name} teleport edilemedi: {result.Name} {message}`)
		local portal = portalOf[player]
		if portal and portal.State == "Teleporting" then
			release(portal)
			setText(portal, "UI.Lobby.TeleportFailed")
		end
	end)
	-- Studio benzetiminde lobi run'a dönüşünce portallar gizlenir; run bitip lobiye
	-- dönülünce geri gelir ve sıralar boşalır.
	local hiddenLobby: Instance? = nil
	local hiddenMap: Instance? = nil
	ServerRole.Changed:Connect(function(role)
		if role == "Run" then
			local lobby = workspace:FindFirstChild("Lobby")
			if lobby then
				hiddenLobby = lobby
				lobby.Parent = nil
			end
			local map = lobbyMap()
			if map then
				hiddenMap = map
				map.Parent = nil
			end
		elseif hiddenLobby then
			if hiddenMap then
				hiddenMap.Parent = workspace
				hiddenMap = nil
			end
			hiddenLobby.Parent = workspace
			useLobbySpawns(hiddenLobby)
			hiddenLobby = nil
			for _, portal in portals do
				release(portal)
			end
		end
	end)
end

return LobbyService
