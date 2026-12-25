--!strict
-- Sandık görsellerinin kareleri: hangi nadirlik hangi sayfada, kare kaç birim ve nereye oturur. ChestView (duran
-- sandıklar) ve ChestScene (açılış) kullanır. Yeni sandıklar iki sayfadır (ui_chest_<nadirlik>_a / _b), her sayfada
-- 2x2 kare; sırası FRAMES yorumunda. Mitik hâlâ eski iki karelik şeritlerdedir (ui_chest3d_mythic_closed / _open).
local DesignKit = require(script.Parent.DesignKit)

local ChestArt = {}

local CELL = 512
local STAND_W, STAND_H = 620, 220
local OLD_OPEN_SCALE = 9.4 / 7.9 -- eski şeritte açık karelerde sandık daha küçük çizili

-- Size: karenin boyu (sahne birimi); X, Y: karenin içinde sandığın yere değdiği nokta (0..1).
type Sheet = { Size: number, X: number, Y: number }
local SHEETS: { [string]: Sheet } = {
	Common = { Size = 507, X = 0.5, Y = 0.9615 },
	Rare = { Size = 546, X = 0.5314, Y = 0.96 },
	Epic = { Size = 530.4, X = 0.5, Y = 0.9632 },
	Legendary = { Size = 561, X = 0.5165, Y = 0.9529 },
}
local STANDS: { [string]: number } = { Common = 0, Rare = 1, Epic = 2, Legendary = 3 }

-- Kareler:
--   Common     1 mühürlü, 2 zorlanan, 3 mühür yırtık, 4-6 kapak kalkar, 7 kapak fazla geriye gider, 8 açık
--   Rare       1 katana takılı, 2 katanasız, 3 sadece kın takılı, 4-6, 7, 8
--   Epic       1 kapalı, 2 kilit dönük, 3 yelpaze yarı kapalı, 4 yelpaze kapalı, 5-6 kapak kalkar, 7, 8
--   Legendary  1 kapalı, 2 aralık, 3-6 kapak kalkar, 7, 8
ChestArt.FULLY_OPEN = 8
ChestArt.PAGES = { "common", "rare", "epic", "legendary" }

function ChestArt.isNew(rarity: string): boolean
	return SHEETS[rarity] ~= nil
end

-- Kapağın açılma karesi; since: açılmaya başlayalı kaç sn oldu.
function ChestArt.lidFrame(rarity: string, since: number): number
	if since >= 0.56 then
		return 8
	elseif since >= 0.36 then
		return 7
	elseif rarity == "Epic" then
		return if since < 0.06 then 4 elseif since < 0.2 then 5 else 6
	elseif rarity == "Legendary" then
		return if since < 0.08
			then 2
			elseif since < 0.15 then 3
			elseif since < 0.2 then 4
			elseif since < 0.26 then 5
			else 6
	end
	return if since < 0.06
		then (if rarity == "Rare" then 2 else 3)
		elseif since < 0.16 then 4
		elseif since < 0.24 then 5
		else 6
end

function ChestArt.setFrame(chest: ImageLabel, rarity: string, index: number, sx: number, sy: number)
	local sheet = SHEETS[rarity]
	local cell = (index - 1) % 4
	DesignKit.setImage(chest, `ui_chest_{string.lower(rarity)}_{if index <= 4 then "a" else "b"}`)
	chest.ImageRectSize = Vector2.new(CELL, CELL)
	chest.ImageRectOffset = Vector2.new(cell % 2 * CELL, cell // 2 * CELL)
	chest.AnchorPoint = Vector2.new(sheet.X, sheet.Y)
	chest.Size = UDim2.fromOffset(sheet.Size * sx, sheet.Size * sy)
end

-- Eski şerit (Mitik): 1 kapalı, 2 aralık, 3 yarı açık, 4 açık. width, height: kapalı karedeki boy.
function ChestArt.setOldFrame(chest: ImageLabel, rarity: string, pose: number, width: number, height: number)
	local opened = pose > 2
	DesignKit.setImage(chest, `ui_chest3d_{string.lower(rarity)}_{if opened then "open" else "closed"}`)
	chest.ImageRectSize = Vector2.new(1024, 512)
	chest.ImageRectOffset = Vector2.new(0, if pose % 2 == 0 then 512 else 0)
	chest.AnchorPoint = Vector2.new(0.5, 1)
	local scale = if opened then OLD_OPEN_SCALE else 1
	chest.Size = UDim2.fromOffset(width * scale, height * scale)
end

-- Sandığın altlığı. down: açılışta aşağı kaydığı yol; ground: sandığın yere değdiği y (altlığın çerçevesinde).
function ChestArt.setStand(stand: ImageLabel, rarity: string, ground: number, down: number)
	local row = STANDS[rarity]
	if row then
		stand.Position = UDim2.fromOffset(320 - STAND_W / 2, ground - 142 + down)
	else
		stand.Position = UDim2.fromOffset(320 - 575 / 2, ground - 120 + down)
	end
end

function ChestArt.styleStand(stand: ImageLabel, rarity: string)
	local row = STANDS[rarity]
	if row then
		DesignKit.setImage(stand, "ui_chest_stands")
		stand.ImageRectOffset = Vector2.new(0, row * 256)
		stand.ImageRectSize = Vector2.new(721, 256)
		stand.Size = UDim2.fromOffset(STAND_W, STAND_H)
	else
		stand.ImageColor3 = DesignKit.TILE_COLORS[rarity].Top
	end
	stand.BackgroundTransparency = 1
end

return ChestArt
