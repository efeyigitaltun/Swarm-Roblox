--!strict
-- Hareketli efektlerin ek katmanları (sadece görsel): Aqua Splash ve Tsunami'nin yuvarlanan köpüğü, sırttan akan köpüğü ve damlaları,
-- Desert Storm'un ters dönen dış hortumu ve kum halkası. ProjectileRenderer ana modelle birlikte alır, çizer ve bırakır.
-- Modeli olmayan katman çizilmez. Boy ana efektin yarıçapıyla büyür.
local ArrowCharge = require(script.Parent.ArrowCharge)

type Pool = ArrowCharge.Pool
type Spec = {
	Model: string,
	At: Vector3?, -- modelin yeri (ana efektin ölçeğinde)
	Size: Vector3?, -- boy çarpanı
	Roll: number?, -- rad/sn; yan eksende (öne yuvarlanma)
	Spin: number?, -- rad/sn; dikey eksende
	Flow: Vector3?, -- her turda bu kadar kayar, başta ve sonda saydamlaşır
	Toss: number?, -- stud; her turda bu kadar fırlayıp düşer
	Time: number?, -- sn; bir tur
	Phase: number?, -- turun başlangıcı (0-1); iki kopya yarım tur arayla kesintisiz görünür
	Color: Color3?,
}
export type Layer = { Pool: Pool, Root: BasePart, Spec: Spec }
export type Trail = { Model: string, Every: number, Back: number } -- yolda Every studda bir, Back stud geride bırakılan efekt

local FLOW = Vector3.new(0, 1.5, -1.5)
local AQUA_FLOW = Vector3.new(0, 0.9, -0.75)
local LAYERS: { [string]: { Spec } } = {
	AquaWave = {
		{ Model = "AquaRoll", At = Vector3.new(0, 0.62, -2), Roll = -8 },
		{ Model = "AquaFoam", Flow = AQUA_FLOW, Time = 0.5 },
		{ Model = "AquaFoam", Flow = AQUA_FLOW, Time = 0.5, Phase = 0.5 },
		{ Model = "AquaSpray", Toss = 1, Time = 0.45 },
		{ Model = "AquaSpray", Toss = 1, Time = 0.45, Phase = 0.5 },
	},
	TsunamiWave = {
		{ Model = "TsunamiRoll", At = Vector3.new(0, 1.04, -3.86), Roll = -6 },
		{ Model = "TsunamiFoam", Flow = FLOW, Time = 0.7 },
		{ Model = "TsunamiFoam", Flow = FLOW, Time = 0.7, Phase = 0.5 },
		{ Model = "TsunamiSpray", Toss = 1.8, Time = 0.6 },
		{ Model = "TsunamiSpray", Toss = 1.8, Time = 0.6, Phase = 0.5 },
	},
	DesertStorm = {
		{ Model = "SandTornado", Spin = 6, Size = Vector3.new(1, 0.55, 1), Color = Color3.new(0.72, 0.4, 0.3) },
		{ Model = "DesertDust", Spin = -5 },
	},
}
local TRAILS: { [string]: Trail } = {
	AquaWave = { Model = "AquaWake", Every = 3.2, Back = 2.8 },
	TsunamiWave = { Model = "TsunamiWake", Every = 5, Back = 6 },
}

local EffectLayers = {}

local pools: { [string]: Pool } = {}
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

function EffectLayers.Init(
	effectPool: (string) -> Pool,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for _, specs in LAYERS do
		for _, spec in specs do
			pools[spec.Model] = effectPool(spec.Model)
		end
	end
end

function EffectLayers.Trail(name: string): Trail?
	return TRAILS[name]
end

function EffectLayers.Take(name: string): { Layer }?
	local specs = LAYERS[name]
	if specs == nil then
		return nil
	end
	local layers: { Layer } = {}
	for _, spec in specs do
		local pool = pools[spec.Model]
		if not pool.Placeholder and pool.FreeCount > 0 then
			local root = pool.Free[pool.FreeCount]
			pool.Free[pool.FreeCount] = nil
			pool.FreeCount -= 1
			if spec.Color then
				root.Color = spec.Color
			end
			table.insert(layers, { Pool = pool, Root = root, Spec = spec })
		end
	end
	return layers
end

function EffectLayers.Release(layers: { Layer })
	for _, layer in layers do
		if layer.Spec.Color then
			layer.Root.Color = layer.Pool.Color
		end
		if layer.Spec.Flow or layer.Spec.Toss then
			layer.Root.Transparency = 0
		end
		giveBack(layer.Pool, layer.Root)
	end
end

-- frame: ana efektin yeri ve yönü, radius: yarıçapı, wide / tall: hareketin en ve yükseklik çarpanı.
function EffectLayers.Render(
	layers: { Layer },
	frame: CFrame,
	radius: number,
	wide: number,
	tall: number,
	age: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number
): number
	for _, layer in layers do
		local spec, pool = layer.Spec, layer.Pool
		local base = radius / (pool.Radius or radius)
		local grow = Vector3.new(wide, tall, wide) * base
		local offset = (spec.At or Vector3.zero) * grow
		local turn = CFrame.Angles((spec.Roll or 0) * age, (spec.Spin or 0) * age, 0)
		local size = grow * (spec.Size or Vector3.one)
		local time = spec.Time
		if time then
			local share = (age / time + (spec.Phase or 0)) % 1
			local flow, toss = spec.Flow, spec.Toss
			if flow then
				offset += flow * (share - 0.5) * grow
				layer.Root.Transparency = 1 - math.min(1, 4 * share, 4 * (1 - share))
			elseif toss then
				offset += Vector3.new(0, toss * (4 * share * (1 - share) - 0.6), -0.8 * share) * grow
				layer.Root.Transparency = 1 - math.min(1, 6 * share, 2.5 * (1 - share))
			end
		end
		n += 1
		parts[n] = layer.Root
		cframes[n] = frame * CFrame.new(offset) * fitModel(pool, layer.Root, turn, size)
	end
	return n
end

return EffectLayers
