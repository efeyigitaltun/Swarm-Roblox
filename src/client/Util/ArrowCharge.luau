--!strict
-- Okun atıştan önceki şarjı (Quincy / Echo Arrow): ok oyuncunun yanında belirip büyür, ucunda ışık toplanır,
-- atıştan hemen önce geri çekilir. Sunucu şarj sürerken kaydı yeniler (yön + ok sayısı), atınca 0 yollar
-- (server/Weapons/_ArrowCharge). Mermi modeli buradan çıkıp sunucudaki yoluna süzülür (Muzzle).
-- Parçalar ProjectileRenderer'ın havuzlarından gelir; modeli olmayan şarj çizilmez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type Pool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame,
	Placeholder: boolean,
	Size: Vector3,
	Radius: number?,
	Color: Color3,
	Lift: number,
}

type Charge = {
	Name: string,
	Anchor: BasePart,
	Arrows: { BasePart },
	Glows: { BasePart },
	Sparks: { BasePart },
	Born: number,
	Seen: number,
	Fired: number?, -- atıldığı an; parçalar kalkmıştır, kayıt sadece merminin çıkış yeri için kısa süre durur
	Taken: number, -- bu atışta çıkan mermi sayısı
	Yaw: number,
	Goal: number,
	Last: number,
}

type Style = { Shot: string, Glow: string, SparkColor: Color3 }

local STYLES: { [string]: Style } = {
	QuincyDraw = { Shot = "QuincyArrow", Glow = "LightCharge", SparkColor = Color3.fromRGB(130, 235, 255) },
	EchoDraw = { Shot = "EchoArrow", Glow = "EchoCharge", SparkColor = Color3.fromRGB(190, 140, 255) },
}

-- Okların yeri (stud): oyuncunun sağı, solu, sonra bir üst sıra. Fazla ok aynı yerlerden çıkar.
local SLOTS =
	{ Vector3.new(2.5, 0.6, 0.6), Vector3.new(-2.5, 0.6, 0.6), Vector3.new(3, 2.4, 0.6), Vector3.new(-3, 2.4, 0.6) }
local HALF_LENGTH = 2.62 -- stud; ok modelinin yarı boyu (kuyruğu yerinde durur, ucu uzar)
local GLOW_FORWARD = 1.28 -- stud; ışığın ok ortasından uca uzaklığı
local START_SIZE = 0.25
local PULL_TIME, PULL_BACK = 0.18, 0.7
local ARROW_SPIN, GLOW_SPIN, TURN_SPEED = 2.2, 3, 10 -- rad/sn, rad/sn, 1/sn
local TIMEOUT = 0.5 -- sn; yenilenmeyen şarj kalkar
local MUZZLE_TIME, MUZZLE_RANGE = 0.3, 8 -- sn, stud
local SPARKS, SPARK_POOL, SPARK_RANGE, SPARK_SPEED = 8, 48, 1.9, 1.6
local GOLDEN = math.pi * (3 - math.sqrt(5))

local ArrowCharge = {}

local charges: { [string]: Charge } = {}
local arrowPools: { [string]: Pool } = {}
local glowPools: { [string]: Pool } = {}
local sparkPool: Pool
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

-- Kıvılcımın oka göre çıkış yönü (küre üstünde eşit dağılım).
local sparkWays: { Vector3 } = table.create(SPARKS)
for k = 1, SPARKS do
	local y = 1 - 2 * (k - 0.5) / SPARKS
	local flat = math.sqrt(1 - y * y)
	sparkWays[k] = Vector3.new(math.cos(k * GOLDEN) * flat, y, math.sin(k * GOLDEN) * flat)
end

local function take(pool: Pool): BasePart?
	if pool.FreeCount == 0 then
		return nil
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1
	return root
end

local function returnAll(pool: Pool, list: { BasePart })
	for k = #list, 1, -1 do
		giveBack(pool, list[k])
		list[k] = nil
	end
end

local function hide(charge: Charge)
	returnAll(arrowPools[charge.Name], charge.Arrows)
	returnAll(glowPools[charge.Name], charge.Glows)
	returnAll(sparkPool, charge.Sparks)
end

