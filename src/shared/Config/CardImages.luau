--!strict
-- Seviye atlama kartının görselleri (Kişi 3 ile sözleşme).
-- Kaynak PNG'ler: art/kartlar/seri-A2-alt1/ ve art/silahlar/. Roblox'a yüklenip buraya asset ID'si yazılır.
-- ID'ler şimdilik Kişi 3'ün kişisel hesabından; grup kurulunca yeniden yüklenip değiştirilecek.
-- Boş string = henüz yüklenmedi; istemci bu durumda düz renkli yer tutucu çizer.
local Types = require(script.Parent.Parent.Types)

export type CardImageSettings = {
	Frames: { [Types.Rarity]: string },
	WeaponIcons: { [string]: string },
}

local cardImages: CardImageSettings = {
	-- Kart çerçevesi, Seri A2 Alt1 kompakt (art/kartlar/seri-A2-alt1/kart_A2_alt1_<nadirlik>.png)
	Frames = {
		Common = "rbxassetid://126580496136583", -- kart_A2_alt1_common.png
		Rare = "rbxassetid://135805950669104", -- kart_A2_alt1_rare.png
		Epic = "rbxassetid://100186858760186", -- kart_A2_alt1_epic.png
		Legendary = "rbxassetid://128146666526323", -- kart_A2_alt1_legendary.png
		Mythic = "rbxassetid://86837793584476", -- kart_A2_alt1_mythic.png
	},
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://111185855011801", -- weapon_kunai.png
	},
}

return cardImages
