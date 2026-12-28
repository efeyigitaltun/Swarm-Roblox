--!strict
-- Takım sahnesinin verisi (Util/TeamStage çizer): kamera, kişi sayısına göre diziliş, haritaya özel sahneler ve duruşlar.
--   * Diziliş: 1. sıra odanın sahibi. X sağa, Z kameraya doğru (stud).
--   * Duruş: "Center" ortadakiler, "Side" kenardakiler içindir. Side duruşları soldaki oyuncuya göre yazılır (sağ kol
--     dışta kalır); sağdakinde ayna görüntüsü kullanılır. Açılar derece: { öne/yukarı, sola dönüş, sağa açılma }.
export type Turn = { number }
export type Pose = {
	Name: string,
	R6: boolean?, -- dirseksiz (R6) karakterde de düzgün duran duruş
	Turn: number?, -- gövdenin sahnenin ortasına dönüşü
	Joints: { [string]: Turn },
}
-- At: ortası. Size: en, boy, derinlik (Ball: çap; Disc: çap, kalınlık). Yaw: derece. Clear: saydamlık.
export type Block = {
	Name: string,
	At: { number },
	Size: { number },
	Color: string,
	Shape: ("Ball" | "Disc")?,
	Yaw: number?,
	Clear: number?,
}
-- Haritanın sahnesi: parçalar ve karakterlere vuran ışık.
export type Set = { Blocks: { Block }, Ambient: string, Light: string }
export type Spot = { X: number, Z: number }

local TeamScene = {}

TeamScene.CAMERA = { Y = 9.05, Z = 34, Pitch = -8.5, FieldOfView = 30 }
TeamScene.SIDE_FROM = 3.5 -- ortadan bu kadar uzaktaki oyuncu "Side" duruşu alır

TeamScene.FORMATIONS = {
	{ { X = 0, Z = 0.6 } },
	{ { X = -2.4, Z = 0.4 }, { X = 2.4, Z = 0.4 } },
	{ { X = 0, Z = 0.9 }, { X = -4.7, Z = -0.6 }, { X = 4.7, Z = -0.6 } },
	{ { X = -2.3, Z = 0.8 }, { X = 2.3, Z = 0.8 }, { X = -6.7, Z = -0.8 }, { X = 6.7, Z = -0.8 } },
} :: { { Spot } }

-- Sahneler: zemin y = 0, x -8.9..8.9, z -4.6..2.8. Kenardaki oyuncu fenerin önünde kalır.
local HALF, BACK, FRONT = 8.9, -4.6, 2.8
local MIDDLE, DEPTH = (FRONT + BACK) / 2, FRONT - BACK
local RAIL = BACK + 0.25 -- arkadaki korkuluğun çizgisi

type Extra = { Shape: ("Ball" | "Disc")?, Yaw: number?, Clear: number? }
local function builder(): ({ Block }, (string, { number }, { number }, string, Extra?) -> ())
	local blocks: { Block } = {}
	return blocks,
		function(name, at, size, color, extra)
			local more: Extra = extra or {}
			table.insert(blocks, {
				Name = name,
				At = at,
				Size = size,
				Color = color,
				Shape = more.Shape,
				Yaw = more.Yaw,
				Clear = more.Clear,
			})
		end
end

