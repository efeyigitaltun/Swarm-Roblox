--!strict
-- Gökyüzü ve gün saati: lobide ve her run haritasında. Lobi ve run aynı place'te olduğu için Lighting
-- ortaktır; SkyService rol (lobi/run) ve etkin harita değişince Lighting.Sky'ı, Lighting'in saat ve ortam
-- ışığını ve Lighting.Atmosphere'i buradan yazar. Haritası burada olmayan run'lar lobininkini kullanır.
-- Lobinin değerleri default.project.json ve build.project.json'daki Lighting ile aynıdır (biri değişirse hepsi):
-- Studio'da düzenlerken de lobinin gökyüzü görünür, Infinity Castle panoraması sadece run'da.
-- Effects (renk düzeltmesi, Bloom, SunRays) de haritaya göre değişir; önceden ikisinde de ortaktı (Contrast 0.15, tint 255 236 220).
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Gece lobisi: bloom ay ve fenerlere parlaklık verir; kontrast düşük, gölgeler siyaha düşmez.
local GECE: Types.SkyEffects = {
	Grade = { Brightness = 0, Contrast = 0.06, Saturation = 0.08, TintColor = rgb(240, 244, 255) },
	Bloom = { Intensity = 0.8, Size = 28, Threshold = 0.95 },
	SunRays = { Intensity = 0.04, Spread = 0.1 },
}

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
	-- Eski ışık (22 Aralık 2026 öncesi): Brightness 0.4, Exposure 1.5, Ambient 104 84 78, OutdoorAmbient 160 128 112,
	-- ColorShift_Top 240 130 90; Atmosphere Color 190 86 52, Decay 92 34 30, Density 0.1.
	Lighting = {
		ClockTime = 14,
		Brightness = 0.8,
		ExposureCompensation = 1.15,
		Ambient = rgb(118, 98, 96),
		OutdoorAmbient = rgb(166, 140, 130),
		ColorShift_Top = rgb(200, 120, 84),
		GeographicLatitude = 0,
	},
	Atmosphere = {
		Color = rgb(186, 104, 72),
		Decay = rgb(92, 40, 36),
		Density = 0.12,
		Haze = 0,
		Glare = 0,
		Offset = 0,
	},
	-- Zemin ve moblar okunsun, fenerler patlamasın.
	Effects = {
		Grade = { Brightness = 0, Contrast = 0.1, Saturation = 0.04, TintColor = rgb(255, 243, 232) },
		Bloom = { Intensity = 0.45, Size = 24, Threshold = 1.1 },
		SunRays = { Intensity = 0.02, Spread = 0.1 },
	},
}

-- Kızıl Gelgit (maps/README.md): siyaha yakın gökyüzü, koyu kızıl bulutlar. Yüzlerin alt yarısı deniz rengidir,
-- ufuktaki sis Atmosphere ile aynı tonda: denizin kenarı görünmez. Tapınağın ışığı dokusuna işlidir ve gece gibi
-- görünür; ortam ışığı bu yüzden açık ve renksiz tutulur (oyuncular ve moblar da okunur), kısarsanız tapınak kararır.
-- Sky ID'leri: art/haritalar/crimson-tide/KG_Gok_*.png.
local CRIMSON_TIDE: Types.SkyProfile = {
	Sky = {
		-- Lf ve Rt bilerek çapraz: Roblox bu iki yüzü ters yana koyar, düz verilirse köşelerde dikiş görünür.
		SkyboxFt = "rbxassetid://GOK_FT",
		SkyboxBk = "rbxassetid://GOK_BK",
		SkyboxLf = "rbxassetid://GOK_RT",
		SkyboxRt = "rbxassetid://GOK_LF",
		SkyboxUp = "rbxassetid://GOK_UP",
		SkyboxDn = "rbxassetid://GOK_DN",
		SunTextureId = "",
		MoonTextureId = "",
		CelestialBodiesShown = false,
		StarCount = 0,
		SunAngularSize = 11,
		MoonAngularSize = 11,
	},
	Lighting = {
		ClockTime = 14,
		Brightness = 0.1, -- yüksekse güneş suda beyaz leke, kayalarda parıltı yapar
		ExposureCompensation = 0.35,
		Ambient = rgb(215, 215, 220),
		OutdoorAmbient = rgb(215, 215, 220),
		ColorShift_Top = rgb(0, 0, 0),
		GeographicLatitude = 0,
	},
	Atmosphere = {
		Color = rgb(24, 32, 44),
		Decay = rgb(18, 10, 18),
		Density = 0.28,
		Haze = 0,
		Glare = 0,
		Offset = 0,
	},
	Effects = {
		Grade = { Brightness = 0.01, Contrast = -0.04, Saturation = 0.05, TintColor = rgb(255, 250, 250) },
		Bloom = { Intensity = 0.5, Size = 24, Threshold = 1 },
		SunRays = { Intensity = 0, Spread = 0.1 },
	},
}

