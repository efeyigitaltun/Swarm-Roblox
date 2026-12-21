--!strict
-- F2-5 evrimi Blossom Ring: weapon_petal_blades 5. seviyede buna dönüşür. İç içe iki yaprak halkası ters yönlere
-- sürekli döner (yapraklar ikiye bölünür: OrbitRadius ve SecondOrbitRadius), hiç kapanmaz.
-- Denge hedefi: Epic evo ~440; Ekin geniş alan için ~490 seçti (Area 2.75, halkalar 10.5 / 5.5). Cooldown sadece güncelleme aralığı, Range kullanılmaz.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Ekin: Petal Blades ve Blossom Ring hasarı +%15.
-- Ekin: Petal Blades'teki değişiklikler buna da: dönme x2, vuruş aralığı 0.4, hasar +%10.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_blossom_ring",
	DisplayNameKey = "Weapon.BlossomRing.Name",
	DescriptionKey = "Weapon.BlossomRing.Desc",
	ModelName = "BlossomRing",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 15.4, -- Ekin: +%10 (14), Petal ile aynı
			Cooldown = 0.1,
			Projectiles = 10,
			Range = 0,
			Area = 2.75,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4, Petal ile aynı
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 10.5,
			SecondOrbitRadius = 5.5,
			OrbitSpeed = 1.6, -- Ekin: dönme hızı x2 (0.8), Petal ile aynı
		},
	},
}

return config