-- Sonsuz Kale: koyu ahşap çerçevede tatami, altında içinden ışık sızan shoji, uçlarda asılı kâğıt fenerler.
local function buildKeep(): Set
	local blocks, add = builder()
	local BEAM, WOOD, EDGE, GOLD = "3b2316", "5b3822", "26382f", "d9a441"
	add("Frame", { 0, -0.2, MIDDLE }, { HALF * 2, 0.36, DEPTH }, WOOD)
	for column = 0, 3 do
		for row = 0, 1 do
			local x, z = -6.36 + column * 4.24, BACK + 1.98 + row * 3.42
			local tone = if (column + row) % 2 == 0 then "c4b06c" else "b19c58"
			add("MatEdge", { x, -0.12, z }, { 4.12, 0.26, 3.28 }, EDGE)
			add("Mat", { x, -0.11, z }, { 4.12, 0.28, 2.76 }, tone)
			for line = -1, 1 do
				add("MatLine", { x, -0.105, z + line * 0.69 }, { 4.1, 0.28, 0.05 }, "a08b4b")
			end
		end
	end
	-- Ön yüz: ışıklı kâğıt, ince çıtalar, kalın dikmeler.
	add("FrontBeam", { 0, -0.2, FRONT + 0.1 }, { HALF * 2 + 0.4, 0.4, 0.3 }, WOOD)
	add("Paper", { 0, -0.85, MIDDLE }, { HALF * 2 - 0.1, 0.95, DEPTH - 0.1 }, "ffdc94")
	add("PaperGlow", { 0, -1.12, MIDDLE }, { HALF * 2 - 0.08, 0.4, DEPTH - 0.08 }, "ffc566")
	add("SlatRow", { 0, -0.84, FRONT }, { HALF * 2, 0.06, 0.08 }, BEAM)
	for index = -14, 14 do
		add("Slat", { index * 0.6, -0.85, FRONT }, { 0.06, 0.95, 0.08 }, BEAM)
	end
	for index = -3, 3 do
		add("Column", { index * 2.95, -0.8, FRONT + 0.04 }, { 0.32, 1.1, 0.28 }, BEAM)
		add("Fitting", { index * 2.95, -0.2, FRONT + 0.26 }, { 0.44, 0.24, 0.06 }, GOLD)
	end
	add("Sill", { 0, -1.45, MIDDLE + 0.1 }, { HALF * 2 + 0.6, 0.32, DEPTH + 0.5 }, BEAM)
	add("SillLight", { 0, -1.3, FRONT + 0.3 }, { HALF * 2 + 0.6, 0.05, 0.12 }, "8a5a34")
	-- Köşk korkuluğu.
	for _, y in { 0.55, 1.05, 1.62 } do
		local top = y > 1.5
		add("Rail", { 0, y, RAIL }, { HALF * 2 - 0.6, if top then 0.2 else 0.12, if top then 0.26 else 0.14 }, WOOD)
	end
	for index = -10, 10 do
		add("Baluster", { index * 0.8, 0.8, RAIL }, { 0.1, 0.55, 0.1 }, BEAM)
	end
	for index = -2, 2 do
		add("Post", { index * 3.2, 0.9, RAIL }, { 0.32, 1.8, 0.32 }, BEAM)
		add("PostCap", { index * 3.2, 1.86, RAIL }, { 0.42, 0.14, 0.42 }, GOLD)
		add("PostKnob", { index * 3.2, 2.08, RAIL }, { 0.36 }, GOLD, { Shape = "Ball" })
	end
	-- Uçlarda dikme, kolundan sarkan yuvarlak fener.
	for _, side in { -1, 1 } do
		local x = side * (HALF - 0.3)
		add("LampPost", { x, 2.55, RAIL }, { 0.36, 5.1, 0.36 }, BEAM)
		add("LampArm", { x + side * 0.15, 4.9, RAIL + 0.5 }, { 0.26, 0.26, 2 }, WOOD)
		add("LampTip", { x + side * 0.15, 4.9, RAIL + 1.52 }, { 0.32, 0.32, 0.08 }, GOLD)
		local lampX, lampZ = x + side * 0.15, RAIL + 1.15
		add("LampRope", { lampX, 4.6, lampZ }, { 0.06, 0.5, 0.06 }, BEAM)
		add("LampTop", { lampX, 4.32, lampZ }, { 0.7, 0.16 }, BEAM, { Shape = "Disc" })
		add("Lamp", { lampX, 3.72, lampZ }, { 1.3 }, "ffd98a", { Shape = "Ball" })
		for ring = -1, 1 do
			local wide = if ring == 0 then 1.32 else 1.16
			add("LampRing", { lampX, 3.72 + ring * 0.3, lampZ }, { wide, 0.04 }, "c98a3a", { Shape = "Disc" })
		end
		add("LampFoot", { lampX, 3.12, lampZ }, { 0.6, 0.14 }, BEAM, { Shape = "Disc" })
		add("LampTassel", { lampX, 2.8, lampZ }, { 0.12, 0.5, 0.12 }, "b3302f")
		add("LampGlow", { lampX, 3.72, lampZ }, { 2.3 }, "ffc05a", { Shape = "Ball", Clear = 0.82 })
	end
	return { Blocks = blocks, Ambient = "c8b8b4", Light = "ffecc8" }
