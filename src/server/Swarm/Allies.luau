--!strict
-- Oyuncunun yanında savaşan moblar (Shadow Monarch'ın gölge askerleri). Dost mob da havuzdaki düz bir mobdur, istemcide
-- aynı modelle çizilir; ama ızgaraya girmez: silahlar ve yetenekler onu hedeflemez, oyunculara değmez, hasar almaz.
-- Durumu mob.State.Ally'de tutulur. Davranış: en yakın düşmana yürür, aralıklarla vurur; düşman yoksa sahibini izler.
-- Süresi biten çağrılmış asker kaybolur; düşmandan çevrilmiş mob ölür (ödülü verilir). Bunu SwarmService yapar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local BossRunner = require(ServerScriptService.Server.Swarm.BossRunner)

local SEARCH_RANGE = 60 -- stud; düşman arama mesafesi
local MIN_SPEED = 14 -- stud/sn; yavaş mob da düşmana yetişsin
local REACH = 2 -- stud; iki gövde arasındaki vuruş mesafesi
local FOLLOW_DISTANCE = 6 -- stud; düşman yokken sahibine bu kadar yaklaşır
local AURA_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar

export type Ally = {
	Spec: Types.AllySpec,
	Until: number, -- run saati
	NextHit: number,
	NextAura: number,
	Converted: boolean, -- düşmandan çevrildi
}

local Allies = {}

local hits: { Types.Mob } = {}

function Allies.Set(mob: Types.Mob, spec: Types.AllySpec, converted: boolean, now: number)
	table.clear(mob.State) -- düşmanken kalan yanma, donma, fitil
	mob.State.NoXp = not converted
	mob.State.Ally = {
		Spec = spec,
		Until = now + spec.Duration,
		NextHit = now + spec.Interval,
		NextAura = now,
		Converted = converted,
	} :: Ally
end

function Allies.Get(mob: Types.Mob): Ally?
	return mob.State.Ally
end

local function walk(mob: Types.Mob, goal: Vector3, stopAt: number, dt: number): boolean
	local dx, dz = goal.X - mob.Position.X, goal.Z - mob.Position.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	local remaining = distance - stopAt
	if remaining <= 1e-3 then
		return true
	end
	local step = math.min(math.max(Config.Units[mob.TypeId].MoveSpeed, MIN_SPEED) * dt, remaining) / distance
	mob.Position = Vector3.new(mob.Position.X + dx * step, goal.Y, mob.Position.Z + dz * step)
	return remaining <= 0.5
end

function Allies.Tick(mob: Types.Mob, ally: Ally, ctx: Types.Context, dt: number)
	local now = ctx.Now()
	local spec = ally.Spec
	if now >= ally.NextAura then
		ally.NextAura = now + AURA_EVERY
		ctx.SpawnEffect({
			EffectId = spec.EffectId,
			Position = mob.Position,
			Radius = Config.Units[mob.TypeId].HitboxRadius + 1,
		})
	end
	local owner = spec.Source.Owner
	local target = ctx.FindNearestMob(mob.Position, SEARCH_RANGE)
	if target == nil then
		local home = owner and ctx.GetPlayerPosition(owner)
		if home then
			walk(mob, home, FOLLOW_DISTANCE, dt)
		end
		return
	end
	local reach = Config.Units[mob.TypeId].HitboxRadius + Config.Units[target.TypeId].HitboxRadius + REACH
	if not walk(mob, target.Position, reach, dt) or now < ally.NextHit then
		return
	end
	ally.NextHit = now + spec.Interval
	if spec.AttackId then
		local toward = Vector3.new(target.Position.X - mob.Position.X, 0, target.Position.Z - mob.Position.Z)
		mob.State.AimDir = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zAxis
		BossRunner.ShowAction(mob, spec.AttackId)
	end
	if spec.Radius then
		local center = target.Position
		ctx.SpawnEffect({ EffectId = "ShadowSlam", Position = center, Radius = spec.Radius })
		for i = 1, ctx.FindMobsInRadius(center, spec.Radius, hits) do
			ctx.DealDamage(hits[i], spec.Damage, spec.Source)
		end
	else
		ctx.DealDamage(target, spec.Damage, spec.Source)
	end
end

return Allies
