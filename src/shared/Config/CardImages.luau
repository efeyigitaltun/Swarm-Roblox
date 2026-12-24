--!strict
-- Seviye atlama kartının ikonları (Kişi 3 ile sözleşme).
-- Kaynak PNG'ler: art/silahlar/ ve art/pasifler/. Roblox'a yüklenip buraya asset ID'si yazılır.
-- ID'ler oyunun sahibinin (Efe) hesabına yüklü; grup kurulunca yeniden yüklenip değiştirilecek.
-- Boş string = henüz yüklenmedi; istemci bu durumda düz renkli yer tutucu çizer.
export type CardImageSettings = {
	WeaponIcons: { [string]: string },
	PassiveIcons: { [string]: string },
}

local cardImages: CardImageSettings = {
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://101031317310421",
		weapon_kunai_storm = "rbxassetid://72046661417485",
		weapon_shuriken = "rbxassetid://138918038931655",
		weapon_shuriken_barrage = "rbxassetid://96583959765222",
		weapon_katana = "rbxassetid://119232051029648",
		weapon_moon_slash = "rbxassetid://95040119949362",
		weapon_thunderbolt = "rbxassetid://120611244602747",
		weapon_storm_cloud = "rbxassetid://83240333826067",
		weapon_aqua_splash = "rbxassetid://77182379658663",
		weapon_tsunami = "rbxassetid://93710565579715",
		weapon_sun_axe = "rbxassetid://81971296571272",
		weapon_pride_axe = "rbxassetid://88185478756840",
		weapon_sand_tornado = "rbxassetid://108955216440999",
		weapon_desert_storm = "rbxassetid://130597128169470",
		weapon_petal_blades = "rbxassetid://120037460821830",
		weapon_blossom_ring = "rbxassetid://135104405893551",
		weapon_ice_walker = "rbxassetid://75105075324877",
		weapon_ice_age = "rbxassetid://96731735509083",
		weapon_bloodshot = "rbxassetid://117536009052177",
		weapon_supernova = "rbxassetid://124204627519262",
		-- Aşağıdaki dördü Hidora Games grubuna yüklü.
		weapon_quincy_arrow = "rbxassetid://74372988118167",
		weapon_echo_arrow = "rbxassetid://109719463451393",
		weapon_lava_staff = "rbxassetid://96512107930093",
		weapon_eruption = "rbxassetid://138881942119721",
	},
	-- Kart ortasındaki pasif ikonu, anahtar = pasif kart ID'si (art/pasifler/<id>.png). Olmayan pasifte ikon gizlenir.
	PassiveIcons = {
		passive_damage = "rbxassetid://77111315117456",
		passive_attack_speed = "rbxassetid://73868468881881",
		passive_crit_chance = "rbxassetid://95032299213405",
		passive_crit_damage = "rbxassetid://119962607036822",
		passive_boss_damage = "rbxassetid://126443395835570",
		passive_projectile_count = "rbxassetid://134957818951880",
		passive_bounce = "rbxassetid://89918610591484",
		passive_area = "rbxassetid://123515889125622",
		passive_max_hp = "rbxassetid://129189486579967",
		passive_regen = "rbxassetid://94393369529049",
		passive_life_steal = "rbxassetid://115841075864710",
		passive_armor = "rbxassetid://130885336945485",
		passive_damage_reflect = "rbxassetid://112918305186341",
		passive_dodge = "rbxassetid://115234766471011",
		passive_move_speed = "rbxassetid://76692578559660",
		passive_pickup_range = "rbxassetid://114307042270883",
		passive_xp_gain = "rbxassetid://104446164361508",
		passive_gold_gain = "rbxassetid://86122710699305",
		passive_luck = "rbxassetid://95018286341558",
		passive_triumviratus = "rbxassetid://71855217046986",
	},
}

return cardImages
