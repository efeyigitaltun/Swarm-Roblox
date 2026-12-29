--!strict
-- Soul görsellerinin pürüzsüz şekilleri (sadece istemci, açılışta bir kez): tüylü kanat (katman katman, sağ ve sol),
-- tek tüy, hilal, damla, halka, su birikintisi, alev dili, karga. Havuz ortaktır: Soul modülü Init'inde Reserve ile
-- kaç parça istediğini söyler, sonra Take / Give / Place kullanır; Init bütün Reserve'lerden sonra bir kez çağrılır. Şekiller burada hesaplanır ve EditableMesh ile MeshPart'a çevrilir (yüklenmiş asset gerekmez).
-- İstemcide aynı anda en fazla sekiz kadar boş EditableMesh açılabilir (lobi haritası da kullanır): her şekil kurulunca
-- sabit içeriğe çevrilir (bütçeden yer yemez) ve düzenlenebilir mesh silinir. Kurulamayan şekil (bellek, ya da Game Settings > Security'deki
-- mesh izni) yerine SoulVfxKit'in düz parçası verilir (karşılığı yoksa Take nil döner).
local AssetService = game:GetService("AssetService")

local ModelTemplate = require(script.Parent.ModelTemplate)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

export type Kind =
	"WingDark"
	| "WingMid"
	| "WingLight"
	| "WingGlow"
	| "Feather"
	| "FeatherGlow"
	| "Crescent"
	| "Drop"
	| "Ring"
	| "Puddle"
	| "Flame"
	| "CrowBody"
	| "CrowWing"
-- Köşeler kendi kutusunun ortasına göredir; Offset ortanın şeklin köküne göre yeridir.
export type Shape = { Points: { Vector3 }, Triangles: { { number } }, Offset: Vector3, Size: Vector3 }
type Template = { Part: MeshPart, Offset: Vector3, Size: Vector3 }
export type Shot = { Kind: Kind, Part: BasePart, Mesh: boolean, Left: boolean } -- havuzdan alınmış parça

-- Kanat: menteşe kökte, sağ kanat +X'e, baş +Y'ye, sırt +Z'ye. Tüylerin boyu yönüne göre: üstte uzun, ortada girintili,
-- altta ikinci bir dilim; siluet kelebek kanadına benzer. { derece, stud }
local REACH = {
	{ -86, 1.2 },
	{ -66, 2.1 },
	{ -48, 2.4 },
	{ -30, 2.05 },
	{ -12, 1.35 },
	{ 6, 1.75 },
	{ 28, 2.7 },
	{ 48, 3.1 },
	{ 66, 2.85 },
}
-- Tüy sıraları: katman, tüy sayısı, boy payı, genişlik (stud), kanat yüzeyinden yükseklik.
local ROWS: { { Kind: string, Count: number, Long: number, Wide: number, Lift: number } } = {
	{ Kind = "WingDark", Count = 15, Long = 1, Wide = 0.58, Lift = 0 },
	{ Kind = "WingMid", Count = 13, Long = 0.62, Wide = 0.46, Lift = 0.07 },
	{ Kind = "WingLight", Count = 13, Long = 0.36, Wide = 0.3, Lift = 0.12 },
	{ Kind = "WingLight", Count = 12, Long = 0.2, Wide = 0.24, Lift = 0.16 },
}

local MESH_TRIES, MESH_WAIT = 20, 0.5 -- deneme, sn

local SoulMesh = {}

local function close(points: { Vector3 }, triangles: { { number } }): Shape
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	local middle = (low + high) / 2
	for k, point in points do
		points[k] = point - middle
	end
	return { Points = points, Triangles = triangles, Offset = middle, Size = high - low }
end

-- Halka halka örülen yüzey: point(satır payı 0..1, açı) köşenin yeri. wrap: son satır ilkine bağlanır.
local function weave(rows: number, sides: number, wrap: boolean, point: (number, number) -> Vector3): Shape
	local points, triangles = {}, {}
	local last = if wrap then rows - 1 else rows
	for r = 0, last do
		for s = 0, sides - 1 do
			table.insert(points, point(r / rows, 2 * math.pi * s / sides))
		end
	end
	for r = 0, rows - 1 do
		local above = if wrap then (r + 1) % rows else r + 1
		for s = 0, sides - 1 do
			local after = (s + 1) % sides
			local p, q = r * sides + s + 1, r * sides + after + 1
			local u, v = above * sides + s + 1, above * sides + after + 1
			table.insert(triangles, { p, q, v })
			table.insert(triangles, { p, v, u })
		end
	end
	return close(points, triangles)
