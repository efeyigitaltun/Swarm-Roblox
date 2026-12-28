--!strict
-- Grand Shears / Blood Shears kesişi: oyuncunun yanlarında açılan dev makas ortaya kapanır, ışığı kesilen yarım dairenin
-- kenarını çizer. Sunucu her kesişte tek kayıt yollar (weapon_grand_shears, "ShearCut" / "BloodCut": yön ve yarıçap);
-- hareketin tamamı burada, vuruşu etkilemez. Parçalar ProjectileRenderer'ın havuzlarından gelir; makasın modeli yoksa
-- Handles false döner ve yer tutucu disk çizilir.
local ArrowCharge = require(script.Parent.ArrowCharge)

type Pool = ArrowCharge.Pool
type Keys = { { number } } -- { sn, değer, ... }
type Style = { Blades: string, Glow: string?, Sweep: string, Arc: string, Snip: string }
type Piece = { Pool: Pool, Root: BasePart, Draw: Draw, Side: number }
-- Parçanın makasa göre yeri ve boyu; nil = bu an görünmez.
type Draw = (age: number, side: number, scale: number) -> (CFrame?, Vector3?, number?)
type Cut = { Anchor: BasePart, Yaw: number, Scale: number, Start: number, Pieces: { Piece } }

local STYLES: { [string]: Style } = {
	ShearCut = { Blades = "ShearBlade", Sweep = "ShearSweep", Arc = "ShearArc", Snip = "ShearSnip" },
	BloodCut = { Blades = "BloodBlade", Glow = "BloodGlow", Sweep = "BloodSweep", Arc = "BloodArc", Snip = "BloodSnip" },
}
local MODEL_RADIUS = 9.6 -- stud; modellerin çizildiği vuruş yarıçapı
local BLADE_SIZE = 0.74 -- makas vuruş alanından küçüktür; alanı iz gösterir
local HEIGHT = -0.6 -- stud; oyuncunun gövdesine göre
local LIFE = 0.36 -- sn

-- Bıçağın açısı (derece) ve makasın boyu.
local OPEN: Keys = { { 0, 35 }, { 0.045, 78 }, { 0.12, 0 }, { 0.15, 2 }, { LIFE, 3 } }
local SIZE: Keys = { { 0, 0.4 }, { 0.045, 1 }, { 0.24, 1 }, { LIFE, 0.05 } }
-- Işıklar: { sn, boy çarpanı, saydamlık }; ilk ve son andan önce / sonra çizilmez.
local SWEEP: Keys = { { 0.065, 0.6, 0.3 }, { 0.115, 1, 0 }, { 0.165, 1, 0.2 }, { 0.245, 0.93, 1 } }
local ARC: Keys = { { 0.105, 0.9, 0.3 }, { 0.145, 1, 0 }, { 0.2, 1.02, 0 }, { 0.345, 1.04, 1 } }
local SNIP: Keys = { { 0.115, 0.3, 0 }, { 0.145, 1.1, 0 }, { 0.195, 1, 0 }, { 0.285, 0.03, 0 } }

local ShearCut = {}

local cuts: { Cut } = {}
local pools: { [string]: Pool } = {}
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

local function at(keys: Keys, age: number, column: number): number
	for k = 2, #keys do
		local b = keys[k]
		if age <= b[1] then
			local a = keys[k - 1]
			return a[column] + (b[column] - a[column]) * math.clamp((age - a[1]) / (b[1] - a[1]), 0, 1)
		end
	end
	return keys[#keys][column]
end

local function shown(keys: Keys, age: number): boolean
	return age >= keys[1][1] and age < keys[#keys][1]
end

-- side: 1 sağ, -1 sol bıçak
local function blade(age: number, side: number, scale: number): (CFrame?, Vector3?, number?)
	local turn = CFrame.Angles(0, -side * math.rad(at(OPEN, age, 2)), 0)
	return turn, Vector3.one * (scale * BLADE_SIZE * at(SIZE, age, 2)), 0
end

local function sweep(age: number, side: number, scale: number): (CFrame?, Vector3?, number?)
	if not shown(SWEEP, age) then
		return nil, nil, nil
	end
	local turn = CFrame.Angles(0, -side * math.rad(at(OPEN, age, 2)), 0)
	return turn, Vector3.one * (scale * at(SWEEP, age, 2)), at(SWEEP, age, 3)
end

local function arc(age: number, _side: number, scale: number): (CFrame?, Vector3?, number?)
	if not shown(ARC, age) then
		return nil, nil, nil
	end
	return CFrame.identity, Vector3.one * (scale * at(ARC, age, 2)), at(ARC, age, 3)
end

local function snip(age: number, _side: number, scale: number): (CFrame?, Vector3?, number?)
	if not shown(SNIP, age) then
		return nil, nil, nil
	end
	local size = scale * BLADE_SIZE
	return CFrame.new(0, 0.3, -5.2 * size), Vector3.one * (size * at(SNIP, age, 2)), 0
end

function ShearCut.Init(
	effectPool: (string) -> Pool,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for _, style in STYLES do
		for _, name in { style.Blades, style.Glow, style.Sweep } do
			pools[`{name}R`], pools[`{name}L`] = effectPool(`{name}R`), effectPool(`{name}L`)
		end
		pools[style.Arc], pools[style.Snip] = effectPool(style.Arc), effectPool(style.Snip)
	end
end

function ShearCut.Handles(name: string): boolean
	local style = STYLES[name]
	return style ~= nil and not pools[`{style.Blades}R`].Placeholder
end

local function add(cut: Cut, name: string, draw: Draw, side: number)
	local pool = pools[name]
	if pool.Placeholder or pool.FreeCount == 0 then
		return
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1
	table.insert(cut.Pieces, { Pool = pool, Root = root, Draw = draw, Side = side })
end

-- Sunucudan gelen kesiş. radius: kesilen yarım dairenin yarıçapı.
function ShearCut.Start(now: number, name: string, anchor: BasePart, yaw: number, radius: number)
	local style = STYLES[name]
	local cut: Cut = { Anchor = anchor, Yaw = yaw, Scale = radius / MODEL_RADIUS, Start = now, Pieces = {} }
	for side = -1, 1, 2 do
		local suffix = if side > 0 then "R" else "L"
		add(cut, style.Blades .. suffix, blade, side)
		if style.Glow then
			add(cut, style.Glow .. suffix, blade, side)
		end
		add(cut, style.Sweep .. suffix, sweep, side)
	end
	add(cut, style.Arc, arc, 0)
	add(cut, style.Snip, snip, 0)
	table.insert(cuts, cut)
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function ShearCut.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	for index = #cuts, 1, -1 do
		local cut = cuts[index]
		local age = now - cut.Start
		if age >= LIFE or cut.Anchor.Parent == nil then
			for _, piece in cut.Pieces do
				piece.Root.Transparency = 0
				giveBack(piece.Pool, piece.Root)
			end
			cuts[index] = cuts[#cuts]
			cuts[#cuts] = nil
			continue
		end
		local center = CFrame.new(cut.Anchor.Position + Vector3.new(0, HEIGHT, 0)) * CFrame.Angles(0, cut.Yaw, 0)
		for _, piece in cut.Pieces do
			local place, size, fade = piece.Draw(age, piece.Side, cut.Scale)
			n += 1
			parts[n] = piece.Root
			if place and size then
				if piece.Root.Transparency ~= fade then
					piece.Root.Transparency = fade or 0
				end
				cframes[n] = center * place * fitModel(piece.Pool, piece.Root, CFrame.identity, size)
			else
				cframes[n] = park
			end
		end
	end
	return n
end

return ShearCut
