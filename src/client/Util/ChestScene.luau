--!strict
-- Sıradan, Nadir, Destansı ve Efsanevi sandığın arka planı ve açılış sahnesi (Mitik ChestController'daki ortak
-- açılışı kullanır). Her karenin görünüşü sadece geçen süreden hesaplanır, bu yüzden açılış istenen yere atlayabilir.
--   Sıradan   yuvarlak kâğıt pencere ve ışık; mühür yırtılır, kapak açılır
--   Nadir     dolunay ve katana; katana kınından çekilir, kapaktaki hilal yükselip eşyanın arkasında kalır
--   Destansı  büyük yelpaze ekranı kapatıp açar, sakura bahçesi gelir, sandık düşer; eşyanın arkasında yelpaze açılır
--   Efsanevi  güneş ve turnalar; tilki kuleye koşar, salonda sandığa dokunur (Util/ChestLegendary)
-- Bütün parçalar bir kez kurulur (oyun sırasında Instance yaratılmaz). Koordinatlar 1920x1080 tasarım pikselidir.
local ChestArt = require(script.Parent.ChestArt)
local ChestLegendary = require(script.Parent.ChestLegendary)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make, frame = UiBuild.make, DesignKit.frame
local WHITE = Color3.new(1, 1, 1)
local hex = Color3.fromHex

local ChestScene = {}

-- Kapak kaç sn'de açılmaya başlar (düğmeye basıldıktan sonra).
local OPEN_AT: { [string]: number } = {
	Common = 1.44,
	Rare = 2.14,
	Epic = 3.02,
	Legendary = ChestLegendary.OPEN_AT,
}
local LID = 1.9 -- sandığın kendi süresinde kapağın açıldığı an
local SEAL = 1.78 -- mührün yırtıldığı an
local LANDING = 0.6 -- Destansı sandığın yere değdiği an
local COVERED = 0.76 -- büyük yelpaze ekranı kapladı, arkada sahne değişir
local STAGE = 0.92 -- açılışta sandığın çizim ölçeği (0.78 x 1.18)
local OPEN_Y, GARDEN_Y, OPEN_SCALE = 770, 856, 1.18

ChestScene.RESULT_TIME = 1.7 -- kapak açıldıktan sonra düğmeler gelene kadar
ChestScene.PETALS_BACK, ChestScene.PETALS_FRONT = 20, 32
local DUST, SCRAPS, LINES, BLAST = 20, 14, 9, 32
local FAN_BLADES, SMALL_BLADES = 15, 13

type Cell = { X: number, Y: number, W: number, H: number }
local function cell(x: number, y: number, w: number, h: number): Cell
	return { X = x, Y = y, W = w, H = h }
end
-- ui_chest_fx sayfası
local GLOW, BEAM, STAR = cell(0, 0, 256, 256), cell(256, 0, 128, 512), cell(384, 0, 256, 256)
local PETAL, SCRAP, TAG = cell(640, 0, 128, 128), cell(768, 0, 128, 128), cell(912, 0, 96, 128)
local SEAL_PIECE, CRESCENT, FLOWER = cell(680, 140, 160, 250), cell(0, 512, 512, 512), cell(512, 512, 512, 512)
local PETAL_COLORS = { hex("ff9fd0"), hex("ffd3ea"), hex("fff0f8") }
local DUST_WARM = hex("ffeccb")
local DUST_COLD = hex("d6eeff")
local ICE = hex("a8d8ff")
local ICE_FLASH = hex("9fd4ff")
local MOONLIGHT = hex("58b4ff")
local LOCK_GOLD = hex("ffd45a")
local LOCK_LINES = hex("ffeca0")
local CRESCENT_WHITE = hex("ecf6ff")
local CRESCENT_BLUE = hex("8cccff")

-- Hesaplar ------------------------------------------------------------------------------------
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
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
local function peak(time: number, at: number, width: number): number
	return math.exp(-(((time - at) / width) ^ 2))
end
-- Parça numarasından sabit rastgele değer (0..1): her karede aynı.
local function rnd(index: number): number
	local value = math.sin(index * 127.1 + 311.7) * 43758.5453
	return value - math.floor(value)
end

-- Kurma ---------------------------------------------------------------------------------------
local function sprite(parent: Instance, key: string, piece: Cell?, color: Color3?): ImageLabel
	local object = DesignKit.image(parent, key, 0, 0, 10)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundTransparency = 1
	object.ImageColor3 = color or WHITE
	if piece then
		object.ImageRectOffset = Vector2.new(piece.X, piece.Y)
		object.ImageRectSize = Vector2.new(piece.W, piece.H)
	end
	return object
end

local function fx(parent: Instance, piece: Cell, color: Color3?): ImageLabel
	return sprite(parent, "ui_chest_fx", piece, color)
end

local function block(parent: Instance, name: string, color: Color3, radius: UDim?): Frame
	local object = frame(parent, name, 0, 0, 10, 10)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundColor3 = color
	object.BackgroundTransparency = 0
	object.BorderSizePixel = 0
	if radius then
		make("UICorner", { CornerRadius = radius }, object)
	end
	return object
end

local function place(object: GuiObject, x: number, y: number, w: number, h: number, rotation: number?)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
	object.Rotation = rotation or 0
end

-- (x0, y0)'dan (x1, y1)'e inen ışık hüzmesi; width: alttaki genişlik.
local function beam(parent: Instance, x0: number, y0: number, x1: number, y1: number, width: number, color: Color3)
	local object = fx(parent, BEAM, color)
	local dx, dy = x1 - x0, y1 - y0
	place(object, (x0 + x1) / 2, (y0 + y1) / 2, width, math.sqrt(dx * dx + dy * dy), -math.deg(math.atan2(dx, dy)))
	return object
end

local function sequence(points: { { any } }): ColorSequence
	local list = {}
	for index, point in points do
		list[index] = ColorSequenceKeypoint.new(point[1], hex(point[2]))
	end
	return ColorSequence.new(list)
end

local function pool(count: number, create: (number) -> any): { any }
	local list = table.create(count)
	for index = 1, count do
		list[index] = create(index)
	end
	return list
end

