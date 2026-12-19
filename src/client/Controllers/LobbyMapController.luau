--!strict
-- Lobi haritasının istemci tarafı (Config.Lobby.MapModelName, Kişi 3'ün Kasumi'si).
--
-- Haritanın mesh modülü (ReplicatedStorage.<Config.Lobby.MapClientModule>, Osman'ın HanamiGeometry'si)
-- binaları, ejderhaları ve adaları EditableMesh ile kurar ve eski parçaları bu istemcide gizler: çizilen
-- parça sayısı ~14.700'den ~2.500'e iner. Modül bir kez çağrılır (iki kez çağrılırsa her şeyi iki kez kurar).
-- Modül ya da harita yoksa (run sunucusunda sunucu ikisini de siler) hiçbir şey yapılmaz; mesh kurulamazsa
-- harita parçalarla görünür. Studio'da lobi run'a dönünce kurulan mesh modeli gizlenir, lobiye dönünce gelir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local SETTINGS = Config.Lobby
local MAP_WAIT = 30 -- sn; harita modeli (StreamingEnabled'da) bu sürede gelmezse mesh kurulmaz

local LobbyMapController = {
	Name = "LobbyMapController",
}

local function isRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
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
	if workspace:WaitForChild(mapName, MAP_WAIT) == nil then
		warn(`[LobbyMap] Workspace.{mapName} {MAP_WAIT} sn'de gelmedi, mesh kurulmadı`)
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
