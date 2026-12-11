--!strict
-- İstemcinin çizebildiği mermi ve efekt görsellerinin listesi (Kişi 3 ile sözleşme).
-- Silah/Soul modülündeki VisualId ve EffectId bu listede olmalı; ağda sıra numarasıyla gider.
-- Model: ReplicatedStorage.Assets.Projectiles.<ad> / Assets.Effects.<ad>, kök parça "Root".
-- Model yoksa istemci basit bir yer tutucu çizer.
-- Yeni ad SONA eklenir (sıra değişirse eski istemciler yanlış görsel çizer).
local Types = require(script.Parent.Parent.Types)

local visuals: Types.VisualSettings = {
	Projectiles = {
		"Kunai",
	},
	Effects = {
		"SpiritPulse",
		"BossTelegraph", -- boss saldırısından önce uyarı halkası (Radius = saldırı menzili)
		"ArcSlash",
		"MoonSlash",
		"Lightning", -- yıldırım vuruşu (Position = vurulan mob)
		"StormCloud", -- dolaşan fırtına bulutu (Position = bulut, Radius = altındaki yıldırım alanı)
	},
}

return visuals
