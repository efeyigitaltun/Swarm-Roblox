--!strict
-- Gökyüzü ve gün saati (Config/Skies). Lobi ve run aynı place'te, Lighting ortak: Rojo'daki Lighting tek
-- bir ayar taşır (Endless Keep). Bu servis lobide lobinin gece gökyüzünü, run'da etkin haritanınkini
-- (Endless Keep'te Infinity Castle panoraması) Lighting.Sky'a, Lighting'in saat/ortam ışığına ve
-- Lighting.Atmosphere'e yazar. Lighting istemcilere kendiliğinden gider.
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

local function child<T>(className: string): T
	local existing = Lighting:FindFirstChildOfClass(className)
	if existing then
		return (existing :: any) :: T
	end
	local object = Instance.new(className)
	object.Name = className
	object.Parent = Lighting
	return (object :: any) :: T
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

	local box = profile.Sky
	local sky = child("Sky") :: Sky
	sky.SkyboxFt = box.SkyboxFt
	sky.SkyboxBk = box.SkyboxBk
	sky.SkyboxLf = box.SkyboxLf
	sky.SkyboxRt = box.SkyboxRt
	sky.SkyboxUp = box.SkyboxUp
	sky.SkyboxDn = box.SkyboxDn
	sky.SunTextureId = box.SunTextureId
	sky.MoonTextureId = box.MoonTextureId
	sky.CelestialBodiesShown = box.CelestialBodiesShown
	sky.StarCount = box.StarCount
	sky.SunAngularSize = box.SunAngularSize
	sky.MoonAngularSize = box.MoonAngularSize

	local light = profile.Lighting
	Lighting.ClockTime = light.ClockTime
	Lighting.Brightness = light.Brightness
	Lighting.ExposureCompensation = light.ExposureCompensation
	Lighting.Ambient = light.Ambient
	Lighting.OutdoorAmbient = light.OutdoorAmbient
	Lighting.ColorShift_Top = light.ColorShift_Top

	local air = profile.Atmosphere
	local atmosphere = child("Atmosphere") :: Atmosphere
	atmosphere.Color = air.Color
	atmosphere.Decay = air.Decay
	atmosphere.Density = air.Density
	atmosphere.Haze = air.Haze
	atmosphere.Glare = air.Glare
	atmosphere.Offset = air.Offset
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