end

-- Ay Işığı Tapınağı: ay ışığında taş avlu, önde basamaklar, kırmızı korkuluk, taş fenerler, kiraz çiçekleri.
local function buildShrine(): Set
	local blocks, add = builder()
	local BODY, DARK, RED, NAVY = "7a72b4", "4d4688", "e8443a", "2c2160"
	local SLABS = { "a9a2dc", "9a92cf", "b5afe4" }
	add("Joint", { 0, -0.2, MIDDLE }, { HALF * 2, 0.34, DEPTH }, "6b63a6")
	for column = -3, 3 do
		for row = 0, 2 do
			local path = column == 0
			local tone = if path then "d3cef5" else SLABS[(column * 2 + row * 5) % 3 + 1]
			local z = BACK + (row + 0.5) * DEPTH / 3
			add("Slab", { column * 2.54, -0.13, z }, { 2.44, 0.28, DEPTH / 3 - 0.1 }, tone)
		end
	end
	add("Rim", { 0, -0.18, FRONT + 0.1 }, { HALF * 2 + 0.3, 0.34, 0.3 }, "c4bdf0")
	add("Body", { 0, -0.85, MIDDLE }, { HALF * 2, 1.1, DEPTH }, BODY)
	for index = -4, 4 do
		add("BodyJoint", { index * 2.1 + 0.4, -0.85, FRONT }, { 0.07, 1, 0.06 }, DARK)
	end
	add("BodyJoint", { 0, -0.9, FRONT }, { HALF * 2, 0.07, 0.06 }, DARK)
	add("Base", { 0, -1.5, MIDDLE + 0.1 }, { HALF * 2 + 0.7, 0.4, DEPTH + 0.6 }, DARK)
	-- Basamaklar tapınağın yoluna iner.
	add("Step", { 0, -0.8, FRONT + 0.55 }, { 5, 0.7, 0.9 }, "c4bdf0")
	add("StepFace", { 0, -0.85, FRONT + 0.98 }, { 4.9, 0.58, 0.08 }, "8f87c6")
	add("Step", { 0, -1.3, FRONT + 1.2 }, { 5.8, 0.7, 1 }, "b5afe4")
	add("StepFace", { 0, -1.35, FRONT + 1.68 }, { 5.7, 0.58, 0.08 }, "7a72b4")
	-- Ön yüzde kutsal halat ve beyaz kâğıtlar.
	for _, side in { -1, 1 } do
		add("Rope", { side * 5.8, -0.5, FRONT + 0.16 }, { 6, 0.2, 0.2 }, "f0dc9c")
		for index = 0, 3 do
			local x = side * (3.55 + index * 1.5)
			add("Paper", { x, -0.76, FRONT + 0.18 }, { 0.26, 0.36, 0.05 }, "ffffff")
			add("Paper", { x + 0.13, -1.04, FRONT + 0.18 }, { 0.26, 0.32, 0.05 }, "f2ecff")
		end
	end
	-- Kırmızı korkuluk; ortası tapınak kapısına açık.
	for _, side in { -1, 1 } do
		local center, width = side * 5.3, 5.8
		add("Rail", { center, 1.5, RAIL }, { width, 0.22, 0.26 }, RED)
		add("Rail", { center, 0.85, RAIL }, { width, 0.14, 0.16 }, "c42f38")
		for index = 0, 2 do
			local x = side * (2.4 + index * 2.7)
			add("Post", { x, 0.95, RAIL }, { 0.36, 1.9, 0.36 }, RED)
			add("PostCap", { x, 1.98, RAIL }, { 0.48, 0.2, 0.48 }, NAVY)
			add("PostKnob", { x, 2.22, RAIL }, { 0.36 }, "ffd34d", { Shape = "Ball" })
		end
		-- Taş fener.
		local x, z = side * (HALF - 0.55), RAIL + 0.55
		add("LanternFoot", { x, 0.15, z }, { 1.3, 0.3, 1.3 }, BODY)
		add("LanternShaft", { x, 1.1, z }, { 0.62, 1.7 }, "a9a2dc", { Shape = "Disc" })
		add("LanternShelf", { x, 2.05, z }, { 1.3, 0.24, 1.3 }, "b5afe4")
		add("LanternLight", { x, 2.65, z }, { 0.86, 0.98, 0.86 }, "ffe07a")
		for _, bar in { -0.42, 0, 0.42 } do
			add("LanternBar", { x + bar, 2.65, z + 0.43 }, { 0.09, 0.98, 0.06 }, NAVY)
			add("LanternBar", { x - side * 0.43, 2.65, z + bar }, { 0.06, 0.98, 0.09 }, NAVY)
		end
		add("LanternRoof", { x, 3.24, z }, { 1.7, 0.2, 1.7 }, BODY)
		add("LanternRoof", { x, 3.42, z }, { 1.2, 0.2, 1.2 }, "a9a2dc")
		add("LanternRoof", { x, 3.58, z }, { 0.7, 0.18, 0.7 }, "b5afe4")
		add("LanternKnob", { x, 3.82, z }, { 0.4 }, "c4bdf0", { Shape = "Ball" })
		add("LanternGlow", { x, 2.65, z }, { 2.2 }, "ffd76a", { Shape = "Ball", Clear = 0.82 })
		-- Köşede çiçek açmış çalı.
		for index, puff in
			{ { 9.3, 0.5, -5.2, 2.2 }, { 8.1, 0.35, -5.5, 1.7 }, { 9.9, 0.1, -4.2, 1.5 }, { 9.5, 1.3, -5.6, 1.5 } }
		do
			local tone = if index % 2 == 0 then "ffb8e4" else "ff8fd2"
			add("Blossom", { side * puff[1], puff[2], puff[3] }, { puff[4] }, tone, { Shape = "Ball" })
		end
	end
	-- Yere düşmüş yapraklar.
	for index = 1, 34 do
		local x = (index * 0.618 % 1 - 0.5) * (HALF * 2 - 0.8)
		local z = BACK + 0.5 + (index * 0.381 + index * index * 0.07) % 1 * (DEPTH - 0.8)
		local tone = if index % 3 == 0 then "ffd3ee" else "ff9fd8"
		add("Petal", { x, 0.03, z }, { 0.26, 0.03, 0.15 }, tone, { Yaw = index * 47 % 180 })
	end
	return { Blocks = blocks, Ambient = "bcb8ea", Light = "f4ecff" }
