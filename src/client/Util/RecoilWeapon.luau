--!strict
-- Oyuncunun yanında havada duran, atınca geri tepen silah (Enuma / Elish). Sunucu her atışta hedefin yönüyle bir kayıt
-- yollar (weapon_enuma, "EnumaWeapon" / "ElishWeapon"); hareketin tamamı burada çizilir, vuruşu etkilemez.
-- Parçalar ProjectileRenderer'ın havuzlarından gelir; modeli yoksa hiçbir şey çizilmez.
local ArrowCharge = require(script.Parent.ArrowCharge)

type Pool = ArrowCharge.Pool
-- { sn, ileri (stud), burun yukarı (rad), kendi ekseninde dönüş (tur) }
type Kick = { { number } }
type Held = {
	Name: string,
	Anchor: BasePart,
	Root: BasePart,
	Born: number,
	Fired: number,
	Pace: number, -- 1 = normal; hızlı atışta hareket kısalır
	Yaw: number,
	Goal: number,
	Last: number,
}

-- Enuma saplanıp geri savrulur; Elish yerinde ateşler, tepmesi daha serttir.
local KICKS: { [string]: Kick } = {
	EnumaWeapon = {
		{ 0, -1.6, 0, 0 },
		{ 0.05, 5.2, 0, 0.42 },
		{ 0.1, 5.4, 0, 0.83 },
		{ 0.17, -2.9, 0.42, 1 },
		{ 0.27, -1, 0.05, 1 },
		{ 0.36, -1.9, -0.02, 1 },
		{ 0.46, -1.6, 0, 1 },
	},
	ElishWeapon = {
		{ 0, 0.6, 0, 0 },
		{ 0.035, -3.4, 0.38, 0.03 },
		{ 0.09, -3.9, 0.46, 0.07 },
		{ 0.18, -0.2, 0.14, 0.14 },
		{ 0.3, 0.9, -0.03, 0.24 },
		{ 0.42, 0.6, 0, 1 / 3 },
	},
}
local SIDE, HEIGHT, FORWARD = 2.3, 0.8, 1.2 -- stud; oyuncunun gövdesinden sağa, yukarı, öne
local INWARD = 0.35 -- saplanırken yana uzaklığın bu payı kapanır
local INWARD_AT = 5 -- stud; bu kadar ileride tam kapanır
local LIFT_BACK = 0.12 -- geri tepmenin her studunda bu kadar yükselir
local BOB, BOB_SPEED = 0.12, 5 -- stud, rad/sn
local TURN_SPEED = 22 -- 1/sn; hedefe dönüş
local STAY, OUT, IN = 1.5, 0.25, 0.15 -- sn; son atıştan sonra bekler, küçülerek gider; belirirken büyür
local MIN_PACE = 0.35

local RecoilWeapon = {}

local held: { [string]: Held } = {}
local pools: { [string]: Pool } = {}
local giveBack: (Pool, BasePart) -> ()
local fitModel: (Pool, BasePart, CFrame, Vector3) -> CFrame

function RecoilWeapon.Init(
	effectPool: (string) -> Pool,
	give: (Pool, BasePart) -> (),
	fit: (Pool, BasePart, CFrame, Vector3) -> CFrame
)
	giveBack, fitModel = give, fit
	for name in KICKS do
		pools[name] = effectPool(name)
	end
end

function RecoilWeapon.Handles(name: string): boolean
	return KICKS[name] ~= nil
end

local function kickAt(kick: Kick, age: number): (number, number, number)
	for k = 2, #kick do
		local b = kick[k]
		if age <= b[1] then
			local a = kick[k - 1]
			local t = (age - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
		end
	end
	local last = kick[#kick]
	return last[2], last[3], last[4]
end

-- Sunucudan gelen atış kaydı.
function RecoilWeapon.Update(now: number, name: string, userId: number, anchor: BasePart, yaw: number)
	local pool = pools[name]
	if pool.Placeholder then
		return
	end
	local key = `{userId}:{name}`
	local weapon = held[key]
	if weapon == nil then
		if pool.FreeCount == 0 then
			return
		end
		local root = pool.Free[pool.FreeCount]
		pool.Free[pool.FreeCount] = nil
		pool.FreeCount -= 1
		held[key] = {
			Name = name,
			Anchor = anchor,
			Root = root,
			Born = now,
			Fired = now,
			Pace = 1,
			Yaw = yaw,
			Goal = yaw,
			Last = now,
		}
		return
	end
	local kick = KICKS[name]
	weapon.Pace = math.clamp((now - weapon.Fired) / kick[#kick][1], MIN_PACE, 1)
	weapon.Anchor, weapon.Goal, weapon.Fired = anchor, yaw, now
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner.
function RecoilWeapon.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	for key, weapon in held do
		local pool = pools[weapon.Name]
		local idle = now - weapon.Fired
		if idle >= STAY + OUT or weapon.Anchor.Parent == nil then
			giveBack(pool, weapon.Root)
			held[key] = nil
			continue
		end
		local turn = (weapon.Goal - weapon.Yaw + math.pi) % (2 * math.pi) - math.pi
		weapon.Yaw += turn * math.min(TURN_SPEED * (now - weapon.Last), 1)
		weapon.Last = now

		local forward, pitch, spin = kickAt(KICKS[weapon.Name], idle / weapon.Pace)
		local size = math.clamp(math.min((now - weapon.Born) / IN, (STAY + OUT - idle) / OUT), 0.05, 1)
		local side = SIDE * (1 - INWARD * math.clamp(forward / INWARD_AT, 0, 1))
		local height = HEIGHT + BOB * math.sin(now * BOB_SPEED) + LIFT_BACK * math.max(-forward, 0)
		n += 1
		parts[n] = weapon.Root
		cframes[n] = CFrame.new(weapon.Anchor.Position)
			* CFrame.Angles(0, weapon.Yaw, 0)
			* CFrame.new(side, height, -FORWARD - forward)
			* CFrame.Angles(pitch, 0, 0)
			* fitModel(pool, weapon.Root, CFrame.Angles(0, 0, spin * 2 * math.pi), Vector3.one * size)
	end
	return n
end

return RecoilWeapon