-- effectPool: efekt adından havuz. sparks: boş kıvılcım parçaları (park edilmiş).
function ArrowCharge.Init(
	effectPool: (string) -> Pool,
	makeSpark: () -> BasePart,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for name, style in STYLES do
		arrowPools[name], glowPools[name] = effectPool(name), effectPool(style.Glow)
	end
	sparkPool = {
		Free = table.create(SPARK_POOL),
		FreeCount = SPARK_POOL,
		Offset = CFrame.identity,
		Placeholder = false,
		Size = Vector3.one,
		Radius = nil,
		Color = Color3.new(1, 1, 1),
		Lift = 0,
	}
	for k = 1, SPARK_POOL do
		sparkPool.Free[k] = makeSpark()
	end
end

function ArrowCharge.Handles(name: string): boolean
	return STYLES[name] ~= nil
end

-- Sunucudan gelen kayıt. count: atılacak ok sayısı; 0 = atıldı.
function ArrowCharge.Update(now: number, name: string, userId: number, anchor: BasePart, yaw: number, count: number)
	local pool = arrowPools[name]
	if pool.Placeholder then
		return
	end
	local key = `{userId}:{name}`
	local charge = charges[key]
	if count <= 0 then
		if charge and charge.Fired == nil then
			charge.Fired = now
			hide(charge)
		end
		return
	end
	if charge == nil then
		local created: Charge = {
			Name = name,
			Anchor = anchor,
			Arrows = {},
			Glows = {},
			Sparks = {},
			Born = now,
			Seen = now,
			Fired = nil,
			Taken = 0,
			Yaw = yaw,
			Goal = yaw,
			Last = now,
		}
		charge = created
		charges[key] = created
	elseif charge.Fired then
		charge.Fired, charge.Taken, charge.Born, charge.Yaw, charge.Last = nil, 0, now, yaw, now
	end
	charge.Anchor, charge.Goal, charge.Seen = anchor, yaw, now
	local glows = glowPools[name]
	for _ = #charge.Arrows + 1, math.min(count, #SLOTS) do
		local arrow = take(pool)
		if arrow == nil then
			break
		end
		table.insert(charge.Arrows, arrow)
		local glow = if glows.Placeholder then nil else take(glows)
		if glow then
			table.insert(charge.Glows, glow)
		end
	end
	if #charge.Sparks == 0 then
		for _ = 1, SPARKS do
			local spark = take(sparkPool)
			if spark == nil then
				break
			end
			spark.Color = STYLES[name].SparkColor
			table.insert(charge.Sparks, spark)
		end
	end
end

-- Okun ortası; grow 0..1 büyüme, pull 0..1 geri çekilme.
local function arrowCFrame(charge: Charge, slot: number, size: number, pull: number, bob: number): CFrame
	local at = SLOTS[slot]
	return CFrame.new(charge.Anchor.Position)
		* CFrame.Angles(0, charge.Yaw, 0)
		* CFrame.new(at.X, at.Y + bob, at.Z + PULL_BACK * pull - HALF_LENGTH * size)
end

-- Şarjdan çıkan merminin görsel başlangıcı; (x, z) sunucunun mermiyi çıkardığı yer. Şarj yoksa nil.
function ArrowCharge.Muzzle(now: number, shot: string, x: number, z: number): Vector3?
	local best: Charge? = nil
	local bestDistance = MUZZLE_RANGE
	for _, charge in charges do
		if STYLES[charge.Name].Shot == shot and (charge.Fired == nil or now - charge.Fired < MUZZLE_TIME) then
			local p = charge.Anchor.Position
			local distance = math.sqrt((p.X - x) ^ 2 + (p.Z - z) ^ 2)
			if distance < bestDistance then
				best, bestDistance = charge, distance
			end
		end
	end
	if best == nil then
		return nil
	end
	best.Taken += 1
	return arrowCFrame(best, (best.Taken - 1) % #SLOTS + 1, 1, 1, 0).Position
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner.
function ArrowCharge.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	for key, charge in charges do
		local fired = charge.Fired
		if fired then
			if now - fired >= MUZZLE_TIME then
				charges[key] = nil
			end
			continue
		end
		if now - charge.Seen > TIMEOUT or charge.Anchor.Parent == nil then
			hide(charge)
			charges[key] = nil
			continue
		end
		local turn = (charge.Goal - charge.Yaw + math.pi) % (2 * math.pi) - math.pi
		charge.Yaw += turn * math.min(TURN_SPEED * (now - charge.Last), 1)
		charge.Last = now

		local total = Config.Visuals.ArrowChargeTime
		local age = now - charge.Born
		local grow = math.clamp(age / total, 0, 1)
		local size = START_SIZE + (1 - START_SIZE) * (1 - (1 - grow) ^ 2)
		local pull = math.clamp((age - total + PULL_TIME) / PULL_TIME, 0, 1)
		local glowSize = (0.35 + 0.55 * grow) * (1 + 0.14 * math.sin(age * 16)) + 0.35 * pull
		for k, arrow in charge.Arrows do
			local at = arrowCFrame(charge, k, size, pull, 0.12 * math.sin(age * 3 + k))
			n += 1
			parts[n] = arrow
			cframes[n] = at
				* fitModel(arrowPools[charge.Name], arrow, CFrame.Angles(0, 0, age * ARROW_SPIN), Vector3.one * size)
			local tip = at * CFrame.new(0, 0, -GLOW_FORWARD * size)
			local glow = charge.Glows[k]
			if glow then
				n += 1
				parts[n] = glow
				cframes[n] = tip
					* fitModel(
						glowPools[charge.Name],
						glow,
						CFrame.Angles(0, 0, age * GLOW_SPIN),
						Vector3.one * glowSize
					)
			end
			if k == 1 then
				for s, spark in charge.Sparks do
					local phase = (age * SPARK_SPEED + s / SPARKS) % 1
					n += 1
					parts[n] = spark
					cframes[n] = tip * CFrame.new(sparkWays[s] * (SPARK_RANGE * (1 - phase)))
				end
			end
		end
	end
	return n
end

return ArrowCharge
