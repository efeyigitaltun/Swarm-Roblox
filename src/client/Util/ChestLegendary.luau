--!strict
-- Efsanevi sandığın arka planı ve açılışı (Util/ChestScene çağırır). Yapraklar ekranı kapatır; tilki sonbahar
-- yolundan kuleye koşar, salonda sandık iner, tilki patisiyle dokununca kapak açılır.
--   Yol    düz görseller dünyadaki yerine göre dizilir; yeri ve boyu her karede kameradan hesaplanır (3D model yok)
--   Salon  tek geniş görsel; kamera yerine görselin baktığı nokta ve yakınlığı değişir
-- Bütün parçalar bir kez kurulur. Kamera yolu ve tilki kareleri Util/ChestLegendaryData'da. Koordinatlar 1920x1080
-- tasarım pikseli, dünya birimi yaklaşık bir basamak eninin 1,6 katıdır; -z kuleye doğrudur.
local Data = require(script.Parent.ChestLegendaryData)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make, frame = UiBuild.make, DesignKit.frame
local WHITE = Color3.new(1, 1, 1)
local hex = Color3.fromHex

local ChestLegendary = {}

local HALL_AT = 6.2 -- salon sahnesi başlar
local HALL_RATE = 1.4 -- salon sahnesi kapak açılana kadar bu kadar hızlı akar
local LANDS, TOUCH, ROPE, OPENS = 1.62, 3, 4.02, 4.28 -- salon süresi: sandık iner, tilki dokunur, halat, kapak
ChestLegendary.OPEN_AT = HALL_AT + OPENS / HALL_RATE
ChestLegendary.COVERED = 0.38 -- yapraklar ekranı kapladı, arkada sahne değişir
local RUN_AT, TOP_AT = 1.5, 4.95 -- tilki koşmaya başlar, merdivenin tepesine varır

-- Görsel parçaları (sayfa, x, y, en, boy) ---------------------------------------------------------
type Piece = { Page: string, X: number, Y: number, W: number, H: number }
local function piece(page: string, x: number, y: number, w: number, h: number): Piece
	return { Page = page, X = x, Y = y, W = w, H = h }
end
local TREES = { piece("tree", 0, 60, 512, 512), piece("tree", 512, 60, 512, 512) }
local STATUE, LANTERN = piece("tree", 0, 640, 260, 384), piece("tree", 260, 640, 230, 382)
local BUSH, ROCK = piece("tree", 490, 640, 330, 190), piece("tree", 490, 832, 230, 190)
local PAW, LEAF = piece("tree", 730, 840, 140, 184), piece("tree", 893, 676, 84, 90)
local STAIRS = { piece("path", 0, 0, 1024, 128), piece("path", 0, 128, 1024, 128), piece("path", 0, 256, 1024, 128) }
local FLOORS = { piece("path", 0, 384, 1024, 128), piece("path", 0, 512, 1024, 128) }
local GROUND, LOG = piece("path", 0, 642, 1024, 236), piece("path", 0, 880, 1024, 144)
local GATE, ENTRANCE = piece("gate", 0, 0, 1024, 436), piece("gate", 0, 575, 800, 443)
local DOORWAY = piece("gate", 812, 577, 201, 296)
local TOWER, CLOUD, FAR_TREES =
	piece("tower", 0, 0, 682, 1024), piece("tower", 690, 8, 328, 150), piece("tower", 684, 300, 340, 218)
local HALO, CRANE = piece("fx", 0, 0, 512, 512), piece("fx", 520, 0, 266, 166)
local BIG_LEAVES = { piece("fx", 535, 286, 230, 234), piece("fx", 785, 286, 230, 234) }
local GOLD_CLOUD, RING = piece("fx", 6, 534, 488, 132), piece("fx", 540, 570, 440, 440)

-- Dünya ---------------------------------------------------------------------------------------
local STEP_DEPTH, STEP_RISE = 0.62, 0.205
local LOW_STEPS, HIGH_STEPS = 20, 24
local LOW_END, HIGH_START, HIGH_END, TOWER_Z = -12.4, -18.8, -33.68, -44.68
local LANDING_Y, TOP_Y = 4.1, 9.02
local GATE_Z = -13.9
local FAR = -70

local function groundY(z: number): number
	if z > 0 then
		return 0
	elseif z > LOW_END then
		return -z / STEP_DEPTH * STEP_RISE
	elseif z > HIGH_START then
		return LANDING_Y
	elseif z > HIGH_END then
		return LANDING_Y + (HIGH_START - z) / STEP_DEPTH * STEP_RISE
	end
	return TOP_Y
end

local function part(time: number, from: number, to: number): number
	return math.clamp((time - from) / (to - from), 0, 1)
end
local function smooth(time: number, from: number, to: number): number
	local k = part(time, from, to)
	return k * k * (3 - 2 * k)
end
local function easeOut(k: number): number
	return 1 - (1 - k) ^ 3
end
local function easeBack(k: number): number
	return 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2
end
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function rnd(index: number): number
	local value = math.sin(index * 127.1 + 311.7) * 43758.5453
	return value - math.floor(value)
end

-- Kurma ---------------------------------------------------------------------------------------
local function setPiece(object: ImageLabel, from: Piece, mirror: boolean?)
	object.ImageRectOffset = Vector2.new(if mirror then from.X + from.W else from.X, from.Y)
	object.ImageRectSize = Vector2.new(if mirror then -from.W else from.W, from.H)
end

local function sprite(parent: Instance, from: Piece, mirror: boolean?): ImageLabel
	local object = DesignKit.image(parent, `ui_chest_legendary_{from.Page}`, 0, 0, 10)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundTransparency = 1
	setPiece(object, from, mirror)
	return object
end

-- Ortak ui_chest_fx sayfası: yuvarlak parıltı ve ışık hüzmesi.
local function glow(parent: Instance, color: Color3): ImageLabel
	local object = DesignKit.image(parent, "ui_chest_fx", 0, 0, 10)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundTransparency = 1
	object.ImageRectOffset, object.ImageRectSize = Vector2.zero, Vector2.new(256, 256)
	object.ImageColor3 = color
	return object
