--!strict
-- Pürüzsüz Soul efekt şekilleri (sadece istemci, açılışta bir kez): damarlı kelebek kanadı, iki ucu sivri iğne, damla,
-- halka. Şekiller burada hesaplanır ve EditableMesh ile MeshPart'a çevrilir (yüklenmiş asset gerekmez).
-- Mesh kurulamazsa (Game Settings > Security'deki mesh izni kapalıysa) Build nil döner; çağıran parçalı modele düşer.
local AssetService = game:GetService("AssetService")

local ModelTemplate = require(script.Parent.ModelTemplate)

-- Köşeler kendi kutusunun ortasına göredir; Offset ortanın şeklin köküne göre yeridir.
export type Shape = { Points: { Vector3 }, Triangles: { { number } }, Offset: Vector3, Size: Vector3 }
export type Layer = { Name: string, Color: Color3, Neon: boolean, Shape: Shape }
export type Templates = {
	Wings: { Model }, -- sağ, sol; menteşe kökte, sağ kanat +X'e, baş +Y'ye
	SmallWings: { Model }, -- aynısı, daha az katman
	Needle: MeshPart, -- boyu Z'de 1, çapı 1
	Drop: MeshPart, -- sivri ucu +Y'de, boyu 1
	Ring: MeshPart, -- XZ düzleminde, çapı 1
}
type Builder = { Points: { Vector3 }, Triangles: { { number } } }
type Curve = { { number } } -- { derece, yarıçap }

local DARK, DEEP = Color3.fromRGB(30, 16, 46), Color3.fromRGB(104, 34, 190)
local BRIGHT, PALE = Color3.fromRGB(176, 84, 250), Color3.fromRGB(238, 206, 255)

-- Kanatların dış çizgisi, menteşeden açıya göre uzaklık.
local UPPER: Curve = {
	{ 3, 0.1 },
	{ 8, 1.15 },
	{ 17, 1.62 },
	{ 27, 1.86 },
	{ 38, 2.12 },
	{ 49, 2.42 },
	{ 58, 2.6 },
	{ 65, 2.56 },
	{ 71, 2.25 },
	{ 76, 1.65 },
	{ 81, 0.1 },
}
local LOWER: Curve = {
	{ -88, 0.1 },
	{ -80, 0.95 },
	{ -70, 1.36 },
	{ -58, 1.62 },
	{ -44, 1.7 },
	{ -30, 1.66 },
	{ -16, 1.5 },
	{ -5, 1.15 },
	{ 4, 0.1 },
}
local UPPER_VEINS = { 12, 24, 36, 47, 57, 66, 75 } -- derece; damarlar, aradaki hücreler renkli
local LOWER_VEINS = { -80, -66, -52, -38, -24, -8 }
local TAIL_AT, TAIL_WIDE, TAIL_LONG = -59, 3.2, 0.62 -- alt kanadın kuyruğu: derece, derece, stud
local CUP = 0.05 -- kanadın çukurluğu
local GAP = 0.035 -- stud; damarın yarı kalınlığı
local LIFT = 0.022 -- stud; katmanların arası

local ButterflyMesh = {}

local function newBuilder(): Builder
	return { Points = {}, Triangles = {} }
end

-- Köşe ızgarası (satır x sütun) ve iki yüzü; ön ve arka ayrı köşe kullanır, gölgesi düzgün kalır.
local function addSheet(build: Builder, grid: { { Vector2 } }, side: number, lift: number)
	for face = 1, -1, -2 do
		local first = #build.Points
		local columns = #grid[1]
		for _, row in grid do
			for _, point in row do
				local z = -CUP * point.X * point.X + face * lift
				table.insert(build.Points, Vector3.new(point.X * side, point.Y, z))
			end
		end
		for r = 1, #grid - 1 do
			for c = 1, columns - 1 do
				local a = first + (r - 1) * columns + c
				local b, d = a + 1, a + columns
				local e = d + 1
				if face * side > 0 then
					table.insert(build.Triangles, { a, b, e })
					table.insert(build.Triangles, { a, e, d })
				else
					table.insert(build.Triangles, { a, e, b })
					table.insert(build.Triangles, { a, d, e })
				end
			end
		end
	end
end

-- Catmull-Rom: açıdaki yarıçap.
local function sample(curve: Curve, angle: number): number
	local index = 1
	while index < #curve - 1 and angle > curve[index + 1][1] do
		index += 1
	end
	local a, b = curve[index], curve[index + 1]
	local before, after = curve[math.max(index - 1, 1)], curve[math.min(index + 2, #curve)]
	local t = math.clamp((angle - a[1]) / (b[1] - a[1]), 0, 1)
	local value = 0.5
		* (
			2 * a[2]
			+ (b[2] - before[2]) * t
			+ (2 * before[2] - 5 * a[2] + 4 * b[2] - after[2]) * t * t
			+ (3 * a[2] - before[2] - 3 * b[2] + after[2]) * t * t * t
		)
	return math.max(value, 0.1)
end

local function polar(angle: number, radius: number): Vector2
	local turn = math.rad(angle)
	return Vector2.new(math.cos(turn) * radius, math.sin(turn) * radius)
end

-- Kanadın dış yarıçapı: damarların arasında hafif girintili, alt kanatta kuyruk.
local function edge(curve: Curve, veins: { number }, scallop: number, angle: number): number
	local radius = sample(curve, angle)
	for k = 1, #veins - 1 do
		if angle > veins[k] and angle < veins[k + 1] then
			radius *= 1 - scallop * math.sin(math.pi * (angle - veins[k]) / (veins[k + 1] - veins[k]))
		end
	end
	if curve == LOWER then
		radius += TAIL_LONG * math.exp(-((angle - TAIL_AT) / TAIL_WIDE) ^ 2)
	end
	return radius
end

-- İki damarın arasındaki hücre: inner ve outer kanadın payı, ucu yuvarlak. shrink: kenarlardan ek pay (stud).
local function addCell(
	build: Builder,
	curve: Curve,
	from: number,
	to: number,
	inner: number,
	outer: number,
	shrink: number,
	side: number,
	lift: number
)
	local ACROSS, ALONG = 5, 5
	local middle = (from + to) / 2
	local long = sample(curve, middle)
	local grid = {}
	for r = 0, ALONG do
		local share = r / ALONG
		local row = {}
		for c = 0, ACROSS do
			local s = c / ACROSS * 2 - 1
			-- Uçlar yarım daire gibi kapanır.
			local round = 1 - 0.16 * s * s
			local low = long * inner + shrink + 0.06 * s * s
			local radius = low + (long * outer * round - shrink - low) * share
			local cut = math.deg((GAP + shrink) / math.max(radius, 0.2))
			local half = math.max((to - from) / 2 - cut, 0.3)
			table.insert(row, polar(middle + s * half, radius))
		end
		table.insert(grid, row)
	end
	addSheet(build, grid, side, lift)
end

local function addDot(build: Builder, at: Vector2, radius: number, side: number, lift: number)
	local grid = { {}, {} }
	for k = 0, 8 do
		local turn = 2 * math.pi * k / 8
		table.insert(grid[1], at)
		table.insert(grid[2], at + Vector2.new(math.cos(turn), math.sin(turn)) * radius)
	end
	addSheet(build, grid, side, lift)
end

local function close(build: Builder): Shape
	local low, high = build.Points[1], build.Points[1]
	for _, point in build.Points do
		low, high = low:Min(point), high:Max(point)
	end
	local middle = (low + high) / 2
	for k, point in build.Points do
		build.Points[k] = point - middle
	end
	return { Points = build.Points, Triangles = build.Triangles, Offset = middle, Size = high - low }
end

-- side: 1 sağ, -1 sol kanat.
function ButterflyMesh.WingLayers(side: number): { Layer }
	local frame, deep, bright, pale = newBuilder(), newBuilder(), newBuilder(), newBuilder()
	for index, curve in { UPPER, LOWER } do
		local veins = if index == 1 then UPPER_VEINS else LOWER_VEINS
		local scallop = if index == 1 then 0.035 else 0.09
		local first, last = curve[1][1], curve[#curve][1]
		local grid = {}
		for r = 0, 2 do
			local row = {}
			for c = 0, 60 do
				local angle = first + (last - first) * c / 60
				table.insert(row, polar(angle, edge(curve, veins, scallop, angle) * (0.02 + 0.98 * r / 2)))
			end
			table.insert(grid, row)
		end
		-- Alt kanat üsttekinin biraz arkasında kalır.
		addSheet(frame, grid, side, if index == 1 then LIFT * 0.5 else LIFT * 0.35)
		for k = 1, #veins - 1 do
			local from, to = veins[k], veins[k + 1]
			local middle = (from + to) / 2
			local reach = sample(curve, middle)
			addCell(deep, curve, from, to, 0.42, if index == 1 then 0.86 else 0.8, 0, side, LIFT)
			addCell(bright, curve, from, to, 0.45, 0.72, 0.03, side, LIFT * 1.5)
			addCell(pale, curve, from, to, 0.48, 0.58, 0.05, side, LIFT * 2)
			addDot(
				pale,
				polar(middle, reach * (if index == 1 then 0.915 else 0.86)),
				0.035 * reach / 1.6,
				side,
				LIFT * 2
			)
		end
		-- Menteşeye yakın uzun hücreler.
		local half = math.ceil(#veins / 2)
		for _, pair in { { veins[1], veins[half] }, { veins[half], veins[#veins] } } do
			addCell(bright, curve, pair[1], pair[2], 0.12, 0.44, 0, side, LIFT)
			addCell(pale, curve, pair[1], pair[2], 0.2, 0.36, 0.05, side, LIFT * 1.6)
		end
	end
	return {
		{ Name = "Frame", Color = DARK, Neon = false, Shape = close(frame) },
		{ Name = "Deep", Color = DEEP, Neon = true, Shape = close(deep) },
		{ Name = "Bright", Color = BRIGHT, Neon = true, Shape = close(bright) },
		{ Name = "Pale", Color = PALE, Neon = true, Shape = close(pale) },
	}
end

-- Eksen etrafında dönen yüzey; profile(0..1) yarıçap. long: eksen, a ve b: kesit yönleri.
local function lathe(profile: (number) -> number, long: Vector3, a: Vector3, b: Vector3): Shape
	local RINGS, SIDES = 14, 12
	local build = newBuilder()
	for r = 0, RINGS do
		local share = r / RINGS
		for s = 0, SIDES - 1 do
			local turn = 2 * math.pi * s / SIDES
			local out = a * math.cos(turn) + b * math.sin(turn)
			table.insert(build.Points, long * (share - 0.5) + out * math.max(profile(share), 0.002))
		end
	end
	for r = 0, RINGS - 1 do
		for s = 0, SIDES - 1 do
			local p, q = r * SIDES + s + 1, r * SIDES + (s + 1) % SIDES + 1
			table.insert(build.Triangles, { p, q, q + SIDES })
			table.insert(build.Triangles, { p, q + SIDES, p + SIDES })
		end
	end
	return close(build)
end

function ButterflyMesh.NeedleShape(): Shape
	return lathe(function(share)
		return 0.5 * math.min(share / 0.3, (1 - share) / 0.7, 1) ^ 0.85
	end, Vector3.zAxis, Vector3.xAxis, Vector3.yAxis)
end

function ButterflyMesh.DropShape(): Shape
	return lathe(function(share)
		return if share < 0.3 then 0.25 * math.sqrt(1 - (1 - share / 0.3) ^ 2) else 0.25 * ((1 - share) / 0.7) ^ 1.5
	end, Vector3.yAxis, Vector3.zAxis, Vector3.xAxis)
end

function ButterflyMesh.RingShape(): Shape
	local build = newBuilder()
	local SIDES = 56
	-- Kesiti ince bir üçgen: dışı keskin, içe doğru kalkık.
	local rows = { { 0.5, 0 }, { 0.465, 0.012 }, { 0.43, 0 }, { 0.465, -0.012 } }
	for _, row in rows do
		for s = 0, SIDES - 1 do
			local turn = 2 * math.pi * s / SIDES
			table.insert(build.Points, Vector3.new(math.cos(turn) * row[1], row[2], math.sin(turn) * row[1]))
		end
	end
	for r = 0, #rows - 1 do
		local below = (r + 1) % #rows
		for s = 0, SIDES - 1 do
			local after = (s + 1) % SIDES
			local p, q = r * SIDES + s + 1, r * SIDES + after + 1
			local u, v = below * SIDES + s + 1, below * SIDES + after + 1
			table.insert(build.Triangles, { p, u, v })
			table.insert(build.Triangles, { p, v, q })
		end
	end
	return close(build)
end

-- Bekler (açılışta ayrı thread'de çağrılır); kurulamazsa hata verir.
local function newPart(shape: Shape): MeshPart
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "EditableMesh belleği yetmedi")
	local ids = {}
	for k, point in shape.Points do
		ids[k] = mesh:AddVertex(point)
	end
	for _, triangle in shape.Triangles do
		mesh:AddTriangle(ids[triangle[1]], ids[triangle[2]], ids[triangle[3]])
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Size = shape.Size
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part
end

local function newWing(parts: { MeshPart }, layers: { Layer }, used: { string }): Model
	local model = Instance.new("Model")
	model.Name = "ButterflyWing"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CFrame = CFrame.identity
	ModelTemplate.QuietPart(root)
	root.Parent = model
	model.PrimaryPart = root
	for k, layer in layers do
		if table.find(used, layer.Name) then
			local part = parts[k]:Clone()
			part.Name = layer.Name
			part.Color = layer.Color
			part.Material = if layer.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.CFrame = CFrame.new(layer.Shape.Offset)
			part.Anchored = false
			part.Massless = true
			part.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
	end
	return model
end

function ButterflyMesh.Build(): Templates?
	local ok, result = pcall(function(): Templates
		local wings, small = {}, {}
		for index, side in { 1, -1 } do
			local layers = ButterflyMesh.WingLayers(side)
			local parts = {}
			for k, layer in layers do
				parts[k] = newPart(layer.Shape)
			end
			wings[index] = newWing(parts, layers, { "Frame", "Deep", "Bright", "Pale" })
			small[index] = newWing(parts, layers, { "Frame", "Bright" })
		end
		return {
			Wings = wings,
			SmallWings = small,
			Needle = newPart(ButterflyMesh.NeedleShape()),
			Drop = newPart(ButterflyMesh.DropShape()),
			Ring = newPart(ButterflyMesh.RingShape()),
		}
	end)
	if not ok then
		warn(`[ButterflyMesh] mesh kurulamadı, parçalı kanatlar kullanılıyor: {result}`)
		return nil
	end
	return result
end

return ButterflyMesh
