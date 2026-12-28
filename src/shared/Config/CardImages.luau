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
		-- Aşağıdakiler Hidora Games grubuna yüklü.
		weapon_quincy_arrow = "rbxassetid://74372988118167",
		weapon_echo_arrow = "rbxassetid://109719463451393",
		weapon_lava_staff = "rbxassetid://96512107930093",
		weapon_eruption = "rbxassetid://138881942119721",
		weapon_grand_shears = "rbxassetid://136167834667237",
		-- Kansız sürüm (weapon_blood_shears_v2). İlk görsel (82362239860887) kan yüzünden ihlal aldı, kullanılmaz.
		weapon_blood_shears = "rbxassetid://70837749339414",
		weapon_cain_abel = "rbxassetid://140054141915287",
		weapon_sin_virtue = "rbxassetid://72023978550252",
		weapon_hornet = "rbxassetid://127325058328384",
		weapon_raiko = "rbxassetid://135764660105769",
		weapon_spear_of_heaven = "rbxassetid://86709640343877",
		weapon_last_chance = "rbxassetid://100154236939326",
		weapon_longinus = "rbxassetid://103108638290363",
		weapon_divine_rupture = "rbxassetid://120541510300453",
		weapon_enuma = "rbxassetid://127000948635604",
		weapon_elish = "rbxassetid://100546616375432",
	},
	-- Kart ortasındaki pasif ikonu, anahtar = pasif kart ID'si (art/pasifler/<id>.png). Olmayan pasifte ikon gizlenir.
	PassiveIcons = {
		passive_damage = "rbxassetid://101625023835128",
		passive_attack_speed = "rbxassetid://137871052095755",
		passive_crit_chance = "rbxassetid://102048397040767",
		passive_crit_damage = "rbxassetid://73987537959365",
		passive_boss_damage = "rbxassetid://110266311138698",
		passive_projectile_count = "rbxassetid://103291655245649",
		passive_bounce = "rbxassetid://135090678759048",
		passive_area = "rbxassetid://115808896865906",
		passive_max_hp = "rbxassetid://90174195639588",
		passive_regen = "rbxassetid://136734685963324",
		passive_life_steal = "rbxassetid://95477433335092",
		passive_armor = "rbxassetid://103512296200094",
		passive_damage_reflect = "rbxassetid://136222612291716",
		passive_dodge = "rbxassetid://102274801533209",
		passive_move_speed = "rbxassetid://97097992575614",
		passive_pickup_range = "rbxassetid://122051966832700",
		passive_xp_gain = "rbxassetid://78785844613108",
		passive_gold_gain = "rbxassetid://140619923098095",
		passive_luck = "rbxassetid://107408433546506",
		passive_triumviratus = "rbxassetid://138341606935026",
	},
}

return cardImages