end
local function beam(parent: Instance, color: Color3): ImageLabel
	local object = glow(parent, color)
	object.ImageRectOffset, object.ImageRectSize = Vector2.new(256, 0), Vector2.new(128, 512)
	return object
end

local function block(parent: Instance, name: string, color: Color3, round: boolean?): Frame
	local object = frame(parent, name, 0, 0, 10, 10)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundColor3 = color
	object.BackgroundTransparency = 0
	object.BorderSizePixel = 0
	if round then
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, object)
	end
	return object
end

local function place(object: GuiObject, x: number, y: number, w: number, h: number, rotation: number?)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
	object.Rotation = rotation or 0
end

local function pool(count: number, create: (number) -> any): { any }
	local list = table.create(count)
	for index = 1, count do
		list[index] = create(index)
	end
	return list
end

local function gradient(parent: Instance, points: { { any } })
	local list = {}
	for index, point in points do
		list[index] = ColorSequenceKeypoint.new(point[1], hex(point[2]))
	end
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(list) }, parent)
end

-- Uzaktaki arkada: z küçüldükçe ZIndex küçülür.
local function layer(z: number): number
	return math.floor((z - FAR) * 20) + 10
end

-- Dünyada dik duran görsel: (X, Y) alt ortası, Z yeri, W x H boyu.
type Prop = { Object: ImageLabel, X: number, Y: number, Z: number, W: number, H: number }
-- Yatan sıra (basamak, taş, yaprak örtüsü): ön kenarı (Y, Z), arka kenarı (BackY, BackZ); Share: görselin alt
-- kenarından arka kenarın çizildiği yere kadarki payı.
type Row = {
	Object: ImageLabel,
	X: number,
	Y: number,
	Z: number,
	W: number,
	BackY: number,
	BackZ: number,
	Share: number,
}

