--!strict
-- Spear of Heaven / Last Chance: ProjectileRenderer'ın döndürdüğü mızrağın yanındaki parçalar. Zincir oyuncudan kabzaya
-- uzanır (yarıçap değişince uzar / kısalır), iz mızrağın geçtiği yayı çizer, ışıyan işaretler bıçağın üstünde durur.
-- Modeli olmayan parça çizilmez.
local ArrowCharge = require(script.Parent.ArrowCharge)

type Pool = ArrowCharge.Pool
export type Extra = { Pool: Pool, Root: BasePart, Kind: string }

local PARTS: { [string]: { [string]: string } } = {
	HeavenSpear = { Chain = "HeavenChain", Trail = "HeavenTrail" },
	ChanceSpear = { Chain = "ChanceChain", Trail = "ChanceTrail", Glow = "ChanceGlow" },
}
local CHAIN_LENGTH = 5 -- stud; zincir modelinin boyu
local TRAIL_RADIUS = 10 -- stud; iz modelinin çizildiği yarıçap
local SPEAR_BACK = 4.05 -- stud; mızrağın yörünge noktasından kabza halkasına
local TIP = 1 -- stud; yörünge noktasından mızrağın ucuna
local HAND = 0.5 -- stud; zincirin başladığı yer, oyuncunun ortasından

local ChainSpear = {}

local pools: { [string]: Pool } = {}
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

function ChainSpear.Init(
	effectPool: (string) -> Pool,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for _, parts in PARTS do
		for _, name in parts do
			pools[name] = effectPool(name)
		end
	end
end

-- Mızrak halkası kurulurken parçalarını alır.
function ChainSpear.Take(name: string): { Extra }
	local extras: { Extra } = {}
	for kind, partName in PARTS[name] or {} do
		local pool = pools[partName]
		if not pool.Placeholder and pool.FreeCount > 0 then
			local root = pool.Free[pool.FreeCount]
			pool.Free[pool.FreeCount] = nil
			pool.FreeCount -= 1
			table.insert(extras, { Pool = pool, Root = root, Kind = kind })
		end
	end
	return extras
end

function ChainSpear.Release(extras: { Extra })
	for _, extra in extras do
		giveBack(extra.Pool, extra.Root)
	end
	table.clear(extras)
end

-- center: oyuncunun yeri (mızrağın yüksekliğinde), out: mızrağın yönü, radius: yörünge yarıçapı.
function ChainSpear.Render(
	extras: { Extra },
	center: Vector3,
	out: Vector3,
	radius: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number
): number
	local frame = CFrame.lookAlong(center, out)
	for _, extra in extras do
		local scale, back = Vector3.one, -radius
		if extra.Kind == "Chain" then
			back = SPEAR_BACK - radius
			scale = Vector3.new(1, 1, math.max(radius - SPEAR_BACK - HAND, 0.3) / CHAIN_LENGTH)
		elseif extra.Kind == "Trail" then
			local share = (radius + TIP) / TRAIL_RADIUS
			scale, back = Vector3.new(share, 1, share), 0
		end
		n += 1
		parts[n] = extra.Root
		cframes[n] = frame * CFrame.new(0, 0, back) * fitModel(extra.Pool, extra.Root, CFrame.identity, scale)
	end
	return n
end

return ChainSpear
