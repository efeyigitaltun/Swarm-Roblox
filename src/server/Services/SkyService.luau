--!strict
-- Gökyüzü ve gün saati (Config/Skies). Lobi ve run aynı place'te, Lighting ortak: Rojo'daki Lighting tek
-- bir ayar taşır (lobinin gökyüzü). Bu servis lobide lobinin gökyüzünü, run'da etkin haritanınkini
-- (Endless Keep'te Infinity Castle panoraması) Lighting.Sky'a, Lighting'in saat/ortam ışığına,
-- Lighting.Atmosphere'e ve ekran efektlerine (renk düzeltmesi, Bloom, SunRays) yazar. Lighting istemcilere kendiliğinden gider.
-- Rol (Studio'da lobi <-> run) ya da etkin harita (ReplicatedStorage "Map" niteliği, MapService) değişince
-- yeniden yazılır.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
	if RunService:IsStudio() then -- lobinin gecesini/gündüzünü denemek için
		local night = workspace:GetAttribute("SwarmLobbyNight")
		if night == true then
			return SETTINGS.LobbyNight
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
	Lighting.GeographicLatitude = light.GeographicLatitude

	local air = profile.Atmosphere
	local atmosphere = child("Atmosphere") :: Atmosphere
	atmosphere.Color = air.Color
	atmosphere.Decay = air.Decay
	atmosphere.Density = air.Density
	atmosphere.Haze = air.Haze
	atmosphere.Glare = air.Glare
	atmosphere.Offset = air.Offset

	local effects = profile.Effects
	local grade = child("ColorCorrectionEffect") :: ColorCorrectionEffect
	grade.Brightness = effects.Grade.Brightness
	grade.Contrast = effects.Grade.Contrast
	grade.Saturation = effects.Grade.Saturation
	grade.TintColor = effects.Grade.TintColor
	local bloom = child("BloomEffect") :: BloomEffect
	bloom.Intensity = effects.Bloom.Intensity
	bloom.Size = effects.Bloom.Size
	bloom.Threshold = effects.Bloom.Threshold
	local rays = child("SunRaysEffect") :: SunRaysEffect
	rays.Intensity = effects.SunRays.Intensity
	rays.Spread = effects.SunRays.Spread
end

function SkyService:Init()
	apply()
end

function SkyService:Start()
	ServerRole.Changed:Connect(apply)
	ReplicatedStorage:GetAttributeChangedSignal("Map"):Connect(apply)
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("SwarmLobbyNight"):Connect(apply)
	end
	apply()
end

return SkyService