local function buildCommon(parent: Instance)
	local group = frame(parent, "CommonFrame", 0, 0, 1920, 1080)
	local glow = fx(group, GLOW, hex("ffe9c4"))
	glow.ImageTransparency = 0.66
	place(glow, 960, 372, 1800, 1800)
	place(sprite(group, "ui_chest_common_window"), 960, 372, 680, 680)
	local warm = fx(group, GLOW, hex("fff0c4"))
	place(warm, 960, 372, 780, 780)
	local beams = {}
	for index, from in { -1.6, -0.55, 0.5, 1.5 } do
		beams[index] = beam(group, 960 + from * 118, 432, 1050 + from * 250, 900, 205, hex("ffdfae"))
	end
	return { Group = group, Warm = warm, Beams = beams }
end

local CLOUDS = {
	{ 250, 430, 34, 9, 0.3, 960 },
	{ 455, 560, 38, -7, 0.34, 1560 },
	{ 500, 480, 34, 8, 0.3, 640 },
	{ 170, 300, 26, -6, 0.2, 2050 },
}
local function buildRare(parent: Instance)
	local group = frame(parent, "RareFrame", 0, 0, 1920, 1080)
	local glow = fx(group, GLOW, hex("4aa6ff"))
	glow.ImageTransparency = 0.5
	place(glow, 960, 330, 2000, 2000)
	local moon = sprite(group, "ui_chest_rare_katana", cell(0, 624, 400, 400))
	place(moon, 960, 330, 532, 532)
	local rings = {}
	for index, size in { 1.2, 1.42 } do
		local ring = frame(group, `Ring_{index}`, 0, 0, 10, 10)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		place(ring, 960, 330, 524 * size, 524 * size)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
		make("UIStroke", { Color = hex("aad7ff"), Thickness = 2, Transparency = 0.78 }, ring)
		rings[index] = ring
	end
	local beams = {}
	for index = 1, 7 do
		local q = index - 4
		beams[index] = beam(group, 960 + q * 70, 390, 960 + q * 205, 960, 90 + 90 * rnd(index + 3), hex("7cc4ff"))
	end
	local katana = sprite(group, "ui_chest_rare_katana", cell(0, 0, 1024, 571))
	local clouds = {}
	for index, data in CLOUDS do
		local cloud = frame(group, `Cloud_{index}`, 0, 0, 10, 10)
		for line, shape in { { 0, 0, 1 }, { 0.2, -0.95, 0.6 }, { -0.18, 0.95, 0.55 } } do
			local strip = block(cloud, `Strip_{line}`, hex("96bef5"), UDim.new(0.5, 0))
			strip.BackgroundTransparency = 1 - data[5]
			place(strip, data[2] * shape[1], data[3] * shape[2], data[2] * shape[3], data[3])
		end
		clouds[index] = cloud
	end
	return { Group = group, Moon = moon, Rings = rings, Beams = beams, Katana = katana, Clouds = clouds }
end

local function buildEpic(parent: Instance)
	local group = frame(parent, "EpicFrame", 0, 0, 1920, 1080)
	local glow = fx(group, GLOW, hex("c45aff"))
	glow.ImageTransparency = 0.5
	place(glow, 960, 430, 2000, 2000)
	local fan = sprite(group, "ui_chest_epic_fan", cell(0, 0, 1024, 537))
	place(fan, 960, 355, 1240, 650)
	return { Group = group, Fan = fan }
end

-- Sakura bahçesi: gökyüzü, uzak ağaçlar, zemin, fenerler ve iki yanda büyük ağaç.
local function buildGarden(parent: Instance)
	local group = frame(parent, "GardenFrame", 960, 620, 1920, 1080)
	group.AnchorPoint = Vector2.new(0.5, 620 / 1080)
	group.Visible = false
	local scale = make("UIScale", {}, group) :: UIScale
	local above = block(group, "SkyTopFrame", hex("2a1168"))
	local sky = block(group, "SkyFrame", WHITE)
	make("UIGradient", {
		Rotation = 90,
		Color = sequence({
			{ 0, "2a1168" },
			{ 0.35, "6a2fc4" },
			{ 0.62, "c264e0" },
			{ 0.85, "ffa6d6" },
			{ 1, "ffa6d6" },
		}),
	}, sky)
	local moon = sprite(group, "ui_chest_epic_back", cell(0, 0, 1024, 512))
	local far = sprite(group, "ui_chest_epic_back", cell(0, 512, 1024, 512))
	local soil = block(group, "GroundFrame", WHITE)
	make("UIGradient", {
		Rotation = 90,
		Color = sequence({ { 0, "874ac9" }, { 0.234, "4a1f96" }, { 1, "4a1f96" } }),
	}, soil)
	local grounds, lanterns, lights, trees = {}, {}, {}, {}
	for index = 1, 2 do
		-- İkinci yarı aynanın görüntüsü: negatif ImageRectSize resmi çevirir.
		local mirror = index == 2
		local ground = sprite(group, "ui_chest_epic_ground")
		ground.ImageRectOffset = Vector2.new(if mirror then 1024 else 0, 0)
		ground.ImageRectSize = Vector2.new(if mirror then -1024 else 1024, 449)
		grounds[index] = ground
	end
	for index = 1, 2 do
		lanterns[index] = sprite(group, "ui_chest_epic_ground", cell(0, 460, 260, 420))
		lights[index] = fx(group, GLOW, hex("ffcd6e"))
	end
	for index = 1, 2 do
		local mirror = index == 2
		local tree = frame(group, `Tree_{index}`, 0, 0, 1024, 1550)
		tree.AnchorPoint = Vector2.new(0.5, 0.5)
		local trunk = sprite(tree, "ui_chest_epic_ground")
		trunk.ImageRectOffset = Vector2.new(if mirror then 1000 else 300, 460)
		trunk.ImageRectSize = Vector2.new(if mirror then -700 else 700, 526)
		place(trunk, if mirror then 1024 - 350 else 350, 1024 + 263, 700, 526)
		local crown = sprite(tree, "ui_chest_epic_tree")
		if mirror then
			crown.ImageRectOffset = Vector2.new(1024, 0)
			crown.ImageRectSize = Vector2.new(-1024, 1024)
		end
		place(crown, 512, 512, 1024, 1024)
		trees[index] = tree
	end
	return {
		Group = group,
		Scale = scale,
		Above = above,
		Sky = sky,
		Moon = moon,
		Far = far,
		Soil = soil,
		Grounds = grounds,
		Lanterns = lanterns,
		Lights = lights,
		Trees = trees,
	}
