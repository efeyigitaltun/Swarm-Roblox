--!strict
-- Quincy Arrow ve Echo Arrow'un ortak parçaları: hedef seçimi ve atıştan önceki şarj görseli.
-- Şarj sadece görseldir; atış hızını ve hedefi değiştirmez (atarken hedef yeniden seçilir).
-- İstemci: client/Util/ArrowCharge.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local REFRESH = 0.15 -- sn; şarj sürerken yön bu aralıkla yenilenir

local ArrowCharge = {}

local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)
local sent: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any -- silah -> son kayıt anı

-- Menzildeki en yüksek canlı düşman; boss her zaman önce.
function ArrowCharge.FindTarget(ctx: Types.Context, origin: Vector3, range: number): Types.Mob?
	local count = ctx.FindMobsInRadius(origin, range, found)
	local target: Types.Mob? = nil
	local bestBoss, bestHealth = false, -math.huge
	for i = 1, count do
		local mob = found[i]
		local isBoss = Config.Bosses[mob.TypeId] ~= nil
		if mob.Alive and ((isBoss and not bestBoss) or (isBoss == bestBoss and mob.Health > bestHealth)) then
			target, bestBoss, bestHealth = mob, isBoss, mob.Health
		end
		found[i] = nil :: any
	end
	return target
end

function ArrowCharge.Direction(origin: Vector3, target: Types.Mob): Vector3
	local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
	return if flat.Magnitude < 1e-3 then Vector3.xAxis else flat.Unit
end

-- Atışa ArrowChargeTime kala her tick çağrılır. Hedef yoksa şarj görünmez.
function ArrowCharge.Show(
	weapon: any,
	ctx: Types.Context,
	level: Types.WeaponLevel,
	stats: Types.Stats,
	effectId: string
)
	local now = ctx.Now()
	if now - (sent[weapon] or -math.huge) < REFRESH then
		return
	end
	local origin = ctx.GetPlayerPosition(weapon.Owner)
	local target = if origin then ArrowCharge.FindTarget(ctx, origin, level.Range) else nil
	if origin == nil or target == nil then
		return
	end
	sent[weapon] = now
	ctx.SpawnEffect({
		EffectId = effectId,
		Position = origin,
		Radius = level.Projectiles + (stats.ProjectileCount or 0), -- istemci ok sayısı olarak okur
		Direction = ArrowCharge.Direction(origin, target),
		Anchor = weapon.Owner,
	})
end

-- Oklar atılınca (mermilerden sonra) çağrılır: şarjı kaldırır.
function ArrowCharge.Fired(weapon: any, ctx: Types.Context, origin: Vector3, effectId: string)
	sent[weapon] = nil
	ctx.SpawnEffect({ EffectId = effectId, Position = origin, Radius = 0, Anchor = weapon.Owner })
end

return ArrowCharge
