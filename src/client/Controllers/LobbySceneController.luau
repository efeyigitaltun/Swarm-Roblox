--!strict
-- Lobinin canlı ayrıntıları (Kasumi haritası, Osman'ın Kasumi_Garden'ındaki betiklerden taşındı):
--   * göletlerdeki koi balıkları yüzer ("Sazan | Koi" modelleri),
--   * gökyüzünde Roblox bulutları (Terrain.Clouds) durur,
--   * lobiye girince kamera oyuncunun arkasından haritaya (kuzeye) bakar,
--   * antrenman alanındayken (TrainingService, lobiden uzakta) lobinin uzak manzarası gizlenir: dağlar
--     yalnız lobiden görülmek için yapıldı, oradan kesik arka yüzleri görünür.
-- Hepsi sadece görüntüdür, sadece istemcide ve lobi haritası Workspace'teyken çalışır (Studio'da run
-- sırasında bulutlar kapanır, panoramanın önüne geçmesin).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local MAP_WAIT = 30 -- sn
local ROOT_WAIT = 10 -- sn

local KOI_FOLDER = "Sazan | Koi"
local KOI_STEP = 1 / 16 -- sn; balıklar bu aralıkla ilerler
local KOI_IDLE_STEP = 0.45 -- sn; oyuncu göletlerden uzaktayken
local KOI_RANGE = 135 -- stud; kamera bundan uzaksa göletin balıkları durur
local KOI_WAG = 0.065 -- rad; yüzerken sağa sola sallanma
-- Göletlerin derin kısmı: balıklar bu elipslerin içinde döner.
local PONDS = {
	{ Center = Vector3.new(-56.56, 0.35, 41), Width = 25.4, Depth = 22.35 }, -- batı
	{ Center = Vector3.new(75.22, 0.35, 135.7), Width = 27.9, Depth = 19.8 }, -- doğu
}

local CLOUD_COVER = 0.53
local CLOUD_DENSITY = 0.49
local CLOUD_COLOR = Color3.new(1, 0.976, 0.965)
local BACKDROP = { "Manzara", "Sis", "Zirve bulutları" } -- antrenmanda gizlenen klasörler

local DAY_START, DAY_END = 6, 18 -- saat; gece bulut yok (ayın önünü kapatmasın)

local ARRIVAL_RANGE = 9 -- stud; doğma noktasına bu kadar yakın doğan oyuncunun kamerası çevrilir
local ARRIVAL_OFFSET = Vector3.new(0, 5.5, 11)
local ARRIVAL_LOOK = Vector3.new(0, 4.4, -68) -- doğma noktasına göre bakılan yer

type Fish = { Model: Model, Pond: number, Angle: number, Radius: number, Speed: number }

local LobbySceneController = {
	Name = "LobbySceneController",
}

local function isRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
end

local function newFish(model: Model): Fish
	local position = model:GetPivot().Position
	local index = if position.X < 0 then 1 else 2
	local pond = PONDS[index]
	local offset = position - pond.Center
	local angle = math.atan2(offset.Z / pond.Depth, offset.X / pond.Width)
	return {
		Model = model,
		Pond = index,
		Angle = angle,
		Radius = 0.47 + 0.08 * math.cos(angle * 3),
		Speed = 0.145 + 0.012 * math.sin(angle * 2),
	}
end

local function swim(fish: Fish, delta: number)
	local pond = PONDS[fish.Pond]
	local t = fish.Angle
	local a, b = pond.Width * fish.Radius, pond.Depth * fish.Radius
	local position = pond.Center + Vector3.new(a * math.cos(t), 0, b * math.sin(t))
	local tangent = Vector3.new(-a * math.sin(t), 0, b * math.cos(t))
	local wag = CFrame.Angles(0, KOI_WAG * math.sin(t * 30), 0)
	fish.Model:PivotTo(CFrame.lookAt(position, position - tangent) * wag)
	fish.Angle += fish.Speed * delta
end

local function runKoi(map: Instance)
	local folder = map:WaitForChild(KOI_FOLDER, MAP_WAIT)
	if folder == nil then
		return
	end
	local school: { Fish } = {}
	local function add(object: Instance)
		if object:IsA("Model") then
			table.insert(school, newFish(object))
		end
	end
	folder.ChildAdded:Connect(add)
	for _, object in folder:GetChildren() do
		add(object)
	end
	while true do
		local near = {}
		local camera = workspace.CurrentCamera
		if camera and map.Parent == workspace then
			for i, pond in PONDS do
				near[i] = (camera.CFrame.Position - pond.Center).Magnitude < KOI_RANGE
			end
		end
		local active = near[1] or near[2]
		if active then
			for _, fish in school do
				if near[fish.Pond] then
					swim(fish, KOI_STEP)
				end
			end
		end
		task.wait(if active then KOI_STEP else KOI_IDLE_STEP)
	end
end

local function runClouds(map: Instance)
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = CLOUD_COVER
	clouds.Density = CLOUD_DENSITY
	clouds.Color = CLOUD_COLOR
	local function update()
		local day = Lighting.ClockTime >= DAY_START and Lighting.ClockTime < DAY_END
		clouds.Enabled = day and map.Parent == workspace and not isRun()
	end
	update()
	clouds.Parent = workspace.Terrain
	map.AncestryChanged:Connect(update)
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(update)
end

local function runBackdrop(map: Instance)
	local player = Players.LocalPlayer :: Player
	for _, name in BACKDROP do
		task.spawn(function()
			local folder = map:WaitForChild(name, MAP_WAIT)
			if folder == nil then
				return
			end
			local function update()
				folder.Parent = if player:GetAttribute("InTraining") == true then nil else map
			end
			player:GetAttributeChangedSignal("InTraining"):Connect(update)
			update()
		end)
	end
end

local function arrive(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", ROOT_WAIT)
	if root == nil or not root:IsA("BasePart") then
		return
	end
	RunService.RenderStepped:Wait() -- kamera betiği ilk yerini versin
	local spawn = Config.Lobby.SpawnPosition
	local camera = workspace.CurrentCamera
	if isRun() or camera == nil or (root.Position - spawn).Magnitude > ARRIVAL_RANGE then
		return
	end
	camera.CFrame = CFrame.lookAt(root.Position + ARRIVAL_OFFSET, spawn + ARRIVAL_LOOK)
	camera.Focus = CFrame.new(root.Position + Vector3.new(0, 2, 0))
end

local function run()
	local mapName = Config.Lobby.MapModelName
	if mapName == nil or isRun() then
		return
	end
	local map = workspace:WaitForChild(mapName, MAP_WAIT)
	if map == nil then
		return
	end
	task.spawn(runKoi, map)
	runBackdrop(map)
	runClouds(map)
end

function LobbySceneController:Init() end

function LobbySceneController:Start()
	local player = Players.LocalPlayer :: Player
	player.CharacterAdded:Connect(arrive)
	if player.Character then
		task.spawn(arrive, player.Character)
	end
	task.spawn(run)
end

return LobbySceneController
