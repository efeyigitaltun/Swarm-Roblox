--!strict
-- Lobi haritasının istemci tarafı (Config.Lobby.MapModelName, Kişi 3'ün Kasumi'si).
--
-- Haritanın mesh modülü (ReplicatedStorage.<Config.Lobby.MapClientModule>, Osman'ın HanamiGeometry'si)
-- binaları, ejderhaları ve adaları EditableMesh ile kurar ve eski parçaları bu istemcide gizler: çizilen
-- parça sayısı ~14.700'den ~2.500'e iner. Modül bir kez çağrılır (iki kez çağrılırsa her şeyi iki kez kurar).
-- Modül ya da harita yoksa (run sunucusunda sunucu ikisini de siler) hiçbir şey yapılmaz; mesh kurulamazsa
-- harita parçalarla görünür. Modül çağrılmadan önce haritanın bütün parçalarının gelmesi beklenir (sunucu
-- sayıyı haritanın "PartCount" niteliğine yazar): eksikken çağrılırsa sonradan gelen parçalar gizlenmez ve
-- yeni mesh'lerle üst üste görünür. Studio'da lobi run'a dönünce kurulan mesh modeli gizlenir, lobiye dönünce gelir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local SoulMesh = require(script.Parent.Parent.Util.SoulMesh)

local SETTINGS = Config.Lobby
local MAP_WAIT = 30 -- sn; harita modeli (StreamingEnabled'da) bu sürede gelmezse mesh kurulmaz
local PARTS_WAIT = 60 -- sn; haritanın bütün parçaları bu sürede gelmezse mesh yine kurulur (eksik gizlenebilir)
local PARTS_POLL = 0.5 -- sn
local SOUL_WAIT = 120 -- sn; harita EditableMesh belleğini doldurur, Soul şekilleri önce kurulur
-- Düşük grafik kalitesinde gölge, mesh'in kendisinden değil kaba çarpışma kutusundan hesaplanır: haritayı boydan
-- boya kaplayan birleşik parçalar bütün avluyu karartır. Bu yüzden onların gölgesi kapatılır.
local ROCK_FOLDER = "Horizon"
local ROCK_SHADOW_LIMIT = 50 -- stud, birleşik kayanın köşegeni
local MESH_SHADOW_LIMIT = 150 -- stud, mesh'in X ve Z'si

local LobbyMapController = {
	Name = "LobbyMapController",
}

local function isRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
end

-- Haritanın parçaları istemcide sayılır; sunucunun yazdığı sayıya ulaşınca (ya da süre dolunca) döner.
local function waitForParts(map: Instance)
	local expected = map:GetAttribute("PartCount")
	if type(expected) ~= "number" then
		return
	end
	local count = 0
	for _, object in map:GetDescendants() do
		if object:IsA("BasePart") then
			count += 1
		end
	end
	local connection = map.DescendantAdded:Connect(function(object)
		if object:IsA("BasePart") then
			count += 1
		end
	end)
	local deadline = os.clock() + PARTS_WAIT
	while count < expected and os.clock() < deadline do
		task.wait(PARTS_POLL)
	end
	connection:Disconnect()
	if count < expected then
		warn(`[LobbyMap] {map.Name}: {count}/{expected} parça geldi, mesh yine kuruluyor`)
	end
end

local function disableWideShadows(map: Instance, meshes: Instance)
	local rocks = map:FindFirstChild(ROCK_FOLDER)
	if rocks ~= nil then
		for _, object in rocks:GetDescendants() do
			if object:IsA("UnionOperation") and object.Size.Magnitude > ROCK_SHADOW_LIMIT then
				object.CastShadow = false
			end
		end
	end
	for _, object in meshes:GetDescendants() do
		if object:IsA("BasePart") and math.min(object.Size.X, object.Size.Z) > MESH_SHADOW_LIMIT then
			object.CastShadow = false
		end
	end
end

local function build()
	local moduleName, mapName = SETTINGS.MapClientModule, SETTINGS.MapModelName
	if moduleName == nil or mapName == nil or isRun() then
		return
	end
	local module = ReplicatedStorage:FindFirstChild(moduleName)
	if module == nil or not module:IsA("ModuleScript") then
		return
	end
	-- Modül haritayı süresiz bekler; önce burada süreli beklenir.
	local map = workspace:WaitForChild(mapName, MAP_WAIT)
	if map == nil then
		warn(`[LobbyMap] Workspace.{mapName} {MAP_WAIT} sn'de gelmedi, mesh kurulmadı`)
		return
	end
	waitForParts(map)
	SoulMesh.WaitReady(SOUL_WAIT)
	if isRun() then
		return
	end
	local ok, result = pcall(function()
		return (require :: any)(module)()
	end)
	if not ok then
		warn(`[LobbyMap] {moduleName} çalışmadı, harita parçalarla görünür: {result}`)
		return
	end
	if typeof(result) ~= "Instance" then
		return
	end
	local meshes: Instance = result
	disableWideShadows(map, meshes)
	local function updateRole()
		meshes.Parent = if isRun() then nil else workspace
	end
	updateRole()
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
end

function LobbyMapController:Init() end

function LobbyMapController:Start()
	task.spawn(build)
end

return LobbyMapController
