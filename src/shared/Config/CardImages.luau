--!strict
-- Seviye atlama kartının görselleri (Kişi 3 ile sözleşme).
-- Kaynak PNG'ler: art/kartlar/seri-A2-alt1/ ve art/silahlar/. Roblox'a yüklenip buraya asset ID'si yazılır.
-- ID'ler oyunun sahibinin (Efe) hesabına yüklü; grup kurulunca yeniden yüklenip değiştirilecek.
-- Boş string = henüz yüklenmedi; istemci bu durumda düz renkli yer tutucu çizer.
local Types = require(script.Parent.Parent.Types)

export type CardImageSettings = {
	Frames: { [Types.Rarity]: string },
	WeaponIcons: { [string]: string },
}

local cardImages: CardImageSettings = {
	-- Kart çerçevesi, Seri A2 boş (art/kartlar/seri-A2-bos/frame_<nadirlik>.png; yazı ve ikon kodda)
	Frames = {
		Common = "rbxassetid://105137609932541", -- frame_common.png
		Rare = "rbxassetid://99226958884594", -- frame_rare.png
		Epic = "rbxassetid://111127553517373", -- frame_epic.png
		Legendary = "rbxassetid://77757828164461", -- frame_legendary.png
		Mythic = "rbxassetid://76097025271057", -- frame_mythic.png
	},
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://131214550926970", -- weapon_kunai.png
	},
}

return cardImages