local function buildWorld(parent: Instance)
	local group = frame(parent, "JourneyFrame", 0, 0, 1920, 1080)
	group.Visible = false
	local sky = block(group, "SkyFrame", WHITE)
	gradient(sky, { { 0, "2f7fd6" }, { 0.4, "63aeea" }, { 0.7, "bfe0ee" }, { 0.86, "ffeec2" }, { 1, "ffd98a" } })
	local clouds = pool(5, function()
		local cloud = sprite(group, CLOUD)
		cloud.ZIndex = 2
		return cloud
	end)
	local soil = block(group, "SoilFrame", WHITE)
	soil.ZIndex = 4
	gradient(soil, { { 0, "eab04a" }, { 0.2, "d98a1c" }, { 1, "b86a14" } })

	local props: { Prop }, rows: { Row } = {}, {}
	local function prop(
		from: Piece,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		mirror: boolean?
	): ImageLabel
		local object = sprite(group, from, mirror)
		object.AnchorPoint = Vector2.new(0.5, 1)
		object.ZIndex = layer(z)
		table.insert(props, { Object = object, X = x, Y = y, Z = z, W = w, H = h })
		return object
	end
	local function row(
		from: Piece,
		x: number,
		y: number,
		z: number,
		w: number,
		backY: number,
		backZ: number,
		share: number,
		mirror: boolean?
	): ImageLabel
		local object = sprite(group, from, mirror)
		object.AnchorPoint = Vector2.new(0.5, 1)
		object.ZIndex = layer(z)
		table.insert(rows, {
			Object = object,
			X = x,
			Y = y,
			Z = z,
			W = w,
			BackY = backY,
			BackZ = backZ,
			Share = share,
		})
		return object
	end

	-- Kule, uzak ağaçlar, yoldaki kapı.
	for index = 1, 6 do
		prop(FAR_TREES, (index - 3.5) * 17, TOP_Y - 0.6, -62 + index % 2, 20, 12.8)
	end
	prop(TOWER, 0, TOP_Y - 0.4, TOWER_Z, 18.4, 27.6)
	local entrance = prop(ENTRANCE, 0, TOP_Y - 0.1, TOWER_Z + 0.05, 11.2, 6.2)
	local doorway = prop(DOORWAY, 0, TOP_Y + 1.42, TOWER_Z + 0.1, 1.9, 2.78)
	local doorGlow = glow(group, hex("ffd468"))
	doorGlow.ZIndex = layer(TOWER_Z + 0.2)
	prop(GATE, 0, LANDING_Y - 0.3, GATE_Z, 22.8, 9.7)

	-- Yol: iki merdiven ve üç düz taş yol.
	local function stairs(count: number, z0: number, y0: number)
		for index = 0, count - 1 do
			local z, y = z0 - index * STEP_DEPTH, y0 + (index + 1) * STEP_RISE
			row(STAIRS[index % 3 + 1], 0, y - 0.36, z, 6.4, y, z - 0.8, 0.69, index % 2 == 1)
		end
	end
	local function floor(count: number, z0: number, y: number, depth: number)
		for index = 0, count - 1 do
			local z = z0 - index * depth
			local stones = row(FLOORS[index % 2 + 1], 0, y - 0.12, z, 6.4, y, z - depth * 1.04, 1, index % 4 > 1)
			stones.ZIndex -= 6
		end
	end
	floor(10, 9.6, 0, 0.96)
	stairs(LOW_STEPS, 0, 0)
	floor(7, LOW_END, LANDING_Y, 0.92)
	stairs(HIGH_STEPS, HIGH_START, LANDING_Y)
	floor(10, HIGH_END, TOP_Y, 1.1)

	-- İki yanda yaprak örtüsü.
	for index = 0, 30 do
		local z = 9.5 - index * 1.9
		local back = z - 2.3
		for side = -1, 1, 2 do
			local rise = 0.15 + 0.3 * rnd(index + side * 40)
			local strip = row(
				GROUND,
				side * 9.6,
				groundY(z) - 0.7,
				z,
				14.4,
				groundY(back) + rise,
				back,
				0.86,
				(index + side) % 4 < 2
			)
			strip.ZIndex -= 12
		end
	end

	-- Ağaçlar, çalılar, taş tilkiler, fenerler, engeller.
	local count = 0
	for index = 0, 12 do
		for line = 1, 3 do
			for side = -1, 1, 2 do
				count += 1
				local z = 5.5 - index * 4.7 - line % 2 * 2.2 - (if side > 0 then 1.1 else 0) + (rnd(count) - 0.5) * 0.8
				local x = (if line == 1 then 6.6 elseif line == 2 then 10.4 else 14.8) + (rnd(count + 90) - 0.5) * 0.9
				local crowded = line == 1 and ((z < LOW_END + 1 and z > HIGH_START - 0.5) or z < HIGH_END + 3)
				if z < HIGH_END + 1 then
					x += 2.5
				end
				if not crowded then
					local size = 11.4 + 2.2 * rnd(count + 30)
					prop(TREES[count % 2 + 1], side * x, groundY(z) - 0.2, z, size, size, rnd(count + 7) > 0.5)
				end
			end
		end
	end
	for index = 0, 21 do
		local side = if index % 2 == 0 then -1 else 1
		local z = 0.5 - index * 1.55
		if z > LOW_END + 1 or z < HIGH_START - 1 then
			local size = 1.9 + 0.8 * rnd(index + 11)
			prop(BUSH, side * (4.7 + 2 * rnd(index)), groundY(z) - 0.1, z, size, size * 0.58, index % 3 == 0)
		end
	end
	prop(STATUE, -3.6, -0.1, 0.2, 2.6, 3.84)
	prop(STATUE, 3.6, -0.1, 0.2, 2.6, 3.84, true)
	local lamps = {}
	local function lamp(z: number, x: number, scale: number)
		for side = -1, 1, 2 do
			prop(LANTERN, side * x, groundY(z) - 0.1, z, 1.24 * scale, 2.06 * scale, side > 0)
			local light = glow(group, hex("ffb14a"))
			light.ZIndex = layer(z) + 1
			table.insert(
				lamps,
				{ Object = light, X = side * x, Y = groundY(z) + 1.15 * scale, Z = z, Size = 2.2 * scale }
			)
		end
	end
	for _, z in { -2.6, -6.2, -9.8, -20.4, -24.2, -28, -31.8 } do
		lamp(z, 3.35, 1)
	end
	lamp(-37.3, 4.3, 1.62)
	prop(LOG, 0, groundY(-7.6) - 0.03, -7.6, 7.6, 1.07)
	prop(ROCK, 2.35, groundY(-23) - 0.55, -22.3, 2.1, 1.75)
	prop(ROCK, -2.35, groundY(-26.4) - 0.55, -25.7, 2.1, 1.75, true)

	-- Uzaklık pusu: arkasındaki her şeyi ısıtır.
	local haze = pool(3, function(index)
		local object = block(group, `Haze_{index}`, hex("ffdf9a"))
		object.ZIndex = layer(-34 + (index - 1) * 11) + 1
		return object
	end)
	local steps = pool(#Data.STEPS, function(index)
		local object = sprite(group, PAW)
		object.ZIndex = layer(Data.STEPS[index][3]) + 3
		return object
	end)
	local shadow = glow(group, hex("3c1414"))
	shadow.ImageTransparency = 0.35
	local foxes = pool(4, function(index)
		local object = sprite(group, piece(`fox_{index}`, 0, 0, 10, 10))
		object.AnchorPoint = Vector2.zero
		return object
	end)
	local front = layer(12)
	local rays = pool(6, function(index)
		local object = beam(group, hex("ffecaa"))
		object.ZIndex = front
		object.ImageTransparency = 0.8 + 0.08 * rnd(index)
		return object
	end)
	local leaves = pool(30, function(index)
		local object = sprite(group, LEAF, index % 2 == 0)
		object.ZIndex = front + 1
		return object
	end)
	return {
		Group = group,
		Sky = sky,
		Clouds = clouds,
		Soil = soil,
		Props = props,
		Rows = rows,
		Entrance = entrance,
		Doorway = doorway,
		DoorGlow = doorGlow,
		Lamps = lamps,
		Haze = haze,
		Steps = steps,
		Shadow = shadow,
		Foxes = foxes,
		Rays = rays,
		Leaves = leaves,
	}
end

-- Salon: iki parça geniş görsel. Tuvalin sol üstü ekran koordinatında (-520, -440), boyu 2960x1640.
local HALL_LEFT, HALL_TOP, HALL_W, HALL_H = -520, -440, 2960, 1640
local CHEST_X, CHEST_Y = 913, 928 -- sandığın yere değdiği nokta
local CHEST_SCALE = 1.4 -- yakınlık 1 iken sandığın ölçeği
local TOUCH_X, TOUCH_Y = 1160, 776 -- patinin sandığa değdiği nokta
local FOX_SHIFT = -120 -- tilki kareleri sandığa bu kadar yaklaşır

