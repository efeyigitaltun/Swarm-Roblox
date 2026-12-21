--!strict
-- Gökyüzü ve gün saati: lobide ve her run haritasında. Lobi ve run aynı place'te olduğu için Lighting
-- ortaktır; SkyService rol (lobi/run) ve etkin harita değişince Lighting.Sky'ı, Lighting'in saat ve ortam
-- ışığını ve Lighting.Atmosphere'i buradan yazar. Haritası burada olmayan run'lar lobininkini kullanır.
-- Endless Keep'in değerleri default.project.json'daki Lighting ile aynıdır (biri değişirse ikisi de).
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Endless Keep (Infinity Castle): panorama, öğleden sonra, turuncu atmosfer.
-- Sky ID'leri oyunun sahibinin (Efe) hesabında, PNG'ler art/sky/.
local ENDLESS_KEEP: Types.SkyProfile = {
	Sky = {
		SkyboxFt = "rbxassetid://77714173722504",
		SkyboxBk = "rbxassetid://137036711561903",
		SkyboxLf = "rbxassetid://110484877325577",
		SkyboxRt = "rbxassetid://111632483530469",
		SkyboxUp = "rbxassetid://111722738669913",
		SkyboxDn = "rbxassetid://99248380515116",
		SunTextureId = "rbxassetid://6196665106",
		MoonTextureId = "",
		CelestialBodiesShown = false,
		StarCount = 0,
		SunAngularSize = 11,
		MoonAngularSize = 11,
	},
	Lighting = {
		ClockTime = 14,
		Brightness = 0.4,
		ExposureCompensation = 1.5,
		Ambient = rgb(104, 84, 78),
		OutdoorAmbient = rgb(160, 128, 112),
		ColorShift_Top = rgb(240, 130, 90),
	},
	Atmosphere = {
		Color = rgb(190, 86, 52),
		Decay = rgb(92, 34, 30),
		Density = 0.1,
		Haze = 0,
		Glare = 0,
		Offset = 0,
	},
}

-- Lobi (Kasumi): gece. Roblox'un gökyüzü gece yarısında koyu lacivert olur; yıldızlar ve ay görünür.
-- Işığı fenerler verir, ay ışığı soğuk mavi.
local LOBBY: Types.SkyProfile = {
	Sky = {
		SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex",
		SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex",
		SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex",
		SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex",
		SkyboxUp = "rbxasset://textures/sky/sky512_up.tex",
		SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex",
		SunTextureId = "rbxasset://sky/sun.jpg",
		MoonTextureId = "rbxasset://sky/moon.jpg",
		CelestialBodiesShown = true,
		StarCount = 3000,
		SunAngularSize = 21,
		MoonAngularSize = 14,
	},
	Lighting = {
		ClockTime = 0.5,
		Brightness = 1,
		ExposureCompensation = 0.4,
		Ambient = rgb(62, 66, 96),
		OutdoorAmbient = rgb(86, 96, 138),
		ColorShift_Top = rgb(150, 170, 230),
	},
	Atmosphere = {
		Color = rgb(44, 54, 92),
		Decay = rgb(22, 26, 52),
		Density = 0.3,
		Haze = 1,
		Glare = 0,
		Offset = 0.1,
	},
}

local settings: Types.SkySettings = {
	Lobby = LOBBY,
	-- Config/Maps Id -> gökyüzü
	Maps = {
		map_endless_keep = ENDLESS_KEEP,
	},
}

return settings
