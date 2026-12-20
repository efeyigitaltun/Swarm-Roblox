--!strict
-- Boss giriş ve ölüm sinematiği (Kişi 3, Osman'ın isteği). Boss doğunca ve ölünce run kısa bir süre
-- durur (moblar, mermiler, silahlar, oyuncular), bütün oyuncular aynı anı sunucu saatiyle izler: kamera
-- bossa döner, sinema şeritleri, bossun adı, animasyon ve VFX. Sinematik bitince kart ekranı açılır.
--
-- Animasyon: modelin Animations klasöründe "Intro" varsa o oynar, yoksa IntroAnimation (bir saldırı
-- animasyonu). Ölümde modelin hazır "Death" animasyonu oynar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.BossCinematicSettings = {
	Enabled = true,
	IntroDuration = 4,
	DeathDuration = 3,
	DefaultColor = Color3.fromRGB(255, 70, 60),
	Bosses = {
		boss_demon_lord = { IntroAnimation = "summon", Color = Color3.fromRGB(220, 30, 50) },
		boss_upper_moon_warrior = { IntroAnimation = "shockwave", Color = Color3.fromRGB(90, 170, 255) },
		boss_crescent_moon_demon = { IntroAnimation = "moon_dance", Color = Color3.fromRGB(190, 120, 255) },
		boss_stone_golem = { Color = Color3.fromRGB(200, 170, 120) },
		boss_ancient_golem = { Color = Color3.fromRGB(120, 220, 160) },
	},
}

return settings