local function buildHall(back: Instance, front: Instance)
	local group = frame(back, "HallFrame", 0, 0, 1920, 1080)
	group.Visible = false
	local scale = make("UIScale", {}, group) :: UIScale
	local walls = pool(2, function(index)
		local wall = sprite(group, piece(`hall_{index}`, 0, 0, 1024, 1024))
		wall.AnchorPoint = Vector2.zero
		place(wall, HALL_LEFT + (index - 1) * HALL_W / 2, HALL_TOP, HALL_W / 2 + 1, HALL_H)
		return wall
	end)
	local lights = {}
	for index, at in { { 400, 20 }, { 1687, -14 }, { 128, -168 }, { 1836, -239 }, { -87, 590 }, { 1961, 630 } } do
		lights[index] = glow(group, hex("ff9a3a"))
		place(lights[index], at[1], at[2], 420, 420)
	end
	local column = beam(group, hex("ffe296"))
	place(column, CHEST_X, 250, 980, 1380)
	local paws = pool(#Data.HALL_STEPS, function(index)
		local data = Data.HALL_STEPS[index]
		local object = sprite(group, PAW)
		object.Position = UDim2.fromOffset(data[1], data[2])
		return object
	end)
	local shine = glow(group, hex("ffd86a"))
	place(shine, CHEST_X, 520, 1900, 1900)
	local rays = pool(9, function(index)
		local object = beam(group, hex("ffeca0"))
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		local angle = (index - 5) * 0.26
		place(object, CHEST_X + math.sin(angle) * 640, 600 - math.cos(angle) * 640, 210, 1280, math.deg(angle) + 180)
		object.Rotation = math.deg(angle) + 180
		return object
	end)
	local shadow = glow(group, hex("28080e"))

	local over = frame(front, "HallFrontFrame", 0, 0, 1920, 1080)
	over.Visible = false
	local overScale = make("UIScale", {}, over) :: UIScale
	local foxes = pool(2, function(index)
		local object = sprite(over, piece(`hallfox_{index}`, 0, 0, 10, 10))
		object.AnchorPoint = Vector2.zero
		return object
	end)
	local rings = pool(3, function()
		local object = sprite(over, RING)
		object.ImageColor3 = hex("ffe28c")
		return object
	end)
	local touch = glow(over, hex("ffd45a"))
	local paw = sprite(over, PAW)
	local leaves = pool(56, function(index)
		return sprite(over, LEAF, index % 2 == 0)
	end)
	return {
		Group = group,
		Scale = scale,
		Walls = walls,
		Lights = lights,
		Column = column,
		Paws = paws,
		Shine = shine,
		Rays = rays,
		Shadow = shadow,
		Over = over,
		OverScale = overScale,
		Foxes = foxes,
		Rings = rings,
		Touch = touch,
		Paw = paw,
		Leaves = leaves,
	}
end

local IDLE_CLOUDS = { { 236, 400, 9, 700 }, { 470, 520, -7, 1900 }, { 520, 460, 8, 420 }, { 150, 300, -6, 2150 } }
local IDLE_CRANES = { { -520, 170, 54, 0 }, { -420, 250, 36, 1.3 }, { 560, 150, 46, 2.1 } }
local function buildIdle(parent: Instance)
	local group = frame(parent, "LegendaryFrame", 0, 0, 1920, 1080)
	group.Visible = false
	local halo = glow(group, hex("ff9a1f"))
	halo.ImageTransparency = 0.4
	place(halo, 960, 372, 2160, 2160)
	local sun = block(group, "SunFrame", WHITE, true)
	sun.BackgroundTransparency = 0.08
	place(sun, 960, 372, 632, 632)
	gradient(sun, { { 0, "fff0b4" }, { 0.55, "ffc545" }, { 1, "ff8a2a" } })
	local rings = pool(2, function(index)
		local ring = frame(group, `Ring_{index}`, 0, 0, 10, 10)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
		make("UIStroke", {
			Color = hex("ffe28c"),
			Thickness = if index == 1 then 6 else 4,
			Transparency = if index == 1 then 0.45 else 0.75,
		}, ring)
		return ring
	end)
	local beams = pool(6, function(index)
		local q = index - 3.5
		local object = beam(group, hex("ffb648"))
		local x0, y0, x1, y1 = 960 + q * 80, 492, 960 + q * 230, 1000
		local dx, dy = x1 - x0, y1 - y0
		place(object, (x0 + x1) / 2, (y0 + y1) / 2, 190, math.sqrt(dx * dx + dy * dy), -math.deg(math.atan2(dx, dy)))
		return object
	end)
	local cranes = pool(#IDLE_CRANES, function(index)
		return sprite(group, CRANE, index == 3)
	end)
	local clouds = pool(#IDLE_CLOUDS, function()
		local cloud = sprite(group, GOLD_CLOUD)
		cloud.ImageTransparency = 0.18
		return cloud
	end)
	return { Group = group, Rings = rings, Beams = beams, Cranes = cranes, Clouds = clouds }
end

local CURTAIN = 74
function ChestLegendary.build(panel: Instance, back: Instance, front: Instance, mid: Instance)
	local shade = block(mid, "LegendaryShadeFrame", hex("4a160e"))
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(1, 0.12),
		}),
	}, shade)
	local haloGlow = glow(mid, hex("ffe28a"))
	local halo = sprite(mid, HALO)
	-- Yaprak perdesi, beyaz geçiş ve sinema şeritleri her şeyin üstünde.
	local top = frame(panel, "LegendaryTopFrame", 0, 0, 1920, 1080)
	top.ZIndex = 9
	local flash = block(top, "FlashFrame", hex("fff0c4"))
	local bars = pool(2, function()
		return block(top, "BarFrame", hex("150a1c"))
	end)
	local curtain = pool(CURTAIN, function(index)
		return sprite(top, BIG_LEAVES[index % 2 + 1])
	end)
	return {
		Idle = buildIdle(back),
		World = buildWorld(back),
		Hall = buildHall(back, front),
		Shade = shade,
		HaloGlow = haloGlow,
		Halo = halo,
		Flash = flash,
		Bars = bars,
		Curtain = curtain,
	}
end
export type Legendary = typeof(ChestLegendary.build(nil :: any, nil :: any, nil :: any, nil :: any))

function ChestLegendary.hide(scene: Legendary)
	scene.Idle.Group.Visible = false
	scene.World.Group.Visible = false
	scene.Hall.Group.Visible, scene.Hall.Over.Visible = false, false
	scene.Shade.Visible, scene.HaloGlow.Visible, scene.Halo.Visible = false, false, false
	scene.Flash.Visible = false
	for _, list in { scene.Bars, scene.Curtain } do
		for _, object in list do
			object.Visible = false
		end
	end
end