end

TeamScene.DEFAULT = "map_endless_keep" -- sahnesi olmayan harita bunu kullanır
TeamScene.SETS = {
	map_endless_keep = buildKeep(),
	map_moonlit_shrine = buildShrine(),
} :: { [string]: Set }

TeamScene.POSES = {
	Center = {
		{
			Name = "HandsOnHips",
			Joints = {
				RightShoulder = { -8, 0, 46 },
				RightElbow = { 14, 0, -92 },
				LeftShoulder = { -8, 0, -46 },
				LeftElbow = { 14, 0, 92 },
				Neck = { 5, 0, 0 },
				RightHip = { 0, 0, 10 },
				LeftHip = { 0, 0, -10 },
				RightAnkle = { 0, 0, -10 },
				LeftAnkle = { 0, 0, 10 },
			},
		},
		{
			Name = "ArmsCrossed",
			Joints = {
				RightShoulder = { 44, 0, 8 },
				RightElbow = { 14, 0, -98 },
				LeftShoulder = { 30, 0, -8 },
				LeftElbow = { 14, 0, 98 },
				Neck = { 4, 12, 0 },
				RightHip = { 0, 0, 9 },
				LeftHip = { 0, 0, -9 },
				RightAnkle = { 0, 0, -9 },
				LeftAnkle = { 0, 0, 9 },
			},
		},
		{
			Name = "FistUp",
			R6 = true,
			Joints = {
				RightShoulder = { 62, 0, 34 },
				RightElbow = { 108, 0, 0 },
				LeftShoulder = { -14, 0, -20 },
				LeftElbow = { 34, 0, 0 },
				Waist = { 0, 12, 0 },
				Neck = { 6, -10, 0 },
				RightHip = { 0, 0, 12 },
				LeftHip = { 0, 0, -12 },
				RightAnkle = { 0, 0, -12 },
				LeftAnkle = { 0, 0, 12 },
			},
		},
		{
			Name = "PointForward",
			R6 = true,
			Joints = {
				RightShoulder = { 82, -26, 0 },
				RightElbow = { 6, 0, 0 },
				LeftShoulder = { -8, 0, -46 },
				LeftElbow = { 14, 0, 92 },
				Waist = { 0, 16, 0 },
				Neck = { 0, -14, 0 },
				RightHip = { 0, 0, 10 },
				LeftHip = { 0, 0, -8 },
				RightAnkle = { 0, 0, -10 },
				LeftAnkle = { 0, 0, 8 },
			},
		},
		{
			Name = "Guard",
			Joints = {
				RightShoulder = { 48, 0, 14 },
				RightElbow = { 92, 0, -18 },
				LeftShoulder = { 66, 0, -10 },
				LeftElbow = { 72, 0, 22 },
				Waist = { -6, 18, 0 },
				Neck = { 4, -16, 0 },
				RightHip = { -14, 0, 12 },
				RightKnee = { -10, 0, 0 },
				RightAnkle = { 20, 0, -10 },
				LeftHip = { 20, 0, -10 },
				LeftKnee = { -26, 0, 0 },
				LeftAnkle = { 6, 0, 8 },
			},
		},
	},
	Side = {
		{
			Name = "Wave",
			R6 = true,
			Turn = 8,
			Joints = {
				RightShoulder = { 10, 0, 98 },
				RightElbow = { 0, 0, 68 },
				LeftShoulder = { -8, 0, -46 },
				LeftElbow = { 14, 0, 92 },
				Neck = { 4, 0, 8 },
				RightHip = { 0, 0, 7 },
				RightAnkle = { 0, 0, -7 },
				LeftHip = { 0, 0, -7 },
				LeftAnkle = { 0, 0, 7 },
			},
		},
		{
			Name = "HandBehindHead",
			Turn = 14,
			Joints = {
				RightShoulder = { 138, 0, 42 },
				RightElbow = { 118, 0, -20 },
				LeftShoulder = { -8, 0, -46 },
				LeftElbow = { 14, 0, 92 },
				Neck = { 6, 0, -8 },
				RightHip = { 0, 0, 6 },
				RightAnkle = { 0, 0, -6 },
				LeftHip = { 0, 0, -8 },
				LeftAnkle = { 0, 0, 8 },
			},
		},
		{
			Name = "Thinking",
			Turn = 18,
			Joints = {
				RightShoulder = { 48, 0, 4 },
				RightElbow = { 122, 0, -26 },
				LeftShoulder = { 28, 0, -6 },
				LeftElbow = { 16, 0, 96 },
				Neck = { -4, 10, 6 },
				RightHip = { 0, 0, 5 },
				RightAnkle = { 0, 0, -5 },
				LeftHip = { 0, 0, -7 },
				LeftAnkle = { 0, 0, 7 },
			},
		},
		{
			Name = "CoolCross",
			Turn = 32,
			Joints = {
				RightShoulder = { 44, 0, 8 },
				RightElbow = { 14, 0, -98 },
				LeftShoulder = { 30, 0, -8 },
				LeftElbow = { 14, 0, 98 },
				Neck = { 4, -26, 0 },
				RightHip = { 0, 0, 8 },
				RightAnkle = { 0, 0, -8 },
				LeftHip = { 0, 0, -8 },
				LeftAnkle = { 0, 0, 8 },
			},
		},
		{
			Name = "CheerIn",
			R6 = true,
			Turn = 10,
			Joints = {
				RightShoulder = { -8, 0, 46 },
				RightElbow = { 14, 0, -92 },
				LeftShoulder = { 70, 0, -30 },
				LeftElbow = { 104, 0, 0 },
				Neck = { 6, 8, 0 },
				RightHip = { 0, 0, 10 },
				RightAnkle = { 0, 0, -10 },
				LeftHip = { 0, 0, -8 },
				LeftAnkle = { 0, 0, 8 },
			},
		},
	},
} :: { [string]: { Pose } }

return TeamScene
