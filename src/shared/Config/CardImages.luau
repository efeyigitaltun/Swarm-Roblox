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
	-- Kart çerçevesi, Seri A2 Alt1 kompakt (art/kartlar/seri-A2-alt1/kart_A2_alt1_<nadirlik>.png)
	Frames = {
		Common = "rbxassetid://119597572506639", -- kart_A2_alt1_common.png
		Rare = "rbxassetid://113740725464189", -- kart_A2_alt1_rare.png
		Epic = "rbxassetid://104747733390927", -- kart_A2_alt1_epic.png
		Legendary = "rbxassetid://107651500207048", -- kart_A2_alt1_legendary.png
		Mythic = "rbxassetid://99947353617083", -- kart_A2_alt1_mythic.png
	},
	-- Kart ortasındaki silah ikonu, anahtar = silah ID'si (art/silahlar/<id>.png)
	WeaponIcons = {
		weapon_kunai = "rbxassetid://100843238959490", -- weapon_kunai.png
	},
}

return cardImages
