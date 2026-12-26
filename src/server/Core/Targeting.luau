--!strict
-- Soul yeteneklerinin ortak hedef seçimi (XZ düzlemi). Sonuçlar verilen `out` tablosuna yazılır.
-- Bosslarda uzaklık gövdenin kenarından ölçülür: boss, yarıçapı kadar uzakta durduğu için merkezi alana girmeyebilir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local PULL_STOP = 1.5 -- stud; noktaya bu kadar yaklaşan düşman daha çekilmez

local maxBossRadius = 0
for _, boss in Config.Bosses do
	maxBossRadius = math.max(maxBossRadius, boss.HitboxRadius)
end

local Targeting = {}

local nearby: { Types.Mob } = {} -- tekrar kullanılan sorgu tablosu

-- Bossun gövde yarıçapı; diğer moblarda 0.
local function body(mob: Types.Mob): number
	local boss = Config.Bosses[mob.TypeId]
	return if boss then boss.HitboxRadius else 0
end

-- origin çevresindeki düşmanlar.
function Targeting.InCircle(ctx: Types.Context, origin: Vector3, radius: number, out: { Types.Mob }): number
	local count = ctx.FindMobsInRadius(origin, radius + maxBossRadius, out)
	local n = 0
	for i = 1, count do
		local mob = out[i]
		local reach = radius + body(mob)
		local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
		if dx * dx + dz * dz <= reach * reach then
			n += 1
			out[n] = mob
		end
	end
	for i = n + 1, count do
		out[i] = nil
	end
	return n
end

-- radius içindeki düşmanları speed (stud/sn) hızla noktaya çeker (bosslar ve itilemez moblar yerinde kalır: ctx.PushMob).
function Targeting.Pull(ctx: Types.Context, point: Vector3, radius: number, speed: number, dt: number)
	for i = 1, Targeting.InCircle(ctx, point, radius, nearby) do
		local mob = nearby[i]
		local toward = Vector3.new(point.X - mob.Position.X, 0, point.Z - mob.Position.Z)
		local left = toward.Magnitude - PULL_STOP
		if left > 0 then
			ctx.PushMob(mob, toward.Unit * math.min(speed * dt, left))
		end
	end
end

-- Menzildeki, radius içinde en çok düşman olan düşmanın konumu; menzil boşsa nil.
function Targeting.DensestSpot(ctx: Types.Context, origin: Vector3, range: number, radius: number): Vector3?
	local best: Vector3? = nil
	local bestCount = 0
	local count = ctx.FindMobsInRadius(origin, range, nearby)
	for i = 1, count do
		local position = nearby[i].Position
		local around = 0
		for k = 1, count do
			local dx, dz = nearby[k].Position.X - position.X, nearby[k].Position.Z - position.Z
			if dx * dx + dz * dz <= radius * radius then
				around += 1
			end
		end
		if around > bestCount then
			best, bestCount = position, around
		end
	end
	return best
end

-- from-to doğru parçasına halfWidth kadar yakın düşmanlar.
function Targeting.InLine(ctx: Types.Context, from: Vector3, to: Vector3, halfWidth: number, out: { Types.Mob }): number
	table.clear(out)
	local dx, dz = to.X - from.X, to.Z - from.Z
	local lengthSq = dx * dx + dz * dz
	local middle = (from + to) / 2
	local count = Targeting.InCircle(ctx, middle, math.sqrt(lengthSq) / 2 + halfWidth, nearby)
	local n = 0
	for i = 1, count do
		local mob = nearby[i]
		local px, pz = mob.Position.X - from.X, mob.Position.Z - from.Z
		local t = if lengthSq > 1e-6 then math.clamp((px * dx + pz * dz) / lengthSq, 0, 1) else 0
		local ox, oz = px - dx * t, pz - dz * t
		local reach = halfWidth + body(mob)
		if ox * ox + oz * oz <= reach * reach then
			n += 1
			out[n] = mob
		end
	end
	return n
end

-- origin'den facing yönüne uzanan length x width dikdörtgendeki düşmanlar (arkası sayılmaz).
function Targeting.InBox(
	ctx: Types.Context,
	origin: Vector3,
	facing: Vector3,
	length: number,
	width: number,
	out: { Types.Mob }
): number
	table.clear(out)
	local middle = origin + facing * (length / 2)
	local count = Targeting.InCircle(ctx, middle, math.sqrt(length * length + width * width) / 2, nearby)
	local n = 0
	for i = 1, count do
		local mob = nearby[i]
		local dx, dz = mob.Position.X - middle.X, mob.Position.Z - middle.Z
		local along = math.abs(dx * facing.X + dz * facing.Z)
		local across = math.abs(dx * facing.Z - dz * facing.X)
		if along <= length / 2 + body(mob) and across <= width / 2 + body(mob) then
			n += 1
			out[n] = mob
		end
	end
	return n
end

-- facing yönüne ortalı, angle derecelik yayın içindeki düşmanlar.
function Targeting.InArc(
	ctx: Types.Context,
	origin: Vector3,
	facing: Vector3,
	range: number,
	angle: number,
	out: { Types.Mob }
): number
	table.clear(out)
	local minCos = math.cos(math.rad(angle / 2))
	local count = Targeting.InCircle(ctx, origin, range, nearby)
	local n = 0
	for i = 1, count do
		local mob = nearby[i]
		local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < 1e-3 or (dx * facing.X + dz * facing.Z) / distance >= minCos then
			n += 1
			out[n] = mob
		end
	end
	return n
end

-- Menzildeki en yakın `limit` düşman (yakından uzağa). filter verilirse sadece onu geçenler.
function Targeting.Nearest(
	ctx: Types.Context,
	origin: Vector3,
	range: number,
	limit: number,
	out: { Types.Mob },
	filter: ((Types.Mob) -> boolean)?
): number
	table.clear(out)
	local count = Targeting.InCircle(ctx, origin, range, nearby)
	local n = 0
	for i = 1, count do
		local mob = nearby[i]
		if filter == nil or filter(mob) then
			n += 1
			out[n] = mob
		end
	end
	table.sort(out, function(a, b)
		local ax, az = a.Position.X - origin.X, a.Position.Z - origin.Z
		local bx, bz = b.Position.X - origin.X, b.Position.Z - origin.Z
		return ax * ax + az * az < bx * bx + bz * bz
	end)
	for i = limit + 1, n do
		out[i] = nil
	end
	return math.min(n, limit)
end

-- Menzildeki canı en yüksek düşman.
function Targeting.Strongest(ctx: Types.Context, origin: Vector3, range: number): Types.Mob?
	local best: Types.Mob? = nil
	local count = Targeting.InCircle(ctx, origin, range, nearby)
	for i = 1, count do
		local mob = nearby[i]
		if best == nil or mob.Health > best.Health then
			best = mob
		end
	end
	return best
end

return Targeting