end

local function reachAt(angle: number): number
	local index = 1
	while index < #REACH - 1 and angle > REACH[index + 1][1] do
		index += 1
	end
	local low, high = REACH[index], REACH[index + 1]
	local share = math.clamp((angle - low[1]) / (high[1] - low[1]), 0, 1)
	share = share * share * (3 - 2 * share)
	return low[2] + (high[2] - low[2]) * share
end

-- Tüyün yarı genişliği: dibi dar, ucu yuvarlak.
local function vane(share: number): number
	return math.min(0.25 + share * 1.9, 1) * math.sqrt(math.max(1 - math.max((share - 0.68) / 0.32, 0) ^ 2, 0.0025))
end

-- Dibi base'de, uzunluğu along yönünde ince tüy; across: genişlik yönü, out: yüzeyin dışı. İki yüzü ayrı köşelidir.
local function addFeather(
	points: { Vector3 },
	triangles: { { number } },
	base: Vector3,
	along: Vector3,
	across: Vector3,
	out: Vector3,
	long: number,
	wide: number,
	flip: boolean,
	coarse: boolean?
)
	local ROWS_ALONG, HALF = if coarse then 4 else 9, if coarse then 1 else 2
	for face = 1, -1, -2 do
		local first = #points
		for r = 0, ROWS_ALONG do
			local share = r / ROWS_ALONG
			for c = -HALF, HALF do
				local s = c / HALF
				-- Ortası (sap) kabarık, bir kenarı yanındakinin üstüne kalkık; ucu hafif kıvrık.
				local rise = 0.035 * (1 - s * s) * face + 0.03 * s + 0.09 * share * share
				local bend = 0.07 * long * share * share
				table.insert(
					points,
					base + along * long * share + across * (s * vane(share) * wide / 2 - bend) + out * rise
				)
			end
		end
		local columns = 2 * HALF + 1
		for r = 0, ROWS_ALONG - 1 do
			for c = 1, columns - 1 do
				local p = first + r * columns + c
				local q, u = p + 1, p + columns
				local v = u + 1
				if (face > 0) == flip then
					table.insert(triangles, { p, q, v })
					table.insert(triangles, { p, v, u })
				else
					table.insert(triangles, { p, v, q })
					table.insert(triangles, { p, u, v })
				end
			end
		end
	end
end

-- Tüyün sapı: ince parlak çizgi, tüyün iki yüzünden de görünür.
local function addShaft(
	points: { Vector3 },
	triangles: { { number } },
	base: Vector3,
	along: Vector3,
	across: Vector3,
	out: Vector3,
	long: number,
	thick: number,
	flip: boolean
)
	local STEPS, first = 6, #points
	for r = 0, STEPS do
		local share = 0.12 + 0.8 * r / STEPS
		local slim = thick * (1 - 0.8 * r / STEPS)
		local at = base + along * long * share - across * (0.07 * long * share * share) + out * (0.09 * share * share)
		for _, corner in { across * slim, out * 0.046, -across * slim, -out * 0.046 } do
			table.insert(points, at + corner)
		end
	end
	for r = 0, STEPS - 1 do
		for s = 0, 3 do
			local p, q = first + r * 4 + s + 1, first + r * 4 + (s + 1) % 4 + 1
			local v, u = q + 4, p + 4
			table.insert(triangles, if flip then { p, v, q } else { p, q, v })
			table.insert(triangles, if flip then { p, u, v } else { p, v, u })
		end
	end
end

-- kind: katman, side: 1 sağ, -1 sol kanat.
function SoulMesh.WingShape(kind: string, side: number): Shape
	local points, triangles = {}, {}
	for index, row in ROWS do
		local glow = kind == "WingGlow" and index <= 2
		if row.Kind ~= kind and not glow then
			continue
		end
		for face = 1, (if index == 1 then 1 else -1), -2 do
			for k = 0, row.Count - 1 do
				local share = k / (row.Count - 1)
				local angle = -84 + 148 * share
				local turn = math.rad(angle)
				-- Dipler kolun üstünde: menteşeden yukarı-dışa giden kavis.
				local arm = Vector3.new(0.12 + 0.75 * share ^ 1.3, -0.35 + 1.45 * share, 0)
				local along = Vector3.new(math.cos(turn), math.sin(turn), 0)
				local across = Vector3.new(-along.Y, along.X, 0)
				-- Kanat dışa doğru hafifçe arkaya kavislenir.
				local lift = face * row.Lift + 0.014 * k - 0.1
				local base = Vector3.new(arm.X * side, arm.Y, lift + 0.12 * arm.X)
				along = Vector3.new(along.X * side, along.Y, 0.1).Unit
				across = Vector3.new(across.X * side, across.Y, 0)
				local long = reachAt(angle) * row.Long
				if glow then
					addShaft(points, triangles, base, along, across, Vector3.zAxis, long, 0.013, side < 0)
				else
					addFeather(points, triangles, base, along, across, Vector3.zAxis, long, row.Wide, side < 0)
				end
			end
		end
	end
	return close(points, triangles)
