--!strict
-- Seviye atlama kartının görselleri (Kişi 3 ile sözleşme).
-- Kaynak PNG'ler: art/kartlar/seri-A2/ ve art/silahlar/. Roblox'a yüklenip buraya asset ID'si yazılır.
-- ID'ler şimdilik Kişi 3'ün kişisel hesabından; grup kurulunca yeniden yüklenip değiştirilecek.
-- Boş string = henüz yüklenmedi; istemci bu durumda düz renkli yer tutucu çizer.
local Types = require(script.Parent.Parent.Types)

export type CardImageSettings = {
	Frames: { [Types.Rarity]: string },
	WeaponIcons: { [string]: string },
}

local cardImages: CardImageSettings = {
	-- Kart çerçevesi, Seri A2 (art/kartlar/seri-A2/kart_A2_<nadirlik>.png)
	Frames = {
		Common = "rbxassetid://81860678170233", -- kart_A2_common.png
		Rare = "rbxassetid://119091630897990", -- kart_A2_rare.png
		Epic = "rbxassetid://120791065578345", -- kart_A2_epic.png
		Legendary = "rbxassetid://102765266800262", -- kart_A2_legendary.png
		Mythic = "rbxassetid://105269280776182", -- kart_A2_mythic.png
	},
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://111185855011801", -- weapon_kunai.png
	},
}

return cardImages
