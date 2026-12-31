--!strict
-- Run haritalarının istemcide çizilen canlı efektleri (MapEffectsController). Haritanın modeli maps/<ModelName>.rbxm;
-- buradaki adlar o modelin içindeki parçalardır. Kaydı olmayan haritada hiçbir şey çalışmaz.
-- Sınır parıltısı sadece görseldir: oyuncuyu haritanın görünmez duvarları tutar.
local Types = require(script.Parent.Parent.Types)

-- Kızıl Gelgit: siyaha yakın deniz, tapınağın sudaki yansıması. Yansıma, suyun altında duran ters çevrilmiş
-- sade modeldir; su katmanlarının saydamlığı ne kadar belirgin görüneceğini belirler (arttıkça belirginleşir).
local CRIMSON_TIDE: Types.MapEffectProfile = {
	SurfaceClearance = 0.6,
	Water = {
		{ Name = "Su1", Transparency = 0.55, LowTransparency = 0.35, Tile = 210, Velocity = Vector2.new(1.6, 0.9) },
		{ Name = "Su2", Transparency = 0.6, LowTransparency = 1, Tile = 310, Velocity = Vector2.new(-1.1, 1.4) },
	},
	Embers = { Name = "Kor", Rate = 14, LowRate = 5 },
	Ripple = {
		Template = "Halka",
		Stride = 5.5,
		Life = 0.7,
		StartRadius = 0.6,
		EndRadius = 3,
		Transparency = 0.6,
		Color = Color3.fromRGB(120, 205, 215),
	},
	Boundary = {
		Radius = 72,
		Near = 14,
		Spread = 16,
		Height = 0.35, -- yüksek olursa cam duvar gibi görünür
		Transparency = 0.35,
		Color = Color3.fromRGB(255, 42, 26),
	},
}

local settings: Types.MapEffectSettings = {
	LowQualityLevel = 4, -- 1..10
	Maps = {
		map_moonlit_shrine = CRIMSON_TIDE,
	},
}

return settings