end

-- Tek tüy: dibi kökte, ucu +Y'de, boyu 1.
function SoulMesh.FeatherShape(): Shape
	local points, triangles = {}, {}
	addFeather(points, triangles, Vector3.zero, Vector3.yAxis, Vector3.xAxis, Vector3.zAxis, 1, 0.26, true)
	return close(points, triangles)
end

function SoulMesh.FeatherGlowShape(): Shape
	local points, triangles = {}, {}
	addShaft(points, triangles, Vector3.zero, Vector3.yAxis, Vector3.xAxis, Vector3.zAxis, 1, 0.018, true)
	return close(points, triangles)
end

-- XZ düzleminde hilal: dış yarıçapı 1, ortası -Z'de, uçları sivri.
function SoulMesh.CrescentShape(): Shape
	return weave(36, 4, false, function(share, turn)
		local around = (share - 0.5) * math.rad(170)
		local wide = 0.11 * math.max(math.sin(math.pi * share), 0.01) ^ 0.8
		local radius = 1 - wide + wide * math.cos(turn)
		return Vector3.new(math.sin(around) * radius, 0.2 * wide * math.sin(turn), -math.cos(around) * radius)
	end)
end

-- Sivri ucu +Y'de, boyu 1.
function SoulMesh.DropShape(): Shape
	return weave(14, 10, false, function(share, turn)
		local wide = if share < 0.3
			then 0.25 * math.sqrt(1 - (1 - share / 0.3) ^ 2)
			else 0.25 * ((1 - share) / 0.7) ^ 1.5
		wide = math.max(wide, 0.002)
		return Vector3.new(math.sin(turn) * wide, share - 0.5, math.cos(turn) * wide)
	end)
end

-- Alev dili: dibi kökte, kıvrılan sivri ucu +Y'de, boyu 1, dibi ~0.4 geniş.
function SoulMesh.FlameShape(): Shape
	return weave(18, 10, false, function(share, turn)
		local wide = math.max(0.21 * math.max(math.sin(math.pi * share ^ 0.55), 0) ^ 1.15, 0.002)
		-- Yukarı çıktıkça büyüyen S kıvrımı.
		local sway, lean = 0.2 * math.sin(share * 5.4) * share, 0.08 * math.sin(share * 4 + 1) * share
		return Vector3.new(math.sin(turn) * wide + sway, share, math.cos(turn) * wide * 0.75 + lean)
	end)
end

-- Karga: gagası -Z'de, kuyruğu +Z'de, boyu ~1.
function SoulMesh.CrowBodyShape(): Shape
	return weave(12, 8, false, function(share, turn)
		local wide: number
		if share < 0.16 then
			wide = 0.04 * share / 0.16 -- gaga
		elseif share < 0.34 then
			wide = 0.075 + 0.02 * math.sin((share - 0.16) / 0.18 * math.pi) -- baş
		elseif share < 0.75 then
			wide = 0.085 + 0.045 * math.sin((share - 0.34) / 0.41 * math.pi)
		else
			wide = 0.06 + 0.09 * (share - 0.75) / 0.25 -- yelpaze kuyruk
		end
		local flat = if share > 0.75 then 1 - 0.85 * (share - 0.75) / 0.25 else 1
		wide = math.max(wide, 0.002)
		return Vector3.new(math.cos(turn) * wide, math.sin(turn) * wide * flat, share - 0.5)
	end)
end