function ChestLegendary.idle(scene: Legendary, time: number)
	local idle = scene.Idle
	idle.Group.Visible = true
	for index, ring in idle.Rings do
		local size = 2 * (316 + (if index == 1 then 22 else 52) + 3.5 * math.sin(time * 1.2 + index - 1))
		place(ring, 960, 372, size, size)
	end
	for index, light in idle.Beams do
		light.ImageTransparency = 1 - (0.2 + 0.1 * math.sin(time * 0.8 + index * 1.7))
	end
	for index, crane in idle.Cranes do
		local data = IDLE_CRANES[index]
		local beat = math.sin(time * 2.2 + data[4])
		local size = data[3] * 2.4
		local x = 960 + data[1] + math.sin(time * 0.5 + data[4]) * 16
		place(crane, x, data[2] + beat * 5, size, size * 0.62 * (0.86 + 0.14 * beat))
	end
	for index, cloud in idle.Clouds do
		local data = IDLE_CLOUDS[index]
		place(cloud, (data[4] + time * data[3]) % 2800 - 440, data[1], data[2], data[2] * 0.27)
	end
end

-- Yolculuk ------------------------------------------------------------------------------------
local camera = { X = 0, Y = 0, Z = 0, FoxX = 0, FoxY = 0, FoxZ = 0, Shadow = 0 }
local cosYaw, sinYaw, cosPitch, sinPitch, focal = 1, 0, 1, 0, 1000

