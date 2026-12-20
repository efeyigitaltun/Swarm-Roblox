--!strict
-- Seviye atlama kartının görselleri (Kişi 3 ile sözleşme).
-- Kaynak PNG'ler: art/kartlar/seri-A2-bos/, art/silahlar/ ve art/pasifler/. Roblox'a yüklenip buraya asset ID'si yazılır.
-- ID'ler oyunun sahibinin (Efe) hesabına yüklü; grup kurulunca yeniden yüklenip değiştirilecek.
-- Boş string = henüz yüklenmedi; istemci bu durumda düz renkli yer tutucu çizer.
local Types = require(script.Parent.Parent.Types)

export type CardImageSettings = {
	Frames: { [Types.Rarity]: string },
	WeaponIcons: { [string]: string },
	PassiveIcons: { [string]: string },
}

local cardImages: CardImageSettings = {
	-- Kart çerçevesi, Seri A2 boş (art/kartlar/seri-A2-bos/frame_<nadirlik>.png; yazı ve ikon kodda)
	Frames = {
		Common = "rbxassetid://105137609932541", -- frame_common.png
		Uncommon = "rbxassetid://96090913456434", -- frame_uncommon.png
		Rare = "rbxassetid://99226958884594", -- frame_rare.png
		Epic = "rbxassetid://111127553517373", -- frame_epic.png
		Legendary = "rbxassetid://77757828164461", -- frame_legendary.png
		Mythic = "rbxassetid://76097025271057", -- frame_mythic.png
	},
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://86459025132893",
		weapon_kunai_storm = "rbxassetid://137486590381038",
		weapon_shuriken = "rbxassetid://79227174978684",
		weapon_shuriken_barrage = "rbxassetid://118515522420340",
		weapon_katana = "rbxassetid://72652549128874",
		weapon_moon_slash = "rbxassetid://103686947770430",
		weapon_thunderbolt = "rbxassetid://131098861873593",
		weapon_storm_cloud = "rbxassetid://91425320777128",
		weapon_aqua_splash = "rbxassetid://121210679157124",
		weapon_tsunami = "rbxassetid://126522385348321",
		weapon_sun_axe = "rbxassetid://110464298897707",
		weapon_pride_axe = "rbxassetid://113119691011933",
		weapon_sand_tornado = "rbxassetid://99944983172837",
		weapon_desert_storm = "rbxassetid://118081907824470",
		weapon_petal_blades = "rbxassetid://103294125734913",
		weapon_blossom_ring = "rbxassetid://86662969128102",
		weapon_ice_walker = "rbxassetid://70419215301083",
		weapon_ice_age = "rbxassetid://119197391019388",
		weapon_bloodshot = "rbxassetid://104561786453862",
		weapon_supernova = "rbxassetid://102663104123617",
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