-- side: 1 sağ (+X), -1 sol; omuz kökte, uç telekleri parmak gibi ayrık, boyu ~0.9.
function SoulMesh.CrowWingShape(side: number): Shape
	local points, triangles = {}, {}
	for k = 0, 6 do
		local share = k / 6
		local turn = math.rad(-72 + 80 * share)
		local along = Vector3.new(math.cos(turn) * side, 0, -math.sin(turn))
		local across = Vector3.new(math.sin(turn) * side, 0, math.cos(turn))
		local base = Vector3.new((0.04 + 0.34 * share) * side, 0.004 * k, -0.06 - 0.05 * math.sin(share * math.pi))
		addFeather(points, triangles, base, along, across, Vector3.yAxis, 0.34 + 0.24 * share, 0.17, side > 0, true)
	end
	return close(points, triangles)
end

-- XZ düzleminde, çapı 1; dış kenarı keskin.
function SoulMesh.RingShape(): Shape
	return weave(56, 4, true, function(share, turn)
		local around = 2 * math.pi * share
		local radius = 0.465 + 0.035 * math.cos(turn)
		return Vector3.new(math.cos(around) * radius, 0.012 * math.sin(turn), math.sin(around) * radius)
	end)
end

-- Yerdeki sıvı: kenarı dalgalı, ortası hafif kabarık; çapı ~1.
function SoulMesh.PuddleShape(): Shape
	return weave(5, 40, false, function(share, turn)
		local edge = 0.42 + 0.05 * math.sin(turn * 3 + 0.6) + 0.035 * math.sin(turn * 5 + 2) + 0.02 * math.sin(turn * 9)
		local radius = edge * math.max(1 - share, 0.002)
		return Vector3.new(math.sin(turn) * radius, 0.05 * (1 - (1 - share) ^ 4), math.cos(turn) * radius)
	end)
end

-- Bekler: lobi haritası kurulurken bellek geçici olarak dolu olabilir.
local function newMesh(): EditableMesh
	for _ = 1, MESH_TRIES do
		local mesh = AssetService:CreateEditableMesh()
		if mesh then
			return mesh
		end
		task.wait(MESH_WAIT)
	end
	error("EditableMesh belleği yetmedi")
end

-- Düzenlenebilir mesh'in sabit içeriği; olmazsa az bellekli sabit boyutlu kopyası.
local function settle(mesh: EditableMesh): Content
	local editable = Content.fromObject(mesh)
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(editable)
	end)
	if ok and result == Enum.CreateContentResult.Success then
		return content
	end
	return Content.fromObject(AssetService:CreateEditableMeshAsync(editable, { FixedSize = true }))
end

