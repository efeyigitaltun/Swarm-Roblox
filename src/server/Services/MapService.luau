--!strict
-- Run haritaları (Config/Maps): lobide harita seçimi, run'da tek haritanın etkinleştirilmesi.
--   * Açılışta (lobi ve run) bilinen harita modelleri Workspace'ten ServerStorage.<StorageName>'e
--     alınır: lobide ve run'da sadece gereken harita çizilir (mobilde bellek ve çizim).
--   * Lobi: oyuncu haritayı seçer (MapSelect), seçim oyuncunun "SelectedMap" niteliğinde durur.
--     Portal sırasının ilki (parti lideri) haritayı belirler, TeleportData.Map ile run'a gider.
--   * Run: MatchService:Activate ile haritayı Workspace'e koyar; doğma noktalarını bir kez okur.
-- Studio'da run haritası için Workspace'e "SwarmMap" = harita ID'si verilebilir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

local SETTINGS = Config.Maps

local MapService = {
	Name = "MapService",
}

local storage: Folder
local active: Types.MapConfig? = nil
local activeModel: Instance? = nil
local runSpawn: BasePart? = nil
local mobSpawns: { Vector3 } = {}
local bossSpawn: Vector3? = nil
local mobArea: Types.MapArea? = nil
local PLACEHOLDER_MARGIN = 6 -- yer tutucu arenada mob alanı duvarlardan bu kadar içeride

-- Modeli Workspace'in kökünde ya da depoda bulur.
local function findModel(map: Types.MapConfig): Instance?
	return workspace:FindFirstChild(map.ModelName) or storage:FindFirstChild(map.ModelName)
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local created = Instance.new("Part")
	created.Anchored = true
	created.TopSurface = Enum.SurfaceType.Smooth
	created.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(created :: any)[key] = value
	end
	created.Parent = parent
	return created
end