local function aim(clock: number)
	local list = Data.CAMERA
	local at = math.clamp(clock / Data.CAMERA_STEP, 0, #list - 1.001)
	local index = math.floor(at)
	local k = at - index
	local a, b = list[index + 1], list[index + 2]
	camera.X, camera.Y, camera.Z = mix(a[1], b[1], k), mix(a[2], b[2], k), mix(a[3], b[3], k)
	local yaw, pitch = mix(a[4], b[4], k), mix(a[5], b[5], k)
	cosYaw, sinYaw, cosPitch, sinPitch = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
	focal = 540 / math.tan(math.rad(mix(a[6], b[6], k)) / 2)
	camera.FoxX, camera.FoxY, camera.FoxZ = mix(a[7], b[7], k), mix(a[8], b[8], k), mix(a[9], b[9], k)
	camera.Shadow = mix(a[10], b[10], k)
end

-- Dünyadaki noktanın ekrandaki yeri ve oradaki 1 birimin pikseli (kameranın arkasındaysa 0).
local function project(x: number, y: number, z: number): (number, number, number)
	local dx, dy, dz = x - camera.X, y - camera.Y, z - camera.Z
	local side = dx * cosYaw - dz * sinYaw
	local ahead = -dx * sinYaw - dz * cosYaw
	local depth = ahead * cosPitch + dy * sinPitch
	if depth < 0.3 then
		return 0, 0, 0
	end
	local unit = focal / depth
	return 960 + side * unit, 540 - (dy * cosPitch - ahead * sinPitch) * unit, unit
end

local function showFrame(list: { ImageLabel }, data: { number }): ImageLabel
	for index, object in list do
		object.Visible = index == data[2]
	end
	local object = list[data[2]]
	object.ImageRectOffset = Vector2.new(data[3], data[4])
	object.ImageRectSize = Vector2.new(data[5], data[6])
	return object
end

local function frameAt(list: { { number } }, time: number): { number }
	local found = list[1]
	for _, data in list do
		if data[1] > time then
			break
		end
		found = data
	end
	return found
end

local function drawWorld(scene: Legendary, clock: number, wide: number, tall: number)
	local world = scene.World
	aim(clock)
	local left, right = 960 - wide / 2, 960 + wide / 2
	local bottom = 540 + tall / 2
	local _, horizon = project(camera.X, TOP_Y + 1, FAR)
	place(world.Sky, 960, horizon - 900 + 60, wide + 40, 1800)
	for index, cloud in world.Clouds do
		local size = 420 + 260 * rnd(index + 4)
		local x = 960 + (index - 3) * 460 + clock * 14 + sinYaw * 900
		place(cloud, x, horizon - 330 - 300 * rnd(index), size, size * 0.46)
	end
	place(world.Soil, 960, horizon + 1100, wide + 40, 2200)
	for _, haze in world.Haze do
		place(haze, 960, 540, wide + 40, tall + 40)
		haze.BackgroundTransparency = 0.86
	end
	for index, haze in world.Haze do
		haze.Visible = camera.Z - (-34 + (index - 1) * 11) > 12
	end

	for _, prop in world.Props do
		local x, y, unit = project(prop.X, prop.Y, prop.Z)
		local w, h = prop.W * unit, prop.H * unit
		local shown = unit > 0 and x + w / 2 > left and x - w / 2 < right and y - h < bottom
		prop.Object.Visible = shown
		if shown then
			place(prop.Object, x, y, w, h)
		end
	end
	for _, row in world.Rows do
		local x, y, unit = project(row.X, row.Y, row.Z)
		local _, backY, backUnit = project(row.X, row.BackY, row.BackZ)
		local w = row.W * unit
		local shown = unit > 0 and backUnit > 0 and x + w / 2 > left and x - w / 2 < right and backY < bottom
		row.Object.Visible = shown
		if shown then
			-- Arka kenar görünmüyorsa (kamera basamağın altında) sadece ön yüz çizilir.
			local _, edge = project(row.X, row.BackY, row.Z)
			place(row.Object, x, y, w, math.max(y - math.min(backY, edge), 2) / row.Share + 1)
		end
	end

	-- Kapı açılır, içeriden ışık vurur.
	local open = smooth(clock, TOP_AT + 0.35, TOP_AT + 0.95)
	world.Entrance.Visible = world.Entrance.Visible and clock > TOP_AT - 0.6
	world.Doorway.Visible = world.Doorway.Visible and open > 0
	world.Doorway.ImageTransparency = 1 - open
	local doorX, doorY, doorUnit = project(0, TOP_Y + 2.8, TOWER_Z)
	world.DoorGlow.Visible = open > 0
	world.DoorGlow.ImageTransparency = 1 - 0.85 * open
	place(world.DoorGlow, doorX, doorY, (6 + 8 * open) * doorUnit, (6 + 8 * open) * doorUnit)

	for _, lamp in world.Lamps do
		local on = smooth(lamp.Z + 1.6 - camera.FoxZ, 0, 0.9)
		local x, y, unit = project(lamp.X, lamp.Y, lamp.Z)
		lamp.Object.Visible = on > 0 and unit > 0 and clock > RUN_AT
		if lamp.Object.Visible then
			lamp.Object.ImageTransparency = 1 - 0.6 * on
			place(lamp.Object, x, y, lamp.Size * unit, lamp.Size * unit)
		end
	end
	for index, step in world.Steps do
		local data = Data.STEPS[index]
		local age = data[3] - 0.7 - camera.FoxZ
		local x, y, unit = project(data[1], data[2], data[3])
		step.Visible = clock > RUN_AT and age > 0 and unit > 0 and unit < 900
		if step.Visible then
			local grown = math.min(1, age / 1.1)
			local size = 0.5 * unit * (1 + 0.8 * math.sin(grown * math.pi) * (1 - grown))
			step.ImageTransparency = 1 - math.min(1, age * 3) * mix(1, 0.7, smooth(age, 2, 10))
			place(step, x, y, size, size * 0.62)
		end
	end

	-- Tilki ve gölgesi.
	local x, y, unit = project(camera.FoxX, camera.FoxY, camera.FoxZ)
	local data = frameAt(Data.FOX, clock)
	local fox = showFrame(world.Foxes, data)
	fox.ZIndex = layer(camera.FoxZ) + 4
	place(fox, x + data[7] * unit, y + data[8] * unit, data[9] * unit, data[10] * unit)
	local shadowX, shadowY, shadowUnit = project(camera.FoxX, camera.Shadow, camera.FoxZ)
	local lifted = 1 - 0.55 * math.clamp((camera.FoxY - camera.Shadow) / 1.6, 0, 1)
	world.Shadow.ZIndex = layer(camera.FoxZ) + 3
	place(world.Shadow, shadowX, shadowY, 1.7 * shadowUnit * lifted, 0.6 * shadowUnit * lifted)

	for index, ray in world.Rays do
		local at = left - 200 + (index - 1) * (wide + 300) / 6 + math.sin(clock * 0.35 + index) * 50
		place(ray, at + 320, 500, 260 + 160 * rnd(index + 3), 1500, -32 + 3 * math.sin(clock * 0.5 + index))
	end
	for index, leaf in world.Leaves do
		local depth = if index <= 7 then 1.6 + rnd(index) else 0.5 + 0.5 * rnd(index)
		local span = wide + 400
		local size = 34 * depth
		place(
			leaf,
			left - 200 + (rnd(index + 7) * span + clock * 230 * depth) % span,
			(rnd(index + 17) * 1500 + clock * 170 * depth) % 1500 - 200,
			size,
			size * (0.35 + 0.65 * math.abs(math.sin(clock * 2.4 * depth + index))),
			math.deg(clock * 1.6 * depth + index) % 360
		)
	end
end

-- Salon ---------------------------------------------------------------------------------------
-- { salon süresi, yakınlık, bakılan x, bakılan y }
local VIEWS = {
	{ 0, 0.82, 960, 420 },
	{ 1.25, 0.88, 940, 520 },
	{ 1.9, 0.88, 940, 520 },
	{ 2.95, 1.16, 1070, 690 },
	{ 3.3, 1.16, 1070, 690 },
	{ 4.2, 0.9, CHEST_X, 560 },
}
ChestLegendary.View = { Zoom = 1, X = 960, Y = 540 }
local view = ChestLegendary.View

local function hallTime(clock: number): number
	local time = (clock - HALL_AT) * HALL_RATE
	return if time < OPENS then time else OPENS + clock - ChestLegendary.OPEN_AT
end

local function look(time: number, op: number, wide: number, tall: number)
	local from, to = VIEWS[#VIEWS], VIEWS[#VIEWS]
	for index = 2, #VIEWS do
		if time < VIEWS[index][1] then
			from, to = VIEWS[index - 1], VIEWS[index]
			break
		end
	end
	local k = if from == to then 0 else smooth(time, from[1], to[1])
	-- Salon görseli ekranı her zaman kaplar.
	local zoom = math.max(mix(from[2], to[2], k), wide / HALL_W, tall / HALL_H)
	local x, y = mix(from[3], to[3], k), mix(from[4], to[4], k)
	y -= 380 * smooth(op, 0.62, 1.45) -- eşya çıkınca kamera yükselir
	local halfW, halfH = wide / 2 / zoom, tall / 2 / zoom
	view.Zoom = zoom
	view.X = math.clamp(x, HALL_LEFT + halfW, HALL_LEFT + HALL_W - halfW)
	view.Y = math.clamp(y, HALL_TOP + halfH, HALL_TOP + HALL_H - halfH)
end

local function drawHall(scene: Legendary, clock: number, time: number, wide: number, tall: number)
	local hall = scene.Hall
	local s = hallTime(clock)
	local op, landed, touched = s - OPENS, s - LANDS, s - TOUCH
	look(s, op, wide, tall)
	local shakeSize = (if landed > 0 then 16 * math.exp(-7 * landed) else 0)
		+ (if op > 0 then 12 * math.exp(-6 * op) else 0)
	local x = 960 - view.X * view.Zoom + shakeSize * math.sin(s * 91)
	local y = 540 - view.Y * view.Zoom + shakeSize * math.sin(s * 77 + 1)
	for _, group in { hall.Group, hall.Over } do
		group.Position = UDim2.fromOffset(x, y)
	end
	hall.Scale.Scale, hall.OverScale.Scale = view.Zoom, view.Zoom

	-- Önce loş; dokununca ısınır, kapak açılınca parlar.
	local warm = 0.45 * smooth(touched, 0, 0.8) + 0.55 * smooth(op, 0, 0.5)
	local tint = Color3.new(mix(0.62, 1, warm), mix(0.5, 1, warm), mix(0.5, 1, warm))
	for _, wall in hall.Walls do
		wall.ImageColor3 = tint
	end
	for index, light in hall.Lights do
		light.ImageTransparency = 0.62 + 0.05 * math.sin(time * (if index > 4 then 19 else 3) + index)
	end
	hall.Column.ImageTransparency = 1
		- (0.34 * smooth(s, 0.1, 0.9) * (1 - 0.45 * smooth(s, 2, 3)) + 0.16 * smooth(op, 0, 0.4))
	hall.Shine.ImageTransparency = 1 - 0.5 * smooth(op, 0.02, 0.35) * (1 - 0.5 * smooth(op, 0.8, 1.6))
	for index, ray in hall.Rays do
		ray.ImageTransparency = 1
			- 0.3
				* smooth(op, 0.02, 0.35)
				* (1 - 0.6 * smooth(op, 0.9, 1.7))
				* (0.7 + 0.3 * math.sin(time * 3 + index * 2))
	end
	local near = smooth(s, 0.9, LANDS)
	hall.Shadow.ImageTransparency = 1 - 0.7 * near
	place(hall.Shadow, CHEST_X, CHEST_Y - 30, 1050 * (0.4 + 0.6 * near), 260 * (0.4 + 0.6 * near))
	for index, paw in hall.Paws do
		local data = Data.HALL_STEPS[index]
		local age = touched - data[3]
		paw.Visible = age > 0
		if age > 0 then
			local size = data[4] * (if age < 0.28 then 0.3 + 0.7 * easeBack(age / 0.28) else 1)
			paw.ImageTransparency = 1 - math.min(1, age * 8) * (0.8 + 0.2 * math.sin(time * 3.2 + index))
			paw.Size = UDim2.fromOffset(size, size * (if data[5] == 1 then 1.2 else 0.6))
		end
	end

	-- Tilki: son 8 kare (oturmuş, kuyruğu sallanır) döner.
	local list = Data.HALL_FOX
	local loopFrom = list[#list - 7][1]
	local loop = (list[#list][1] - loopFrom) / 7 * 8
	local data = frameAt(list, if s > loopFrom then loopFrom + (s - loopFrom) % loop else s)
	local fox = showFrame(hall.Foxes, data)
	fox.ImageColor3 = Color3.new(mix(0.82, 1, warm), mix(0.74, 1, warm), mix(0.74, 1, warm))
	place(fox, data[7] + FOX_SHIFT, data[8], data[9], data[10])

	-- Pati sandığa değer: altın halkalar yayılır.
	for index, ring in hall.Rings do
		local k = part(touched, (index - 1) * 0.13, (index - 1) * 0.13 + 0.6)
		ring.Visible = k > 0 and k < 1
		if ring.Visible then
			local size = 2 * (30 + 760 * easeOut(k))
			ring.ImageTransparency = 0.1 + 0.9 * k
			place(ring, TOUCH_X, TOUCH_Y, size, size)
		end
	end
	hall.Touch.Visible = touched > 0 and touched < 1.6
	if hall.Touch.Visible then
		hall.Touch.ImageTransparency = 1 - math.exp(-2.2 * touched)
		place(hall.Touch, TOUCH_X, TOUCH_Y, 920, 920)
	end
	hall.Paw.Visible = touched > 0 and touched < 0.55
	if hall.Paw.Visible then
		local size = 2.6 * (30 + 110 * easeBack(part(touched, 0, 0.22)))
		hall.Paw.ImageTransparency = smooth(touched, 0.25, 0.55)
		place(hall.Paw, TOUCH_X, TOUCH_Y, size, size * 1.3, 11)
	end

	-- Yapraklar: sandık inerken girdap, kapak açılınca saçılma, arada yavaş düşüş.
	for index, leaf in hall.Leaves do
		local spinX = 0.3 + 0.7 * math.abs(math.sin(time * 5 + index))
		local turn = math.deg(time * 3 * (rnd(index) - 0.3) + index) % 360
		local size = 30 + 26 * rnd(index + 8)
		if index <= 14 then
			leaf.Visible = true
			leaf.ImageTransparency = 0.1
			local fallX = rnd(index + 7) * 2400 + time * 60 + math.sin(time * 1.3 + index) * 40
			local fallY = (rnd(index + 17) * 1700 + time * (90 + 60 * rnd(index))) % 1700 - 460
			place(leaf, fallX % 2400 - 240, fallY, size, size * spinX, turn)
		elseif op > 0 then
			leaf.Visible = op < 2.6
			if leaf.Visible then
				local angle = -math.pi * (0.1 + 0.8 * rnd(index + 300))
				local speed = 1200 * (0.35 + 0.85 * rnd(index + 350))
				local way = 1 - math.exp(-2.2 * op)
				leaf.ImageTransparency = 1 - math.clamp((2.6 - op) * 1.4, 0, 1)
				place(
					leaf,
					CHEST_X + math.cos(angle) * speed * way * 1.2,
					580 + math.sin(angle) * speed * way * 0.85 + 230 * op * op,
					size,
					size * spinX,
					turn
				)
			end
		else
			local grown = part(s, 0.15 + rnd(index + 3) * 0.45, 1 + rnd(index + 3) * 0.45)
			leaf.Visible = grown > 0 and s < 2.4
			if leaf.Visible then
				local burst = if landed > 0 then landed * 900 * math.exp(-0.7 * landed) else 0
				local radius = mix(1100, 190 + 220 * rnd(index + 8), easeOut(grown)) + burst
				local angle = rnd(index) * math.pi * 2 + s * (3.5 + 2.4 * grown)
				leaf.ImageTransparency = smooth(s, 1.9, 2.4)
				place(
					leaf,
					CHEST_X + math.cos(angle) * radius,
					mix(900 - 400 * rnd(index + 5), 820 - 860 * rnd(index + 15), grown)
						+ math.sin(angle) * radius * 0.16,
					size,
					size * spinX,
					turn
				)
			end
		end
	end
end

-- Sandığın salondaki duruşu; ChestScene bunu Pose'a çevirir.
export type HallPose = {
	Shown: boolean,
	Op: number,
	X: number,
	Ground: number,
	Scale: number,
	Lift: number, -- yerden yükseklik, ekran pikseli
	Squash: number,
	Tilt: number,
	Shake: number,
	Tint: Color3,
}
local pose: HallPose = {
	Shown = false,
	Op = 0,
	X = 960,
	Ground = 0,
	Scale = 1,
	Lift = 0,
	Squash = 1,
	Tilt = 0,
	Shake = 0,
	Tint = WHITE,
}

local function hallPose(clock: number): HallPose
	local s = hallTime(clock)
	local op, landed, touched = s - OPENS, s - LANDS, s - TOUCH
	local strain = part(s, 3.55, ROPE)
	strain = if strain > 0 and strain < 1 then strain ^ 0.8 else 0
	pose.Shown = clock >= HALL_AT and s > 1.22
	pose.Op = op
	pose.X = 960 + (CHEST_X - view.X) * view.Zoom
	pose.Ground = 540 + (CHEST_Y - view.Y) * view.Zoom
	pose.Scale = CHEST_SCALE * view.Zoom
	pose.Lift = (1 - part(s, 1.22, LANDS) ^ 2) * 1300
	pose.Squash = if landed > 0 then 1 - 0.16 * math.exp(-8 * landed) * math.cos(landed * 20) else 1.07
	if op > 0 then
		pose.Squash *= 1 + 0.13 * math.exp(-7 * op) * math.sin(op * 22 + 0.6)
	end
	local nudge = if touched > 0 then math.exp(-6 * touched) * math.sin(touched * 30) else 0
	pose.Tilt = math.deg(math.sin(s * 46) * 0.02 * strain + 0.012 * nudge)
	local warm = math.max(smooth(touched, 0, 0.8) * 0.6, smooth(op, 0, 0.4))
	pose.Tint = Color3.new(mix(0.84, 1, warm), mix(0.76, 1, warm), mix(0.76, 1, warm))
	pose.Shake = math.sin(s * 57) * 6 * strain + 5 * nudge
	return pose
end

function ChestLegendary.draw(scene: Legendary, clock: number, time: number, wide: number, tall: number): HallPose
	local covered = clock >= ChestLegendary.COVERED
	local inHall = clock >= HALL_AT
	if not covered then
		ChestLegendary.idle(scene, time)
	else
		scene.Idle.Group.Visible = false
	end
	scene.World.Group.Visible = covered and not inHall
	scene.Hall.Group.Visible, scene.Hall.Over.Visible = inHall, inHall
	if inHall then
		drawHall(scene, clock, time, wide, tall)
	elseif covered then
		drawWorld(scene, clock, wide, tall)
	end

	-- Yaprak perdesi soldan sağa geçer.
	for index, leaf in scene.Curtain do
		local k = (clock + 0.05 - rnd(index + 11) * 0.2) / 0.62
		leaf.Visible = k > 0 and k < 1
		if leaf.Visible then
			local size = 2 * (170 + 180 * rnd(index + 4))
			local x = 960 - wide / 2 - 460 + k * (wide + 900) + (rnd(index) - 0.5) * 820
			local row = (index % 9) / 8 * (tall + 160) - (tall - 1080) / 2 - 80
			place(
				leaf,
				x,
				row + math.sin(k * 5 + index) * 90,
				size,
				size,
				math.deg(index * 1.7 + k * 5 * (rnd(index + 2) - 0.3))
			)
		end
	end
	local flash = if inHall then 1 - smooth(clock, HALL_AT, HALL_AT + 0.36) else smooth(clock, HALL_AT - 0.38, HALL_AT)
	local op = clock - ChestLegendary.OPEN_AT
	if op > 0 then
		flash = 0.75 * (1 - part(op, 0, 0.16))
	end
	scene.Flash.Visible = flash > 0
	scene.Flash.BackgroundTransparency = 1 - flash
	place(scene.Flash, 960, 540, wide + 40, tall + 40)
	-- İnce sinema şeritleri kapak açılana kadar.
	local bar = 62 * smooth(clock, 0.4, 0.8) * (1 - smooth(op, -0.2, 0.3))
	for index, strip in scene.Bars do
		strip.Visible = bar > 0
		local edge = (tall / 2 - bar / 2) * (if index == 1 then -1 else 1)
		place(strip, 960, 540 + edge, wide + 40, bar)
	end

	-- Eşyanın arkası: alttan kararma, dönen güneş arması.
	scene.Shade.Visible = op > 0.8
	scene.Shade.BackgroundTransparency = 1 - smooth(op, 0.8, 1.4)
	place(scene.Shade, 960, 780 + (tall - 1080) / 4, wide + 40, 600 + (tall - 1080) / 2)
	local grown = part(op, 0.45, 1)
	scene.Halo.Visible, scene.HaloGlow.Visible = grown > 0, grown > 0
	if grown > 0 then
		local size = 512 * 0.968 * math.max(0.02, easeBack(grown))
		scene.HaloGlow.ImageTransparency = 1 - 0.5 * grown
		place(scene.HaloGlow, 960, 352, 1040, 1040)
		place(scene.Halo, 960, 352, size, size, math.deg(time * 0.16 - (1 - grown) * 1.6) % 360)
	end
	return hallPose(clock)
end

-- Açılışın görselleri: her sayfadan bir ImageLabel.
function ChestLegendary.preload(scene: Legendary): { Instance }
	local list: { Instance }, seen: { [string]: boolean } = {}, {}
	for _, root in { scene.World.Group, scene.Hall.Group, scene.Hall.Over, scene.Halo.Parent :: Instance } do
		for _, object in root:GetDescendants() do
			if object:IsA("ImageLabel") and object.Image ~= "" and not seen[object.Image] then
				seen[object.Image] = true
				table.insert(list, object)
			end
		end
	end
	return list
end

return ChestLegendary
