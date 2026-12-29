--!strict
-- Crow Ninja. Pasif: öldürdükçe ve hasar yedikçe artan, kaçınınca başa dönen kaçınma (genel tavanı aşar).
-- Q: en kalabalık noktada kara alev; içinde ya da alevle yanarken ölen düşman ateşi en yakındakine sıçratır.
-- Ulti: çevredeki düşmanları dondurur ve aldıkları hasarı artırır (boss donmaz); alan yerinde kalır ve süresi boyunca
-- içindeki herkese (sonradan girene de) hasar verir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)

local TICK = 0.5 -- sn; alevin hasar aralığı
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local FLAME = "BlackFlame"
local MAX_SEALS, SEAL_RADIUS = 12, 2.2 -- ultide donan düşman altındaki mühür (görsel): en çok kaç tane, stud

type Flame = {
	Position: Vector3,
	Radius: number,
	DamagePerSecond: number,
	SpreadRange: number,
	Until: number,
	NextTick: number,
	NextEffect: number,
}

local hits: { Types.Mob } = {}
local near: { Types.Mob } = {}

local function inside(flame: Flame, position: Vector3): boolean
	local dx, dz = position.X - flame.Position.X, position.Z - flame.Position.Z
	return dx * dx + dz * dz <= flame.Radius * flame.Radius
end

-- Menzildeki, çevresinde en çok düşman olan düşmanın konumu.
local function densestSpot(origin: Vector3, range: number, radius: number, ctx: Types.Context): Vector3?
	local best: Vector3? = nil
	local bestCount = 0
	local count = ctx.FindMobsInRadius(origin, range, hits)
	for i = 1, count do
		local position = hits[i].Position
		local around = 0
		for k = 1, count do
			local dx, dz = hits[k].Position.X - position.X, hits[k].Position.Z - position.Z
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

local function addDodge(owner: Player, amount: number, passive: Types.SoulPassive, ctx: Types.Context)
	local state = ctx.GetSoulState(owner)
	state.Dodge = math.min((state.Dodge or passive.BaseDodge) + amount, passive.MaxDodge)
end

return Behaviors.soul({
	Id = "soul_crow_ninja",
	DodgeChance = function(owner, passive, ctx, base)
		-- Kart ve ekipmandan gelen kaçınma eklenir; toplam MaxDodge'u geçmez.
		return math.min(base + (ctx.GetSoulState(owner).Dodge or passive.BaseDodge), passive.MaxDodge)
	end,
	OnDodge = function(owner, passive, ctx)
		ctx.GetSoulState(owner).Dodge = passive.BaseDodge
	end,
	OnHurt = function(owner, passive, ctx, _attacker)
		addDodge(owner, passive.DodgePerHurt, passive, ctx)
	end,
	OnKill = function(owner, passive, ctx, mob)
		addDodge(owner, passive.DodgePerKill, passive, ctx)
		-- Alevin içinde ya da alevle yanarken ölen düşman ateşi, yanmayan en yakın düşmana sıçratır.
		local state = ctx.GetSoulState(owner)
		local flame: Flame? = state.Flame
		if flame == nil or not (ctx.IsBurning(mob, FLAME) or inside(flame, mob.Position)) then
			return
		end
		local target: Types.Mob? = nil
		local best = math.huge
		for i = 1, ctx.FindMobsInRadius(mob.Position, flame.SpreadRange, near) do
			local other = near[i]
			local distance = (other.Position - mob.Position).Magnitude
			if
				other ~= mob
				and distance < best
				and not ctx.IsBurning(other, FLAME)
				and not inside(flame, other.Position)
			then
				target, best = other, distance
			end
		end
		if target then
			ctx.BurnMob(target, {
				Kind = FLAME,
				DamagePerSecond = flame.DamagePerSecond,
				Duration = flame.Until - ctx.Now(),
				Source = state.Source,
				EffectId = FLAME,
			})
		end
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		SoulZones.Step(state, ctx)
		local flame: Flame? = state.Flame
		if flame == nil then
			return
		end
		local now = ctx.Now()
		if now >= flame.NextEffect then
			flame.NextEffect = now + EFFECT_EVERY
			ctx.SpawnEffect({ EffectId = FLAME, Position = flame.Position, Radius = flame.Radius })
		end
		if now >= flame.NextTick then
			flame.NextTick += TICK
			for i = 1, ctx.FindMobsInRadius(flame.Position, flame.Radius, hits) do
				ctx.DealDamage(hits[i], flame.DamagePerSecond * TICK, state.Source)
			end
		end
		if flame.NextTick > flame.Until + 1e-3 then
			state.Flame = nil
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		local radius = ability.Radius or 0
		local spot = origin and densestSpot(origin, ability.Range or 0, radius, ctx)
		if origin == nil or spot == nil then
			return false
		end
		local now = ctx.Now()
		local flame: Flame = {
			Position = spot,
			Radius = radius,
			DamagePerSecond = ability.DamagePerSecond or 0,
			SpreadRange = ability.SpreadRange or 0,
			Until = now + (ability.Duration or 0),
			NextTick = now + TICK,
			NextEffect = now,
		}
		ctx.GetSoulState(owner).Flame = flame
		local toward = Vector3.new(spot.X - origin.X, 0, spot.Z - origin.Z)
		ctx.SpawnEffect({
			EffectId = "CrowCast",
			Position = origin,
			Radius = toward.Magnitude,
			-- Alev tam üstündeyse yön yoktur; baktığı yöne bakar.
			Direction = if toward.Magnitude > 0.1 then toward.Unit else ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		local range, duration = ability.Range or 0, ability.Duration or 0
		local count = if origin then ctx.FindMobsInRadius(origin, range, hits) else 0
		if origin == nil or count == 0 then
			return false
		end
		SoulSound.Play(owner, "soul_crow_ninja", "Crows", ctx)
		ctx.SpawnEffect({
			EffectId = "CrowMoonCast",
			Position = origin,
			Radius = range,
			Direction = ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
		local seals = 0
		for i = 1, count do
			local mob = hits[i]
			local boss = Config.Bosses[mob.TypeId] ~= nil
			ctx.FreezeMob(mob, duration)
			if not boss and seals < MAX_SEALS then
				seals += 1
				ctx.SpawnEffect({ EffectId = "CrowSeal", Position = mob.Position, Radius = SEAL_RADIUS })
			end
			ctx.WeakenMob(mob, (if boss then ability.BossWeaken else ability.Weaken) or 0, duration)
		end
		local now = ctx.Now()
		SoulZones.Add(ctx.GetSoulState(owner), {
			From = origin,
			To = origin,
			Radius = range,
			DamagePerSecond = ability.DamagePerSecond or 0,
			Until = now + duration,
			EffectId = "RedMoon",
			Rings = 1,
		}, now)
		return true
	end,
})