end

-- Büyük yelpaze: ekranı kapatıp açar.
local FAN_RADIUS = 930 -- yaprak görselinin ortası pivottan bu kadar uzakta
local function buildFan(parent: Instance)
	local group = frame(parent, "FanFrame", 0, 0, 1920, 1080)
	group.ZIndex = 9
	group.Visible = false
	local blades = pool(FAN_BLADES, function(index)
		local page, column = (index - 1) // 5 + 1, (index - 1) % 5
		return sprite(group, `ui_chest_epic_blades_{page}`, cell(column * 204.8, 0, 204.8, 1024))
	end)
	local hub = block(group, "HubFrame", hex("24123f"), UDim.new(0.5, 0))
	return { Group = group, Blades = blades, Hub = hub }
end

-- Eşyanın arkasındaki küçük yelpaze.
local function buildSmallFan(parent: Instance)
	local group = frame(parent, "ItemFanFrame", 960, 440, 0, 0)
	group.Visible = false
	local blades = pool(SMALL_BLADES, function(index)
		return sprite(group, "ui_chest_epic_fan", cell((index - 1) * 78.77, 538, 78.77, 294.7))
	end)
	local hubs = {}
	for index, color in { "1c0b36", "f0b93a", "fff2c0" } do
		hubs[index] = block(group, `Hub_{index}`, hex(color), UDim.new(0.5, 0))
	end
	return { Group = group, Blades = blades, Hubs = hubs }
end