-- Bekler (açılışta ayrı thread'de çağrılır); kurulamazsa hata verir.
local function newTemplate(shape: Shape): Template
	local mesh = newMesh()
	local ok, result = pcall(function(): Content
		local ids = {}
		for k, point in shape.Points do
			ids[k] = mesh:AddVertex(point)
		end
		for _, triangle in shape.Triangles do
			mesh:AddTriangle(ids[triangle[1]], ids[triangle[2]], ids[triangle[3]])
		end
		return settle(mesh)
	end)
	mesh:Destroy()
	if not ok then
		error(result)
	end
	local part = AssetService:CreateMeshPartAsync(result, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Size = shape.Size
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return { Part = part, Offset = shape.Offset, Size = shape.Size }
end

-- Ortak havuz ---------------------------------------------------------------------------------------
type Look = { Shape: () -> Shape, Left: (() -> Shape)? }

local function wing(kind: string): Look
	return {
		Shape = function()
			return SoulMesh.WingShape(kind, 1)
		end,
		Left = function()
			return SoulMesh.WingShape(kind, -1)
		end,
	}
end

local LOOKS: { [Kind]: Look } = {
	WingDark = wing("WingDark"),
	WingMid = wing("WingMid"),
	WingLight = wing("WingLight"),
	WingGlow = wing("WingGlow"),
	Feather = { Shape = SoulMesh.FeatherShape },
	FeatherGlow = { Shape = SoulMesh.FeatherGlowShape },
	Crescent = { Shape = SoulMesh.CrescentShape },
	Drop = { Shape = SoulMesh.DropShape },
	Ring = { Shape = SoulMesh.RingShape },
	Puddle = { Shape = SoulMesh.PuddleShape },
	Flame = { Shape = SoulMesh.FlameShape },
	CrowBody = { Shape = SoulMesh.CrowBodyShape },
	CrowWing = {
		Shape = function()
			return SoulMesh.CrowWingShape(1)
		end,
		Left = function()
			return SoulMesh.CrowWingShape(-1)
		end,
	},
}
local FALLBACK: { [Kind]: SoulVfxKit.Kind } =
	{ Feather = "Spike", Drop = "Spike", Flame = "Spike", Puddle = "Block", CrowBody = "Block" }

type Side = { Templates: { [Kind]: Template }, Free: { [Kind]: { BasePart } } }
local right: Side = { Templates = {}, Free = {} }
local left: Side = { Templates = {}, Free = {} }
local wanted: { [Kind]: number } = {}

-- Init'ten önce: kind'dan count parça daha (solu olanlardan her yana count).
function SoulMesh.Reserve(kind: Kind, count: number)
	wanted[kind] = (wanted[kind] or 0) + count
end

function SoulMesh.Take(kind: Kind, color: Color3, neon: boolean, isLeft: boolean?): Shot?
	local side = if isLeft then left else right
	if side.Templates[kind] then
		local part = table.remove(side.Free[kind])
		if part == nil then
			return nil
		end
		SoulVfxKit.Unpark(part)
		part.Color, part.Transparency = color, 0
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		return { Kind = kind, Part = part, Mesh = true, Left = isLeft == true }
	end
	local plain = FALLBACK[kind]
	local part = if plain then SoulVfxKit.Take(plain, color, neon) else nil
	return if part then { Kind = kind, Part = part, Mesh = false, Left = false } else nil
end

function SoulMesh.Give(shot: Shot?)
	if shot == nil then
		return
	elseif shot.Mesh then
		table.insert((if shot.Left then left else right).Free[shot.Kind], shot.Part)
		SoulVfxKit.Park(shot.Part)
	else
		SoulVfxKit.Give(FALLBACK[shot.Kind], shot.Part)
	end
end

function SoulMesh.GiveAll(list: { Shot })
	for _, shot in list do
		SoulMesh.Give(shot)
	end
	table.clear(list)
end

-- Şekli frame'in köküne oturtur; scale: birim şeklin eksen eksen katı.
function SoulMesh.Place(shot: Shot, frame: CFrame, scale: Vector3): CFrame
	local template = (if shot.Left then left else right).Templates[shot.Kind]
	if shot.Mesh and template then
		SoulVfxKit.Fit(shot.Part, template.Size * scale)
		return frame * CFrame.new(template.Offset * scale)
	end
	if shot.Kind == "Puddle" then
		SoulVfxKit.Fit(shot.Part, Vector3.new(scale.X * 0.7, 0.08, scale.Z * 0.7))
		return frame
	elseif shot.Kind == "CrowBody" then
		SoulVfxKit.Fit(shot.Part, Vector3.new(scale.X * 0.9, scale.Y * 0.1, scale.Z * 0.3))
		return frame
	end
	local size = Vector3.new(scale.X * 0.25, scale.Y, scale.Z * 0.25)
	SoulVfxKit.Fit(shot.Part, size)
	return SoulVfxKit.SpikeCFrame(frame.Position, frame.Rotation, size)
end

-- Dibi from'da, +Y'si along yönünde; yassı yüzü hint'e bakar.
function SoulMesh.Aim(from: Vector3, along: Vector3, hint: Vector3): CFrame
	local y = if along.Magnitude > 0.01 then along.Unit else Vector3.yAxis
	local flat = hint - y * hint:Dot(y)
	local z = if flat.Magnitude > 0.01 then flat.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(from, y:Cross(z), y, z)
end

local function build(side: Side, kind: Kind, shape: () -> Shape, parent: Instance, park: CFrame)
	local ok, result = pcall(function(): Template
		return newTemplate(shape())
	end)
	if not ok then
		warn(`[SoulMesh] {kind} kurulamadı, düz parça kullanılıyor: {result}`)
		return
	end
	local list = {} :: { BasePart }
	for _ = 1, wanted[kind] do
		local part = result.Part:Clone()
		part.Name = kind
		part.CFrame = park
		part.Parent = parent
		table.insert(list, part)
	end
	side.Free[kind] = list
	side.Templates[kind] = result
end

-- Mesh kurulumu bekler; o sırada açılış durmaz, gelen efektler düz parçayla çizilir.
function SoulMesh.Init(parent: Instance, park: CFrame)
	task.spawn(function()
		for kind in wanted do
			local look = LOOKS[kind]
			build(right, kind, look.Shape, parent, park)
			if look.Left then
				build(left, kind, look.Left, parent, park)
			end
		end
	end)
end

return SoulMesh
