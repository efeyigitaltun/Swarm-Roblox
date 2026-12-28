--!strict
-- Takım sahnesinin verisi (Util/TeamStage çizer): kamera, kişi sayısına göre diziliş, ahşap sahne ve duruşlar. Kod yok.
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
export type Block = { Name: string, At: { number }, Size: { number }, Color: string }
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

-- Ahşap sahne: zemin y = 0. At parçanın ortası.
local deck: { Block } = {}
local function block(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: string)
	table.insert(deck, { Name = name, At = { x, y, z }, Size = { w, h, d }, Color = color })
end
local HALF, BACK, FRONT = 8.9, -4.6, 2.8
local PLANKS = { "8a5638", "7b4a30", "93603f" }
for index = 1, 7 do
	local depth = (FRONT - BACK) / 7
	block("Plank", 0, -0.15, BACK + (index - 0.5) * depth, HALF * 2, 0.3, depth - 0.05, PLANKS[index % 3 + 1])
end
block("PlankGap", 0, -0.22, (FRONT + BACK) / 2, HALF * 2 - 0.1, 0.3, FRONT - BACK - 0.1, "3c2118")
block("CarpetEdge", 0, -0.12, -0.5, HALF * 2 - 0.9, 0.26, 4.7, "f0b94a")
block("Carpet", 0, -0.11, -0.5, HALF * 2 - 1.3, 0.28, 4.3, "5b2f9e")
block("Rim", 0, -0.14, FRONT + 0.08, HALF * 2 + 0.3, 0.3, 0.2, "ffc95a")
block("Face", 0, -0.65, (FRONT + BACK) / 2, HALF * 2 + 0.1, 0.75, FRONT - BACK, "a3263a")
block("Trim", 0, -1.06, FRONT + 0.02, HALF * 2 + 0.3, 0.12, 0.2, "ffc95a")
block("Base", 0, -1.45, (FRONT + BACK) / 2 + 0.2, HALF * 2 + 0.6, 0.7, FRONT - BACK + 0.6, "4b4668")
for index = -3, 3 do
	block("Stud", index * 2.7, -0.62, FRONT + 0.02, 0.34, 0.34, 0.16, "ffc95a")
end
-- Arkadaki alçak korkuluk ve iki uçta fenerler.
block("Rail", 0, 1.5, BACK + 0.2, HALF * 2 - 0.4, 0.2, 0.24, "b52c40")
block("Rail", 0, 0.8, BACK + 0.2, HALF * 2 - 0.4, 0.14, 0.16, "8c2034")
for index = -2, 2 do
	block("Post", index * 3.1, 0.85, BACK + 0.2, 0.3, 1.7, 0.3, "b52c40")
	block("PostCap", index * 3.1, 1.8, BACK + 0.2, 0.4, 0.22, 0.4, "ffc95a")
end
for _, side in { -1, 1 } do
	local x = side * (HALF - 0.35)
	block("LanternPost", x, 1.2, BACK + 0.2, 0.36, 2.4, 0.36, "3a2030")
	block("LanternFoot", x, 2.45, BACK + 0.2, 1.05, 0.16, 1.05, "3a2030")
	block("LanternLight", x, 3.05, BACK + 0.2, 0.8, 1.05, 0.8, "ffe3a0")
	block("LanternBar", x, 3.05, BACK + 0.62, 0.1, 1.05, 0.06, "3a2030")
	block("LanternRoof", x, 3.68, BACK + 0.2, 1.3, 0.22, 1.3, "3a2030")
	block("LanternTop", x, 3.88, BACK + 0.2, 0.7, 0.2, 0.7, "ffc95a")
end
TeamScene.DECK = deck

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