function ChestScene.build(panel: Instance)
	local back = frame(panel, "SceneFrame", 0, 0, 1920, 1080)
	local front = frame(panel, "SceneFrontFrame", 0, 0, 1920, 1080)
	front.ZIndex = 4
	local mid = frame(panel, "SceneItemFrame", 0, 0, 1920, 1080)
	mid.ZIndex = 5

	local common, rare, epic, garden = buildCommon(back), buildRare(back), buildEpic(back), buildGarden(back)
	local dust = pool(DUST, function()
		return block(back, "DustFrame", WHITE, UDim.new(0.5, 0))
	end)
	local function petal(parent: Instance): (number) -> ImageLabel
		return function(index)
			return fx(parent, PETAL, PETAL_COLORS[index % 3 + 1])
		end
	end
	local backPetals = pool(ChestScene.PETALS_BACK, petal(back))
	local shadow = fx(back, GLOW, hex("28104f"))

	local cone = fx(front, BEAM, hex("ffe28c"))
	local glow = fx(front, GLOW)
	local star = fx(front, STAR)
	local seal = fx(front, SEAL_PIECE)
	local tags = pool(2, function()
		return fx(front, TAG)
	end)
	local scraps = pool(SCRAPS, function(index)
		return fx(front, SCRAP, if index % 5 == 0 then hex("d3262e") else WHITE)
	end)
	local lines = pool(LINES, function()
		return block(front, "LineFrame", WHITE, UDim.new(0.5, 0))
	end)
	local cut = block(front, "CutFrame", WHITE, UDim.new(0.5, 0))
	local blast = pool(BLAST, petal(front))
	local frontPetals = pool(ChestScene.PETALS_FRONT, petal(front))

	local shade = block(mid, "ShadeFrame", hex("1e0a46"))
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.5),
			NumberSequenceKeypoint.new(1, 0.22),
		}),
	}, shade)
	local flower = fx(mid, FLOWER, hex("ff9fd8"))
	local moonGlow = fx(mid, GLOW, hex("58b4ff"))
	local crescents = pool(5, function(index)
		return fx(mid, CRESCENT, if index == 5 then hex("ecf6ff") else hex("7cc0ff"))
	end)
	local scene = {
		Back = back,
		Front = front,
		Mid = mid,
		Common = common,
		Rare = rare,
		Epic = epic,
		Garden = garden,
		Dust = dust,
		BackPetals = backPetals,
		FrontPetals = frontPetals,
		Shadow = shadow,
		Cone = cone,
		Glow = glow,
		Star = star,
		Seal = seal,
		Tags = tags,
		Scraps = scraps,
		Lines = lines,
		Cut = cut,
		Blast = blast,
		Shade = shade,
		Flower = flower,
		MoonGlow = moonGlow,
		Crescents = crescents,
		SmallFan = buildSmallFan(mid),
		Fan = buildFan(panel),
		Legendary = ChestLegendary.build(panel, back, front, mid),
		-- Katananın parçaları seçili sandığın üstünde durur (ChestScene.attach).
		Blade = sprite(front, "ui_chest_rare_katana", cell(440, 630, 542, 131)),
		Sheath = sprite(front, "ui_chest_rare_katana", cell(440, 790, 397, 183)),
		-- Açık kareler (ikinci sayfalar) açılıştan önce hiç çizilmez; sadece önceden indirmek için.
		OpenFrames = pool(4, function(index)
			local object = sprite(back, `ui_chest_{ChestArt.PAGES[index]}_b`)
			object.Visible = false
			return object
		end),
		Wide = 1920, -- ekranın tasarım pikseliyle genişliği (telefonda 1920'den geniş)
		Tall = 1080,
	}
	scene.Blade.AnchorPoint = Vector2.zero
	scene.Sheath.AnchorPoint = Vector2.zero
	return scene
end
export type Scene = typeof(ChestScene.build(nil :: any))

function ChestScene.has(rarity: string): boolean
	return OPEN_AT[rarity] ~= nil
end

function ChestScene.openAt(rarity: string): number
	return OPEN_AT[rarity]
end

-- Nadir sandığın katanası sandıkla birlikte sallansın diye onun çocuğu olur.
function ChestScene.attach(scene: Scene, chest: ImageLabel)
	scene.Blade.Parent, scene.Sheath.Parent = chest, chest
	scene.Blade.Visible, scene.Sheath.Visible = false, false
end

function ChestScene.resize(scene: Scene, wide: number, tall: number)
	scene.Wide, scene.Tall = math.max(wide, 1920), math.max(tall, 1080)
end

-- Ekranı kaplayan açılış: başlık, para ve yandaki sandıklar gizlenir.
function ChestScene.fullScreen(rarity: string): boolean
	return rarity == "Epic" or rarity == "Legendary"
end

-- Ekranı kaplayan açılışta seçme ekranı yelpaze ya da yapraklar onu kapatana kadar yerinde kalır.
function ChestScene.covered(rarity: string, clock: number): boolean
	if rarity == "Legendary" then
		return clock >= ChestLegendary.COVERED
	end
	return rarity ~= "Epic" or clock >= COVERED
end

-- Duran arka plan -----------------------------------------------------------------------------
local function drawRain(list: { ImageLabel }, time: number, seed: number)
	for index, petal in list do
		local i = index + seed
		local depth = 0.5 + 0.8 * rnd(i + 20)
		local x = (rnd(i) * 2500 - time * 150 * depth + math.sin(time * 1.6 + i) * 50) % 2500 - 290
		local y = (rnd(i + 9) * 1250 + time * 170 * depth) % 1250 - 80
		local size = 2 * (6 + 11 * depth * depth)
		local turn = math.deg(time * 6 * (rnd(i) - 0.5) + i) % 360
		place(petal, x, y, size, size * (0.3 + 0.7 * math.abs(math.sin(time * 3 + i))), turn)
	end
end

local function drawDust(scene: Scene, time: number, color: Color3, center: number, w: number, h: number)
	for index, speck in scene.Dust do
		local x = center + (rnd(index + 5) - 0.5) * w + math.sin(time * 0.7 + index) * 22
		local y = 120 + (rnd(index + 45) * h - time * (8 + 16 * rnd(index))) % h
		local size = 3.2 + 6 * rnd(index + 8)
		speck.BackgroundColor3 = color
		speck.BackgroundTransparency = 0.7 - 0.5 * math.abs(math.sin(time * 1.1 + index * 2))
		place(speck, x, y, size, size)
	end
end

-- left: açılışta ay ve katana söner (1 -> 0); lift: kapaktan çıkan ışık pencereye vurur (0 -> 1).
local function drawBackground(scene: Scene, rarity: string, time: number, left: number, lift: number, garden: boolean)
	local isCommon, isRare, isEpic = rarity == "Common", rarity == "Rare", rarity == "Epic"
	scene.Common.Group.Visible = isCommon
	scene.Rare.Group.Visible = isRare
	scene.Epic.Group.Visible = isEpic and not garden
	for _, speck in scene.Dust do
		speck.Visible = isCommon or isRare
	end
	for _, petal in scene.BackPetals do
		petal.Visible = isEpic
	end
	if isCommon then
		scene.Common.Warm.ImageTransparency = 1 - 0.95 * lift
		for index, light in scene.Common.Beams do
			light.ImageTransparency = 1
				- (if index == 2 or index == 3 then 0.34 else 0.26)
					* (0.85 + 0.15 * math.sin(time * 0.9 + index * 3))
		end
		drawDust(scene, time, DUST_WARM, 980, 1000, 700)
	elseif isRare then
		local rare = scene.Rare
		rare.Moon.ImageTransparency = 1 - 0.88 * left
		for index, ring in rare.Rings do
			local size = 524 * (if index == 1 then 1.2 else 1.42) + 8 * math.sin(time + index)
			ring.Size = UDim2.fromOffset(size, size)
		end
		for index, light in rare.Beams do
			light.ImageTransparency = 1 - (0.16 + 0.12 * (0.5 + 0.5 * math.sin(time * 0.8 + index * 1.7)))
		end
		rare.Katana.ImageTransparency = 1 - math.max(0, 1 - (1 - left) * 9)
		place(rare.Katana, 893.5, 304.5 + 5 * math.sin(time * 1.1), 931, 519)
		for index, cloud in rare.Clouds do
			local data = CLOUDS[index]
			cloud.Position = UDim2.fromOffset((data[6] + time * data[4]) % 2800 - 440, data[1])
		end
		drawDust(scene, time, DUST_COLD, 960, 1500, 760)
	elseif isEpic then
		scene.Epic.Fan.Rotation = 0.7 * math.sin(time * 0.9)
		drawRain(scene.BackPetals, time, 0)
	end
end

-- Destansı ------------------------------------------------------------------------------------
local function drawGarden(scene: Scene, time: number, clock: number, down: number)
	local garden = scene.Garden
	local wide, extra = scene.Wide * 1.1, (scene.Wide - 1920) / 2
	local sway = math.sin(time * 1.3)
	garden.Scale.Scale = 1.07 - 0.07 * easeOut(part(clock, 0.98, 2.1))
	place(garden.Above, 960, -350 + down * 0.05, wide, 600)
	place(garden.Sky, 960, 440 + down * 0.05, wide, 1000)
	place(garden.Moon, 960, 440 + down * 0.05, 2000, 1000)
	place(garden.Far, 960 + sway * 2, 730 + down * 0.13, 2000 * math.max(1, wide / 2000), 1000)
	place(garden.Soil, 960, 758 + 800 + down, wide, 1600)
	for index = 1, 2 do
		local side = if index == 1 then -1 else 1
		place(garden.Grounds[index], 960 + side * 499, 932 + down, 1000, 440)
		place(garden.Lanterns[index], 960 + side * 560, 684 + down, 208, 336)
		garden.Lights[index].ImageTransparency = 0.45 - 0.06 * math.sin(time * 9 + side)
		place(garden.Lights[index], 960 + side * 560, 668 + down, 380, 380)
		local tree = garden.Trees[index]
		tree.Position = UDim2.fromOffset(960 + side * (518 + extra * 0.7), 325 + down * 0.42)
		tree.Rotation = 0.35 * math.sin(time * 1.5 + side)
	end
end

local FAN_FROM, FAN_TO = 0.03 * math.pi, 0.97 * math.pi
local function drawFan(scene: Scene, clock: number)
	local fan = scene.Fan
	fan.Group.Visible = clock > 0 and clock < 1.5
	if not fan.Group.Visible then
		return
	end
	local open, fold = easeOut(part(clock, 0, 0.55)), smooth(clock, 0.98, 1.5)
	local after = clock - 0.55
	local shake = if after > 0 and after < 0.3 then math.exp(-14 * after) * math.sin(after * 60) * 16 else 0
	local x = 960 - 500 * fold ^ 3
	local y = 1262 + (1 - easeOut(part(clock, 0, 0.22))) * 1500 + fold ^ 3 * 900 + shake
	for index, blade in fan.Blades do
		local final = math.pi * 0.025 + (index - 0.5) * math.pi * 0.95 / FAN_BLADES
		local angle = FAN_FROM + (final - FAN_FROM) * open
		angle += (FAN_TO - angle) * fold
		local turn = math.pi / 2 - angle
		place(blade, x + math.sin(turn) * FAN_RADIUS, y - math.cos(turn) * FAN_RADIUS, 356, 1520, math.deg(turn))
	end
	place(fan.Hub, x, y, 380, 380)
end

local function drawSmallFan(scene: Scene, op: number)
	local fan = scene.SmallFan
	local open = part(op, 0.5, 1.1)
	fan.Group.Visible = open > 0
	if open <= 0 then
		return
	end
	local spread = math.clamp(easeBack(open), 0.02, 1)
	local size = 0.365 * (0.5 + 0.5 * easeOut(part(op, 0.5, 0.75)))
	for index, blade in fan.Blades do
		local turn = ((index - 0.5) / SMALL_BLADES - 0.5) * 0.86 * math.pi * spread
		local radius = 506 * size
		place(blade, math.sin(turn) * radius, -math.cos(turn) * radius, 278 * size, 1040 * size, math.deg(turn))
	end
	for index, hub in fan.Hubs do
		local diameter = (if index == 1 then 88 elseif index == 2 then 64 else 30) * size
		place(hub, 0, 0, diameter, diameter)
	end
end

local function drawBlast(scene: Scene, x: number, y: number, since: number, power: number, seed: number, life: number)
	local on = since > 0 and since < life
	for index, petal in scene.Blast do
		petal.Visible = on
		if on then
			local angle = -math.pi * rnd(index + seed) * 1.3 + 0.5
			local speed = power * (0.35 + 0.9 * rnd(index + seed + 50))
			local way = 1 - math.exp(-2.8 * since)
			local size = 2 * (10 + 13 * rnd(index + seed + 8))
			petal.ImageTransparency = 1 - math.clamp((life - since) * 1.8, 0, 1)
			place(
				petal,
				x + math.cos(angle) * speed * way * 1.25 + math.sin(since * 4 + index) * 34 * since,
				y + math.sin(angle) * speed * way + 170 * since * since,
				size,
				size * (0.3 + 0.7 * math.abs(math.sin(since * 7 + index))),
				math.deg(since * 12 * (rnd(index) - 0.5) + index) % 360
			)
		end
	end
end

-- Ortak efektler ------------------------------------------------------------------------------
-- Bir noktadan çevreye çıkan kısa çizgiler (since: 0..time).
local function drawLines(
	scene: Scene,
	x: number,
	y: number,
	since: number,
	time: number,
	from: number,
	reach: number,
	arc: boolean,
	color: Color3
)
	local k = since / time
	local on = k > 0 and k < 1
	for index, line in scene.Lines do
		line.Visible = on and not (arc and index > 8)
		if line.Visible then
			local angle = if arc then -math.pi * (0.08 + 0.84 * (index - 1) / 7) else index / LINES * math.pi * 2
			local length = 70 * (1 - k)
			local radius = (from + reach * k + length / 2) * STAGE
			line.BackgroundColor3 = color
			line.BackgroundTransparency = k
			place(
				line,
				x + math.cos(angle) * radius,
				y + math.sin(angle) * radius * (if arc then 0.8 else 1),
				math.max(length * STAGE, 1),
				math.max(10 * (1 - k), 1),
				math.deg(angle)
			)
		end
	end
end

local function setGlow(scene: Scene, x: number, y: number, radius: number, alpha: number, color: Color3)
	scene.Glow.Visible = alpha > 0.02
	scene.Glow.ImageColor3 = color
	scene.Glow.ImageTransparency = 1 - math.min(alpha, 1)
	place(scene.Glow, x, y, radius * 2, radius * 2)
end

local function setStar(scene: Scene, x: number, y: number, radius: number, alpha: number, rotation: number)
	scene.Star.Visible = alpha > 0.03
	scene.Star.ImageTransparency = 1 - math.min(alpha, 1)
	place(scene.Star, x, y, radius * 2 * STAGE, radius * 2 * STAGE, rotation)
end

-- Sıradan: mühür zorlanır, yırtılır, parçaları uçar.
local SEAL_X, SEAL_Y = -65, -140 -- mührün ortası, sandığın yere değdiği noktadan (sandık birimi)
local RED = hex("ff3a40")
local function drawSeal(scene: Scene, t: number, ground: number)
	local rip = t - SEAL
	local x, y = 960 + SEAL_X * STAGE, ground + SEAL_Y * STAGE
	local first, second = part(t, 0.98, 1.2), part(t, 1.36, 1.76)
	local strain = (if first < 1 then math.sin(first * math.pi) else 0) * 0.35
		+ (if second < 1 then second ^ 0.7 else 0) * 0.75
	setGlow(scene, x, y, 260 * STAGE, if rip < 0 then strain else 0, RED)
	drawLines(scene, 960, ground - 185 * STAGE, if t < 1.3 then t - 0.98 else t - 1.36, 0.22, 470, 90, true, WHITE)

	scene.Cut.Visible = rip > 0 and rip < 0.22
	if scene.Cut.Visible then
		local k = rip / 0.22
		scene.Cut.BackgroundTransparency = k
		place(scene.Cut, x, y - 75 * STAGE, (120 + 600 * easeOut(k)) * STAGE, math.max(24 * (1 - k), 1), 2.4)
	end
	scene.Seal.Visible = rip >= 0 and rip < 1.5
	if scene.Seal.Visible then
		local close = 1 - math.exp(-2.4 * rip)
		local size = (1 + 0.22 * close) * STAGE
		place(
			scene.Seal,
			x - (75 * rip + 82 * math.sin(rip * 5)) * STAGE,
			y + (-195 * rip + 405 * rip * rip + 90 * close) * STAGE,
			118 * size,
			185 * size * (0.72 + 0.28 * math.cos(rip * 6)),
			-math.deg(0.7 * rip + 0.35 * math.sin(rip * 7))
		)
	end
	for index, tag in scene.Tags do
		tag.Visible = rip > 0 and rip < 1.6
		if tag.Visible then
			local side, way = if index == 1 then 1 else -1, 1 - math.exp(-2.2 * rip)
			tag.ImageTransparency = 1 - math.clamp((1.6 - rip) * 2, 0, 1)
			place(
				tag,
				960 + (side * (170 + 450 * way) + math.sin(rip * 7 + side) * 26) * STAGE,
				ground + (-420 - 190 * way + 420 * rip * rip) * STAGE,
				74 * STAGE,
				98 * STAGE * (0.4 + 0.6 * math.abs(math.cos(rip * 6))),
				math.deg(side * (rip * 3.2 + 0.2))
			)
		end
	end
	for index, scrap in scene.Scraps do
		scrap.Visible = rip > 0 and rip < 2
		if scrap.Visible then
			local way = 1 - math.exp(-2.6 * rip)
			local size = (9 + 17 * rnd(index + 8)) * 2.6
			scrap.ImageTransparency = 1 - math.clamp((2 - rip) * 1.6, 0, 1)
			place(
				scrap,
				x + ((rnd(index + 3) - 0.5) * 800 * way + math.sin(rip * 6 + index) * 24) * STAGE,
				y - 75 * STAGE + (-(260 + 560 * rnd(index + 31)) * way * 0.62 + 330 * rip * rip) * STAGE,
				size,
				size * (0.35 + 0.65 * math.abs(math.cos(rip * 8 + index))),
				math.deg(index + rip * 14 * (rnd(index) - 0.5)) % 360
			)
		end
	end
end

-- Nadir: katana kınından çekilir. Yerler sandık karesinin oranı cinsinden; bir birim = katana boyunca 1 adım.
local BLADE_X, BLADE_Y, BLADE_W, BLADE_H = 0.0086, 0.586, 0.8143, 0.1971
local SHEATH_X, SHEATH_Y, SHEATH_W, SHEATH_H = 0.2657, 0.6414, 0.5971, 0.2757
local STEP_X, STEP_Y, STEP_UP = 0.1986, 0.02103, 0.217
local MOUTH = 0.272 -- kının ağzı: namlunun bundan sağda kalan kısmı görünmez
local DRAW_FROM, SHEATH_FROM = 0.58, 1.54
local BLADE_CURVE = 0.075 / 3.24
local COLD = hex("beddff")
local function drawKatana(scene: Scene, t: number, ground: number)
	local pushed = easeBack(part(t, 0.58, 0.68))
	local out = part(t, 1.6, 2)
	local drawn = 0.24 * pushed + 2.62 * smooth(t, 0.9, 1.4) + 0.12 * part(t, 1.38, 1.62)
	local lifted = smooth(t, 1.36, 1.56)
	local blade = scene.Blade
	blade.Visible = t >= DRAW_FROM and out < 1
	if blade.Visible then
		local way = drawn + 7.5 * out * out
		local x = BLADE_X - STEP_X * way
		local y = BLADE_Y - STEP_Y * way - STEP_UP * (-BLADE_CURVE * drawn * drawn + 0.34 * lifted + out * out)
		local shown = math.clamp((MOUTH - x) / BLADE_W, 0.05, 1)
		blade.ImageRectSize = Vector2.new(542 * shown, 131)
		blade.Position = UDim2.fromScale(x, y)
		blade.Size = UDim2.fromScale(BLADE_W * shown, BLADE_H)
		blade.Rotation = -math.deg(2 * BLADE_CURVE * drawn - 0.05 * lifted - 0.2 * out)
	end
	local slide, fall = part(t, 1.54, 1.84), part(t, 1.72, 2.02)
	local sheath = scene.Sheath
	sheath.Visible = t >= SHEATH_FROM and fall < 1
	if sheath.Visible then
		local way = 1.05 * slide * (0.35 + 0.65 * slide) + 8 * fall * fall
		local up = 0.1 * smooth(way, 0.6, 1.1) - 0.5 * fall * fall
		sheath.Position = UDim2.fromScale(SHEATH_X + STEP_X * way, SHEATH_Y + STEP_Y * way - STEP_UP * up)
		sheath.Size = UDim2.fromScale(SHEATH_W, SHEATH_H)
		sheath.Rotation = math.deg(0.16 * fall)
	end

	-- Önce siper dibinde, çekilirken namlu boyunca, sonunda aydaki parıltı.
	local run = part(t, 0.96, 1.58)
	local guardX, guardY = 960 - 210 * STAGE, ground - 190 * STAGE
	local moon = 0.55 * peak(t, 0.36, 0.09) + smooth(t, 1.3, 1.76) * math.clamp(1 - (t - LID) * 4, 0, 1)
	if run > 0 and run < 1 then
		local seen = math.min(2.4, drawn)
		local x = guardX + (-139 * drawn + 139 * seen * (0.15 + 0.8 * run)) * STAGE
		local y = guardY + (-14 * drawn + 14 * seen * run) * STAGE
		local power = math.sin(math.pi * run)
		setGlow(scene, x, y, 210 * STAGE, 0.55 * power, ICE)
		setStar(scene, x, y, 86 * power, 1, math.deg(0.2 + t * 1.5))
	elseif t < 0.9 and t > 0.5 then
		local flash = peak(t, 0.74, 0.09)
		setGlow(scene, guardX, guardY, 170 * STAGE, 0.6 * flash, ICE_FLASH)
		setStar(scene, guardX, guardY - 8, 100 * flash, flash, math.deg(0.3 + t))
	else
		setGlow(scene, 960 - 50 * STAGE, ground - 351 * STAGE, (230 + 130 * moon) * STAGE, 0.62 * moon, MOONLIGHT)
		setStar(
			scene,
			960 + 12 * STAGE,
			ground - 397 * STAGE,
			78 * moon,
			if moon > 0.3 then moon else 0,
			math.deg(t * 1.4)
		)
	end
	if t < 0.55 then
		drawLines(scene, 960, ground - 185 * STAGE, t - 0.26, 0.22, 470, 90, true, COLD)
	else
		drawLines(scene, guardX, guardY, t - 0.67, 0.22, 120, 110, false, COLD)
	end
end

-- Kapaktaki hilal: ayrılır, yükselir, büyür ve eşyanın arkasında kalır.
local function crescentAt(op: number, ground: number): (number, number, number, number, number)
	local k = part(op, 0.02, 0.72)
	local e = k * k * (3 - 2 * k)
	return mix(960 - 50 * STAGE, 960, e) - math.sin(math.pi * k) * 34,
		mix(ground - 351 * STAGE, 352, easeOut(k)) - math.sin(math.pi * k ^ 0.75) ^ 1.15 * 165,
		mix(78 * STAGE, 262, 0.35 * e + 0.65 * easeBack(k) * e),
		-0.05 - 0.32 * math.sin(math.pi * k) * (1 - k) - 0.05 * e,
		e
end

local function drawCrescent(scene: Scene, op: number, time: number, on: boolean)
	on = on and op > 0.02
	scene.MoonGlow.Visible = on
	local last = #scene.Crescents
	for index, moon in scene.Crescents do
		local lag = (last - index) * 0.03
		moon.Visible = on and (index == last or op < 0.72 + lag)
		if moon.Visible then
			local x, y, radius, angle, grown = crescentAt(math.max(op - lag, 0.021), OPEN_Y)
			if index == last then
				angle += 0.02 * math.sin(time * 1.3) * grown
				radius *= 1 + 0.02 * math.sin(time * 2.2) * grown
				moon.ImageColor3 = CRESCENT_WHITE:Lerp(CRESCENT_BLUE, grown)
				moon.ImageTransparency = mix(0, 0.42, grown) - 0.3 * peak(op, 0.76, 0.09)
				scene.MoonGlow.ImageTransparency = 1 - mix(0.6, 0.3, grown)
				local reach = mix(230, 420, grown) * 2
				place(scene.MoonGlow, x, y, reach, reach)
			else
				moon.ImageTransparency = 1 - 0.16 * index / last * (1 - grown * 0.7)
			end
			local size = radius / 240 * 512
			place(moon, x, y, size, size, math.deg(angle))
		end
	end
end

-- Çizim ---------------------------------------------------------------------------------------
local function hideOpening(scene: Scene)
	for _, object in { scene.Cone, scene.Glow, scene.Star, scene.Seal, scene.Cut, scene.Shade, scene.Flower } do
		object.Visible = false
	end
	for _, list in { scene.Tags, scene.Scraps, scene.Lines, scene.Blast, scene.FrontPetals } do
		for _, object in list do
			object.Visible = false
		end
	end
	scene.Garden.Group.Visible = false
	scene.Fan.Group.Visible = false
	scene.SmallFan.Group.Visible = false
	scene.Shadow.Visible = false
	scene.Blade.Visible, scene.Sheath.Visible = false, false
	drawCrescent(scene, 0, 0, false)
	ChestLegendary.hide(scene.Legendary)
end

function ChestScene.idle(scene: Scene, rarity: string, time: number)
	hideOpening(scene)
	drawBackground(scene, rarity, time, 1, 0, false)
	if rarity == "Legendary" then
		ChestLegendary.idle(scene.Legendary, time)
	end
end

-- Sandığın o anki duruşu: kare, yer, ezilme, eğim. ChestController seçili sandığa uygular.
export type Pose = {
	Frame: number,
	Center: number, -- sandığın ekrandaki x'i
	X: number,
	Y: number, -- yerin (STAGE_Y) üstündeki kayma, sandık birimi
	Sx: number,
	Sy: number,
	Tilt: number,
	Ground: number, -- sandığın durduğu y
	Scale: number,
	Down: number, -- eşya çıkınca aşağı çekilme
	Stand: boolean,
	Shown: boolean,
	Tint: Color3, -- loş sahnede sandık da koyulaşır
}
local pose: Pose = {
	Frame = 1,
	Center = 960,
	X = 0,
	Y = 0,
	Sx = 1,
	Sy = 1,
	Tilt = 0,
	Ground = 0,
	Scale = 1,
	Down = 0,
	Stand = true,
	Shown = true,
	Tint = WHITE,
}

local function chestPose(rarity: string, t: number, op: number, garden: boolean)
	local isRare, isEpic = rarity == "Rare", rarity == "Epic"
	local first = if isRare then part(t, 0.26, 0.46) else part(t, 0.98, 1.2)
	local second = if isRare then part(t, 1.62, 1.86) else part(t, 1.36, 1.76)
	local hop = if first < 1 then math.sin(first * math.pi) else 0
	local strain = if second < 1 then second ^ 0.7 else 0
	local squash = 1 - 0.07 * strain - 0.03 * hop
	if op > 0 then
		squash += 0.17 * math.exp(-8 * op) * math.sin(op * 24 + 0.6)
	end
	local ripping = t - SEAL
	local shake = 5 * strain + (if ripping > 0 then 10 * math.max(0, 1 - ripping / 0.2) else 0)
	local tick = math.floor(t * 30)
	pose.X = (rnd(tick) - 0.5) * 2 * shake + math.sin(t * 57) * 5 * (hop + strain)
	pose.Y = 22 * math.abs(math.sin(first * math.pi * 2)) * hop
	pose.Tilt = -math.deg(math.sin(t * 46) * (0.03 * hop + (if isEpic then 0.03 else 0.05) * strain))
	pose.Stand = not garden
	pose.Shown = true
	pose.Ground = if garden then GARDEN_Y else OPEN_Y
	pose.Down = if isEpic then smooth(op, 0.72, 1.4) * 900 else part(op, 0.72, 1.22) ^ 3 * 900

	if op > 0 then
		pose.Frame = ChestArt.lidFrame(rarity, op)
	elseif isRare then
		pose.Frame = if t < DRAW_FROM then 1 elseif t < SHEATH_FROM then 3 else 2
	elseif isEpic then
		pose.Frame = if t < 1.42 then 1 elseif t < 1.6 then 2 elseif t < 1.68 then 3 else 4
	elseif ripping >= 0 then
		pose.Frame = 3
	else
		pose.Frame = if strain > 0 and math.sin(t * 40) > 0 then 2 else 1
	end
	if garden then
		local landed = t - LANDING
		pose.Shown = t > 0.2
		if landed < 0 then
			pose.Y = -landed / 0.32 * 900 / OPEN_SCALE
			squash *= 1.08
			pose.Tilt = -5.7 * math.min(1, -landed * 4)
		else
			squash *= 1 - 0.2 * math.exp(-9 * landed) * math.cos(landed * 22)
		end
	end
	pose.Sy, pose.Sx = squash, (2 - squash) * 0.5 + 0.5
end

local function drawLegendary(scene: Scene, clock: number, time: number): Pose
	local hall = ChestLegendary.draw(scene.Legendary, clock, time, scene.Wide, scene.Tall)
	drawBackground(scene, "Legendary", time, 0, 0, false)
	pose.Down, pose.Sx, pose.Sy, pose.Tilt, pose.X, pose.Y = 0, 1, 1, 0, 0, 0
	if not ChestScene.covered("Legendary", clock) then
		pose.Frame, pose.Center, pose.Ground, pose.Scale = 1, 960, 628, 1
		pose.Stand, pose.Shown, pose.Tint = true, true, WHITE
		return pose
	end
	pose.Frame = if hall.Op > 0 then ChestArt.lidFrame("Legendary", hall.Op) else 1
	pose.Center, pose.Ground, pose.Scale = hall.X, hall.Ground, hall.Scale
	pose.Sy, pose.Sx = hall.Squash, (2 - hall.Squash) * 0.5 + 0.5
	pose.Tilt, pose.X, pose.Y = hall.Tilt, hall.Shake, hall.Lift / hall.Scale
	pose.Stand, pose.Shown, pose.Tint = false, hall.Shown, hall.Tint
	return pose
end

-- Açılışın clock anı. Dönen tablo her karede yeniden kullanılır.
function ChestScene.draw(scene: Scene, rarity: string, clock: number, time: number): Pose
	if rarity == "Legendary" then
		return drawLegendary(scene, clock, time)
	end
	pose.Center, pose.Tint = 960, WHITE
	local isCommon, isRare, isEpic = rarity == "Common", rarity == "Rare", rarity == "Epic"
	local garden = isEpic and clock >= COVERED
	local op = clock - OPEN_AT[rarity]
	local t = math.max(op + LID, 0)
	drawBackground(scene, rarity, time, 1 - smooth(clock, 0.1, 0.75), easeOut(part(op, 0.6, 1.3)), garden)
	chestPose(rarity, t, op, garden)
	if isEpic and not garden then
		pose.Frame, pose.Sx, pose.Sy, pose.Tilt, pose.X, pose.Y = 1, 1, 1, 0, 0, 0
		pose.Ground, pose.Scale = 628, 1
	else
		pose.Scale = OPEN_SCALE
	end
	local ground = pose.Ground + pose.Down

	scene.Garden.Group.Visible = garden
	scene.Shadow.Visible = garden
	scene.Shade.Visible = garden and op > 0.8
	scene.Flower.Visible = garden and op > 0 and op < 0.7
	for _, petal in scene.FrontPetals do
		petal.Visible = garden
	end
	for _, petal in scene.BackPetals do
		petal.Visible = isEpic and not garden
	end
	if isEpic then
		drawFan(scene, clock)
		drawSmallFan(scene, op)
	end
	if garden then
		drawGarden(scene, time, clock, pose.Down)
		drawRain(scene.FrontPetals, time, 40)
		local near = part(t, LANDING - 0.32, LANDING)
		scene.Shadow.ImageTransparency = 1 - 0.75 * near
		place(scene.Shadow, 960, ground - 6, 900 * (0.4 + 0.6 * near), 190 * (0.4 + 0.6 * near))
		if op > 0 then
			drawBlast(scene, 960, ground - 330, op, 900, 1300, 2.1)
		else
			drawBlast(scene, 960, ground - 20, t - LANDING, 620, 900, 1.5)
		end
		local lockX, lockY = 960 - 81 * STAGE, ground - 177 * STAGE
		setGlow(
			scene,
			lockX,
			lockY,
			240 * STAGE,
			0.7 * smooth(t, 1.3, 1.5) * math.clamp(1 - (t - SEAL) * 4, 0, 1),
			LOCK_GOLD
		)
		drawLines(scene, lockX, lockY, t - 1.5, 0.24, 70, 110, false, LOCK_LINES)
		if scene.Shade.Visible then
			scene.Shade.BackgroundTransparency = 1 - smooth(op, 0.8, 1.4)
			place(scene.Shade, 960, 780 + (scene.Tall - 1080) / 4, scene.Wide * 1.1, 600 + (scene.Tall - 1080) / 2)
		end
		if scene.Flower.Visible then
			local k = op / 0.7
			local size = (70 + easeOut(k) * 620) / 244 * 512
			scene.Flower.ImageTransparency = 0.2 + 0.8 * k
			place(scene.Flower, 960, 540, size, size, k * 29)
		end
	elseif isCommon then
		drawSeal(scene, t, ground)
	elseif isRare then
		drawKatana(scene, t, ground)
	end
	drawCrescent(scene, op, time, isRare)

	-- Kapak açılınca içeriden vuran ışık.
	local light = smooth(op, 0.05, 0.35) * (1 - part(op, 0.7, 1))
	scene.Cone.Visible = light > 0.01
	if scene.Cone.Visible then
		scene.Cone.ImageTransparency = 1 - 0.4 * light
		place(scene.Cone, 960 + 30, ground - 445, 680, 510, 180)
	end
	return pose
end

-- İndirilecek görseller: her asset için bir ImageLabel (açılış kareleri dahil). Efsanevi'nin sayfaları çoktur, onlar
-- sadece o sandık seçilince indirilir (preloadLegendary).
function ChestScene.preload(scene: Scene): { Instance }
	local list: { Instance }, seen: { [string]: boolean } = {}, {}
	for _, root in { scene.Back, scene.Front, scene.Mid, scene.Fan.Group } do
		for _, object in root:GetDescendants() do
			local own = object:IsDescendantOf(scene.Legendary.World.Group)
				or object:IsDescendantOf(scene.Legendary.Hall.Group)
				or object:IsDescendantOf(scene.Legendary.Hall.Over)
			if not own and object:IsA("ImageLabel") and object.Image ~= "" and not seen[object.Image] then
				seen[object.Image] = true
				table.insert(list, object)
			end
		end
	end
	for _, object in scene.OpenFrames do
		table.insert(list, object)
	end
	return list
end

function ChestScene.preloadLegendary(scene: Scene): { Instance }
	return ChestLegendary.preload(scene.Legendary)
end

function ChestScene.hide(scene: Scene)
	hideOpening(scene)
	drawBackground(scene, "", 0, 0, 0, false)
end

return ChestScene
