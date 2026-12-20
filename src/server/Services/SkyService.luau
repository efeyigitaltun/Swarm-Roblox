--!strict
-- Gökyüzü (Config/Skies). Lobi ve run aynı place'te, Lighting ortak: Rojo'daki Lighting.Sky tek bir
-- gökyüzü taşır. Bu servis lobide lobinin mavi gökyüzünü, run'da etkin haritanınkini (Endless Keep'te
-- Infinity Castle panoraması) Lighting.Sky'a yazar. Sky Lighting'de olduğu için istemcilere kendiliğinden gider.
-- Rol (Studio'da lobi <-> run) ya da etkin harita (ReplicatedStorage "Map" niteliği, MapService) değişince
-- yeniden yazılır.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)

local SETTINGS = Config.Skies

local SkyService = {
	Name = "SkyService",
}

local function getSky(): Sky
	local existing = Lighting:FindFirstChildOfClass("Sky")
	if existing then
		return existing
	end
	local sky = Instance.new("Sky")
	sky.Name = "Sky"
	sky.Parent = Lighting
	return sky
end

local function currentProfile(): Types.SkyProfile
	if ServerRole.Get() == "Run" then
		local mapId = ReplicatedStorage:GetAttribute("Map")
		local profile = if type(mapId) == "string" then SETTINGS.Maps[mapId] else nil
		if profile then
			return profile
		end
	end
	return SETTINGS.Lobby
end

local function apply()
	local profile = currentProfile()
	local sky = getSky()
	sky.SkyboxFt = profile.SkyboxFt
	sky.SkyboxBk = profile.SkyboxBk
	sky.SkyboxLf = profile.SkyboxLf
	sky.SkyboxRt = profile.SkyboxRt
	sky.SkyboxUp = profile.SkyboxUp
	sky.SkyboxDn = profile.SkyboxDn
	sky.SunTextureId = profile.SunTextureId
	sky.MoonTextureId = profile.MoonTextureId
	sky.CelestialBodiesShown = profile.CelestialBodiesShown
	sky.StarCount = profile.StarCount
	sky.SunAngularSize = profile.SunAngularSize
	sky.MoonAngularSize = profile.MoonAngularSize
end

function SkyService:Init()
	apply()
end

function SkyService:Start()
	ServerRole.Changed:Connect(apply)
	ReplicatedStorage:GetAttributeChangedSignal("Map"):Connect(apply)
	apply()
end

return SkyService