-- Lobi (Kasumi): gece. Roblox'un gökyüzü gece yarısında koyu lacivert olur; yıldızlar ve ay görünür.
-- Işığı fenerler verir, ay ışığı soğuk mavi.
-- Ay: Fire Force tarzı yüzlü hilal (Osman, 22 Aralık). Saat 21.5 + GeographicLatitude -27 ayı Fuji'nin sağında
-- (27 derece), 30 derece yüksekte tutar (doğuş noktası kuzeye bakar). Işık huzmeleri: LobbySkyController. Roblox ay dokusunu aynalı çizer: PNG ters yüklendi.
local LOBBY_NIGHT: Types.SkyProfile = {
	Sky = {
		SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex",
		SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex",
		SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex",
		SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex",
		SkyboxUp = "rbxasset://textures/sky/sky512_up.tex",
		SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex",
		SunTextureId = "", -- lobinin güneşini LobbySkyController çizer (Fire Force güneşi)
		MoonTextureId = "rbxassetid://113704248829048",
		CelestialBodiesShown = true,
		StarCount = 3000,
		SunAngularSize = 1,
		MoonAngularSize = 19,
	},
	Lighting = {
		ClockTime = 21.5,
		Brightness = 3,
		ExposureCompensation = 0.55,
		Ambient = rgb(108, 114, 150),
		OutdoorAmbient = rgb(136, 148, 192),
		ColorShift_Top = rgb(150, 170, 230),
		GeographicLatitude = -27,
	},
	Atmosphere = {
		Color = rgb(44, 54, 92),
		Decay = rgb(22, 26, 52),
		Density = 0.3,
		Haze = 1,
		Glare = 0,
		Offset = 0.1,
	},
	Effects = GECE,
}

-- Lobi gündüz (Osman, 22 Aralık: "gece olmasın şimdilik"): öğleden sonra, mavi gökyüzü. Koyu mavi
-- gökyüzü Atmosphere'den gelir; pozlamayı düşürme, zemin ve karakterler kararıyor. Güneşi LobbySkyController çizer.
local LOBBY_DAY: Types.SkyProfile = {
	Sky = LOBBY_NIGHT.Sky, -- aynı Roblox gökyüzü; yıldızlar ve ay yalnız gece saatinde görünür
	Lighting = {
		ClockTime = 13.8,
		Brightness = 2.6,
		ExposureCompensation = 0,
		Ambient = rgb(128, 126, 138),
		OutdoorAmbient = rgb(160, 160, 176),
		ColorShift_Top = rgb(28, 20, 8),
		GeographicLatitude = 25, -- ışık soldan, 63 derece yüksekten gelir
	},
	Atmosphere = {
		Color = rgb(150, 180, 225),
		Decay = rgb(90, 125, 190),
		Density = 0.25,
		Haze = 0.4,
		Glare = 0,
		Offset = 0.1,
	},
	-- Turuncu ton yok, gölgeler siyaha düşmez, parlama az.
	Effects = {
		Grade = { Brightness = 0, Contrast = 0.06, Saturation = 0.08, TintColor = rgb(255, 251, 246) },
		Bloom = { Intensity = 0.35, Size = 24, Threshold = 1.1 },
		SunRays = { Intensity = 0, Spread = 0.8 },
	},
}

-- true: lobi yeniden gece olur. Studio'da denemek için: Play'de N tuşu (Dev/LobbyNightDebug) ya da
-- Workspace'e SwarmLobbyNight = true niteliği.
local LOBBY_IS_NIGHT = false

local settings: Types.SkySettings = {
	Lobby = if LOBBY_IS_NIGHT then LOBBY_NIGHT else LOBBY_DAY,
	LobbyNight = LOBBY_NIGHT,
	-- Config/Maps Id -> gökyüzü
	Maps = {
		map_endless_keep = ENDLESS_KEEP,
		map_moonlit_shrine = CRIMSON_TIDE,
	},
}

return settings