-- Model yoksa düz yer tutucu arena: zemin, alçak duvarlar, oyuncu / mob / boss doğma noktaları.
-- Sadece haritanın etkinleştirildiği anda (run başında, oyun başlamadan) kurulur.
local function buildPlaceholder(map: Types.MapConfig, placeholder: Types.MapPlaceholder): Model
	local model = Instance.new("Model")
	model.Name = map.ModelName
	model:SetAttribute("SwarmPlaceholder", true)
	local origin, size = placeholder.Origin, placeholder.Size
	part({
		Name = "Floor",
		Size = Vector3.new(size, 4, size),
		Position = origin - Vector3.new(0, 2, 0),
		Color = Color3.fromRGB(60, 64, 92),
		Material = Enum.Material.Slate,
	}, model)
	for i = 0, 3 do
		local angle = i * math.pi / 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		part({
			Name = "Wall",
			Size = Vector3.new(size, 6, 2),
			CFrame = CFrame.lookAt(
				origin + direction * (size / 2) + Vector3.new(0, 3, 0),
				origin + Vector3.new(0, 3, 0)
			),
			Color = Color3.fromRGB(40, 42, 66),
		}, model)
	end
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = model
	part({
		Name = Config.Lobby.RunSpawnName,
		Size = Vector3.new(12, 1, 12),
		Position = origin + Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(120, 140, 220),
		CanCollide = false,
	}, spawns)
	-- Mob doğma noktaları: iki halka (iç ve dış), duvarın içinde.
	local edge = size / 2 - 6
	for ring, radius in { edge * 0.55, edge } do
		for i = 1, 8 do
			local angle = (i + ring * 0.5) * math.pi / 4
			part({
				Name = SETTINGS.MobSpawnName,
				Size = Vector3.new(2, 0.2, 2),
				Position = origin + Vector3.new(math.cos(angle) * radius, 0.1, math.sin(angle) * radius),
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
			}, spawns)
		end
	end
	part({
		Name = SETTINGS.BossSpawnName,
		Size = Vector3.new(2, 0.2, 2),
		Position = origin + Vector3.new(0, 0.1, -edge * 0.7),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, spawns)
	return model
end

local function readSpawns(model: Instance, map: Types.MapConfig)
	runSpawn = nil
	table.clear(mobSpawns)
	bossSpawn = nil
	mobArea = map.MobArea
	local area, savedPivot = map.MobArea, map.ModelPivot
	if area and savedPivot and model:IsA("PVInstance") then
		-- Model dosyadaki yerinden taşınmışsa (Insert from File) alan da aynı kadar kayar; yoksa moblar
		-- haritanın ortasında görünmez bir çizgiye takılır.
		local offset = model:GetPivot().Position - savedPivot
		offset = Vector3.new(offset.X, 0, offset.Z)
		if offset.Magnitude > 0.5 then
			mobArea = { Center = area.Center + offset, Size = area.Size, Round = area.Round }
			print(
				`[Map] {map.Id}: model dosyadaki yerinden {math.round(offset.Magnitude)} stud kaymış, mob alanı kaydırıldı`
			)
		end
	end
	local placeholder = map.Placeholder
	if model:GetAttribute("SwarmPlaceholder") and placeholder then
		local inner = placeholder.Size - PLACEHOLDER_MARGIN * 2
		mobArea = { Center = placeholder.Origin, Size = Vector3.new(inner, 0, inner) }
	end
	for _, object in model:GetDescendants() do
		if object:IsA("BasePart") then
			if object.Name == SETTINGS.MobAreaName then
				mobArea = {
					Center = object.Position,
					Size = object.Size,
					Round = object:GetAttribute("Round") == true,
				}
			elseif object.Name == Config.Lobby.RunSpawnName and runSpawn == nil then
				runSpawn = object
			elseif object.Name == SETTINGS.MobSpawnName then
				table.insert(mobSpawns, object.Position + Vector3.new(0, object.Size.Y / 2, 0))
			elseif object.Name == SETTINGS.BossSpawnName and bossSpawn == nil then
				bossSpawn = object.Position + Vector3.new(0, object.Size.Y / 2, 0)
			end
		end
	end
end

-- Oyuncu doğma noktasını mob alanının ortasına taşır (Config/Maps PlayerSpawnAtCenter): oyuncular
-- run'da haritanın ortasında doğar. Zemin yukarıdan aşağı ışınla bulunur; bulunamazsa yerinde kalır.
local CENTER_RAY_HEIGHT = 60 -- doğma noktasının bu kadar üstünden aşağı bakılır (stud)
local CENTER_RAY_LENGTH = 300

local function centerSpawn(map: Types.MapConfig)
	local spawnPart, area = runSpawn, mobArea
	if not SETTINGS.PlayerSpawnAtCenter or spawnPart == nil or area == nil then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local exclude: { Instance } = { spawnPart }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local top = Vector3.new(area.Center.X, spawnPart.Position.Y + CENTER_RAY_HEIGHT, area.Center.Z)
	local hit = workspace:Raycast(top, Vector3.new(0, -CENTER_RAY_LENGTH, 0), params)
	if hit == nil then
		warn(`[Map] {map.Id}: haritanın ortasında zemin bulunamadı; {spawnPart.Name} yerinde kaldı`)
		return
	end
	local rotation = spawnPart.CFrame - spawnPart.Position
	spawnPart.CFrame = CFrame.new(hit.Position + Vector3.new(0, spawnPart.Size.Y / 2, 0)) * rotation
end

-- Haritayı Workspace'e koyar (öncekini depoya alır) ve doğma noktalarını okur.
function MapService.Activate(_self: typeof(MapService), mapId: string?): Types.MapConfig
	local map = Maps.Resolve(mapId)
	if active == map and activeModel and activeModel.Parent == workspace then
		return map
	end
	if activeModel and activeModel.Parent == workspace then
		activeModel.Parent = storage
	end
	local model = findModel(map)
	if model == nil and map.Placeholder then
		model = buildPlaceholder(map, map.Placeholder)
		print(`[Map] {map.Id}: model "{map.ModelName}" yok, yer tutucu arena kuruldu`)
	elseif model == nil then
		warn(`[Map] {map.Id}: model "{map.ModelName}" yok; oyuncular dünya merkezinde doğar`)
	end
	active, activeModel = map, model
	if model then
		model.Parent = workspace
		readSpawns(model, map)
		centerSpawn(map)
	else
		runSpawn, bossSpawn, mobArea = nil, nil, nil
		table.clear(mobSpawns)
	end
	ReplicatedStorage:SetAttribute("Map", map.Id)
	print(
		`[Map] {map.Id} etkin: {#mobSpawns} mob doğma noktası, boss noktası {bossSpawn ~= nil}, mob alanı {mobArea ~= nil}`
	)
	return map
end

-- Etkin haritayı depoya geri alır (Studio'da run bitip aynı sunucu lobiye dönünce).
function MapService.Deactivate(_self: typeof(MapService))
	if activeModel and activeModel.Parent == workspace then
		activeModel.Parent = storage
	end
end

function MapService.GetActive(_self: typeof(MapService)): Types.MapConfig?
	return active
end

function MapService.GetRunSpawn(_self: typeof(MapService)): BasePart?
	return runSpawn
end

function MapService.GetMobSpawns(_self: typeof(MapService)): { Vector3 }
	return mobSpawns
end

function MapService.GetBossSpawn(_self: typeof(MapService)): Vector3?
	return bossSpawn
end

-- Mobların kalması gereken alan (yoksa nil: sınırsız).
function MapService.GetMobArea(_self: typeof(MapService)): Types.MapArea?
	return mobArea
end

-- Oyuncunun lobide seçtiği harita (seçmediyse varsayılan).
function MapService.GetSelected(_self: typeof(MapService), player: Player): string
	return Maps.Resolve(player:GetAttribute("SelectedMap")).Id
end

-- Test/hata ayıklama: etkin haritanın parça sayısı (harita başına performans).
function MapService.GetStats(_self: typeof(MapService)): { [string]: any }
	local parts, meshes = 0, 0
	local model = activeModel
	if model then
		for _, object in model:GetDescendants() do
			if object:IsA("MeshPart") then
				meshes += 1
			elseif object:IsA("BasePart") then
				parts += 1
			end
		end
	end
	return {
		Map = if active then active.Id else nil,
		Parts = parts,
		MeshParts = meshes,
		MobSpawns = #mobSpawns,
		BossSpawn = bossSpawn ~= nil,
		RunSpawn = runSpawn ~= nil,
		MobArea = if mobArea
			then `{math.round(mobArea.Center.X)}, {math.round(mobArea.Center.Z)} ({math.round(mobArea.Size.X)} x {math.round(
				mobArea.Size.Z
			)})`
			else nil,
	}
end

local function onSelect(player: Player, mapId: unknown)
	if ServerRole.Get() ~= "Lobby" or type(mapId) ~= "string" then
		return
	end
	local map = Maps.Get(mapId)
	if map then
		player:SetAttribute("SelectedMap", map.Id)
	end
end

function MapService:Init()
	local existing = ServerStorage:FindFirstChild(SETTINGS.StorageName)
	if existing and existing:IsA("Folder") then
		storage = existing
	else
		storage = Instance.new("Folder")
		storage.Name = SETTINGS.StorageName
		storage.Parent = ServerStorage
	end
	-- Haritalar ancak etkinleştirilince Workspace'e girer.
	for _, map in SETTINGS.Maps do
		local model = workspace:FindFirstChild(map.ModelName)
		if model then
			model.Parent = storage
		end
	end
end

function MapService:Start()
	SecurityService:Guard(Remotes.MapSelect, "MapSelect", onSelect)
end

return MapService
