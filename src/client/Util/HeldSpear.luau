--!strict
-- Longinus / Divine Rupture mızrağı atılmadığı sürece oyuncunun solunda dik durup süzülür (sağ taraf Enuma'nındır, Util/RecoilWeapon);
-- atıştan hemen önce hedefe yatıp geri çekilir, önünde halka toplanır; ucu önde dönen mızrak yerinde dikilir. Sunucu durumu yollar
-- (weapon_longinus, "LonginusHeld" / "RuptureHeld"; yarıçap = durum: IDLE, READY, GONE), uçan mızrak ayrı mermidir ve
-- buradaki yerinden çıkar (Muzzle). Parçalar ProjectileRenderer'ın havuzlarından gelir; modeli yoksa çizilmez.
local ArrowCharge = require(script.Parent.ArrowCharge)

type Pool = ArrowCharge.Pool
type Style = { Shot: string, Ring: string }
type Held = {
	Name: string,
	Anchor: BasePart,
	Root: BasePart?,
	Ring: BasePart?,
	Born: number, -- yerine oturmaya başladığı an
	Ready: number?, -- geri çekilmeye başladığı an
	Goal: number, -- READY: hedefin yönü
	Yaw: number, -- ucunun baktığı yön
	Stand: number, -- durduğu yer: oyuncunun baktığı yöne göre
	Seen: number,
	Last: number,
	Gone: number?, -- atıldığı an; merminin çıkış yeri için kısa süre durur
}

local STYLES: { [string]: Style } = {
	LonginusHeld = { Shot = "Longinus", Ring = "SpearRing" },
	RuptureHeld = { Shot = "DivineRupture", Ring = "SpearRingGold" },
}
local READY, GONE = 2, 0 -- sunucudaki durumlar; 1 = bekliyor
local SIDE, HEIGHT = -2.7, 1.35 -- stud; oyuncunun gövdesinden sağa (eksi: sola) ve yukarı
local SIZE, CATCH_SIZE, READY_SIZE = 0.62, 1, 0.78 -- boy çarpanı: beklerken, dönüp gelirken, atılırken
local CATCH = 0.24 -- sn; döndükten sonra dikilme süresi
local WINDUP, PULL, WINDUP_ROLL = 0.3, 2.6, 5 -- sn, stud, rad
local LEVEL = 0.67 -- geri çekilmenin bu payında dik duruştan yataya iner
local BOB, BOB_SPEED, ROLL_SPEED = 0.16, 4.2, 0.8 -- stud, rad/sn, rad/sn
local TURN_SPEED = 14 -- 1/sn; yönüne dönüş
local NOSE = 6 -- stud; modelin ortasından ucuna
local RING_FROM, RING_TO = 0.95, 0.35 -- halkanın boy çarpanı
local TIMEOUT = 1.2 -- sn; sunucu yenilemezse kalkar
local MUZZLE_TIME, MUZZLE_RANGE = 0.3, 8 -- sn, stud; mermi bu mızraktan mı çıkıyor

local HeldSpear = {}

local spears: { [string]: Held } = {}
local pools: { [string]: Pool } = {}
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

function HeldSpear.Init(
	effectPool: (string) -> Pool,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for name, style in STYLES do
		pools[name], pools[style.Ring] = effectPool(name), effectPool(style.Ring)
	end
end

function HeldSpear.Handles(name: string): boolean
	return STYLES[name] ~= nil
end

local function take(name: string): BasePart?
	local pool = pools[name]
	if pool.Placeholder or pool.FreeCount == 0 then
		return nil
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1
	return root
end

local function release(spear: Held)
	if spear.Root then
		giveBack(pools[spear.Name], spear.Root)
	end
	if spear.Ring then
		giveBack(pools[STYLES[spear.Name].Ring], spear.Ring)
	end
	spear.Root, spear.Ring, spear.Ready = nil, nil, nil
end

local function facing(anchor: BasePart): number
	local look = anchor.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Sunucudan gelen durum.
function HeldSpear.Update(now: number, name: string, userId: number, anchor: BasePart, yaw: number, state: number)
	local key = `{userId}:{name}`
	local spear = spears[key]
	if state == GONE then
		if spear and spear.Gone == nil then
			release(spear)
			spear.Gone = now
		end
		return
	end
	if spear == nil or spear.Gone then
		local root = take(name)
		if root == nil then
			return
		end
		spear = {
			Name = name,
			Anchor = anchor,
			Root = root,
			Ring = nil,
			Born = now,
			Ready = nil,
			Goal = yaw,
			Yaw = yaw, -- dönen mızrağın geldiği yer
			Stand = facing(anchor),
			Seen = now,
			Last = now,
			Gone = nil,
		}
		spears[key] = spear
	end
	spear.Anchor, spear.Seen = anchor, now
	if state == READY then
		spear.Goal = yaw
		if spear.Ready == nil then
			spear.Ready, spear.Ring = now, take(STYLES[name].Ring)
		end
	elseif spear.Ready then
		-- Hedef kaçtı: beklemeye döner.
		spear.Ready = nil
		if spear.Ring then
			giveBack(pools[STYLES[name].Ring], spear.Ring)
			spear.Ring = nil
		end
	end
end

local function follow(from: number, to: number, share: number): number
	return from + ((to - from + math.pi) % (2 * math.pi) - math.pi) * share
end

-- Durduğu yer: oyuncunun solu.
local function place(spear: Held, height: number): Vector3
	local turned = CFrame.Angles(0, spear.Stand, 0) * Vector3.new(SIDE, height, 0)
	return spear.Anchor.Position + turned
end

-- Merminin çizileceği başlangıç yeri; bu mızraktan çıkmıyorsa (ek mızrak, model yok) nil.
function HeldSpear.Muzzle(now: number, shot: string, x: number, z: number): Vector3?
	for key, spear in spears do
		if STYLES[spear.Name].Shot ~= shot then
			continue
		end
		local p = spear.Anchor.Position
		local near = math.abs(p.X - x) < MUZZLE_RANGE and math.abs(p.Z - z) < MUZZLE_RANGE
		if near and (spear.Gone == nil or now - spear.Gone < MUZZLE_TIME) then
			local at = place(spear, HEIGHT)
			release(spear)
			spears[key] = nil
			return at
		end
	end
	return nil
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner.
function HeldSpear.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	for key, spear in spears do
		local root = spear.Root
		if root == nil or now - spear.Seen > TIMEOUT or spear.Anchor.Parent == nil then
			if spear.Gone == nil or now - spear.Gone > MUZZLE_TIME then
				release(spear)
				spears[key] = nil
			end
			continue
		end
		local ready = spear.Ready
		local front = facing(spear.Anchor)
		local share = math.min(TURN_SPEED * (now - spear.Last), 1)
		spear.Stand = follow(spear.Stand, front, share)
		spear.Yaw = follow(spear.Yaw, if ready then spear.Goal else front, share)
		spear.Last = now

		local age = now - spear.Born
		local caught = smooth(age / CATCH)
		local wind = if ready then smooth((now - ready) / WINDUP) else 0
		local upright = if ready then 1 - smooth((now - ready) / (WINDUP * LEVEL)) else 1
		local size = SIZE + (CATCH_SIZE - SIZE) * (1 - caught) + (READY_SIZE - SIZE) * wind
		local spot = CFrame.new(place(spear, HEIGHT * caught + BOB * math.sin(age * BOB_SPEED)))
			* CFrame.Angles(0, spear.Yaw, 0)
			* CFrame.new(0, 0, PULL * wind)
		n += 1
		parts[n] = root
		cframes[n] = spot
			* CFrame.Angles(math.pi / 2 * (upright + 1 - caught), 0, 0)
			* fitModel(
				pools[spear.Name],
				root,
				CFrame.Angles(0, 0, age * ROLL_SPEED + wind * WINDUP_ROLL),
				Vector3.one * size
			)
		local ring = spear.Ring
		if ring then
			local ringPool = pools[STYLES[spear.Name].Ring]
			local wide = RING_FROM + (RING_TO - RING_FROM) * wind
			n += 1
			parts[n] = ring
			cframes[n] = spot
				* CFrame.new(0, -ringPool.Lift, -NOSE * size)
				* fitModel(ringPool, ring, CFrame.identity, Vector3.new(wide, wide, 1))
		end
	end
	return n
end

return HeldSpear
