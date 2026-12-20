--!strict
-- Gökyüzü: lobide ve her run haritasında hangi Sky kullanılır. Lobi ve run aynı place'te olduğu için
-- Lighting ortaktır; SkyService rol (lobi/run) ve etkin harita değişince Lighting.Sky'ın özelliklerini
-- buradan yazar. Haritası burada olmayan run'lar lobinin gökyüzünü kullanır.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

-- Endless Keep (Infinity Castle) panoraması. ID'ler oyunun sahibinin (Efe) hesabında, PNG'ler art/sky/.
local ENDLESS_KEEP: Types.SkyProfile = {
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
}

-- Lobi (Kasumi): Roblox'un mavi varsayılan gökyüzü (maps/KasumiLobby_Lighting.rbxm'deki Sky ile aynı).
local LOBBY: Types.SkyProfile = {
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
	MoonAngularSize = 11,
}

local settings: Types.SkySettings = {
	Lobby = LOBBY,
	-- Config/Maps Id -> gökyüzü
	Maps = {
		map_endless_keep = ENDLESS_KEEP,
	},
}

return settings
