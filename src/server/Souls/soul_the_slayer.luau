--!strict
-- The Slayer. Pasif: takımın run seviyesi arttıkça hasarı artar. Q: yelpaze gibi açılan, herkesi delen ışınlar.
-- Ulti (Ekin): başının üstünde büyüyen kızıl kara delik (CastTime), havaya atılır ve en kalabalık noktaya meteor gibi
-- düşer: patlama hasarı (Damage), sonra Duration sn yanan alan (DamagePerSecond). Şarjda oyuncu serbestçe yürür.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local RINGS = 6 -- ışın boyunca çizilen halka sayısı

local RISE_TIME = 0.4 -- sn; küre atılınca göğe çıkışı
local FALL_TIME = 0.5 -- sn; meteorun düşüşü
local FALL_RUN = 20 -- stud; meteor bu kadar yandan, eğik düşer (sadece görsel)
local ORB_MIN, ORB_MAX = 0.5, 2.5 -- stud; kürenin şarj başındaki ve sonundaki yarıçapı (sadece görsel)
local ultimate = Config.Souls["soul_the_slayer"].Ultimate :: Types.SoulAbility

local hits: { Types.Mob } = {}

local function drawOrb(owner: Player, ctx: Types.Context, radius: number)
	ctx.DrawOrbit({
		EffectId = "SlayerOrb",
		Owner = owner,
		Radius = radius, -- 0: istemci küreyi hemen kaldırır
		Angle = 0,
		Spin = 0,
		Count = 1,
		OrbitRadius = 0,
		SecondCount = 0,
		SecondOrbitRadius = 0,
	})
end

-- Sadece görsel: yatayda time sn'de range kadar gider, yüksekliğini istemci çizer.
local function drawFlight(
	visual: string,
	from: Vector3,
	direction: Vector3,
	range: number,
	time: number,
	ctx: Types.Context,
	source: Types.DamageSource
)
	ctx.SpawnProjectile({
		Origin = from,
		Direction = direction,
		Speed = range / time,
		Range = range,
		Pierce = 1,
		Damage = 0,
		HitRadius = 0,
		VisualId = visual,
		NoHit = true,
	}, source)
end

local function impact(owner: Player, ctx: Types.Context, spot: Vector3)
	local state = ctx.GetSoulState(owner)
	local radius = ultimate.Radius or 0
	ctx.SpawnEffect({ EffectId = "HellBurst", Position = spot, Radius = radius })
	SoulSound.Play(owner, "soul_the_slayer", "Impact", ctx)
	SoulSound.Play(owner, "soul_the_slayer", "Blast", ctx)
	for i = 1, Targeting.InCircle(ctx, spot, radius, hits) do
		ctx.DealDamage(hits[i], ultimate.Damage or 0, state.Source)
	end
	SoulZones.Add(state, {
		From = spot,
		To = spot,
		Radius = radius,
		DamagePerSecond = ultimate.DamagePerSecond or 0,
		Until = ctx.Now() + (ultimate.Duration or 0),
		EffectId = "Hellfire",
		Rings = 1,
	}, ctx.Now())
end

-- Ultinin aşamaları: şarj (ThrowAt'e kadar) -> yükseliş (FallAt'e kadar) -> düşüş (LandAt'te patlar).
local function stepMeteor(owner: Player, ctx: Types.Context)
	local state = ctx.GetSoulState(owner)
	local now = ctx.Now()
	if state.ThrowAt then
		if owner.Character ~= state.Caster then -- şarjda düşüp dirilen oyuncunun eski küresi atılmaz
			state.ThrowAt = nil
			return
		end
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end
		if now < state.ThrowAt then
			local charged = 1 - (state.ThrowAt - now) / math.max(ultimate.CastTime or 0, 0.01)
			drawOrb(owner, ctx, ORB_MIN + (ORB_MAX - ORB_MIN) * math.clamp(charged, 0, 1))
			return
		end
		drawOrb(owner, ctx, 0)
		drawFlight("SlayerOrbRise", origin, Vector3.zAxis, 1, RISE_TIME, ctx, state.Source)
		state.ThrowAt = nil
		state.FallAt = now + RISE_TIME
	elseif state.FallAt and now >= state.FallAt then
		-- Hedef düşerken yeniden seçilir: şarjda dağılan düşmanlar yerine o anki kalabalığa iner.
		local origin = ctx.GetPlayerPosition(owner) or state.Spot
		local spot = Targeting.DensestSpot(ctx, origin, ultimate.Range or 0, ultimate.Radius or 0) or state.Spot
		local path = Vector3.new(spot.X - origin.X, 0, spot.Z - origin.Z)
		local direction = if path.Magnitude > 1 then path.Unit else Vector3.zAxis
		drawFlight("SlayerMeteor", spot - direction * FALL_RUN, direction, FALL_RUN, FALL_TIME, ctx, state.Source)
		state.FallAt = nil
		state.Spot = spot
		state.LandAt = now + FALL_TIME
	elseif state.LandAt and now >= state.LandAt then
		state.LandAt = nil
		impact(owner, ctx, state.Spot)
	end
end

return Behaviors.soul({
	Id = "soul_the_slayer",
	DamageDealt = function(_owner, passive, ctx, _mob, _source)
		return 1 + math.min(passive.DamagePerLevel * ctx.GetRunLevel(), passive.MaxDamageBonus)
	end,
	Tick = function(owner, _passive, ctx, _dt)
		stepMeteor(owner, ctx)
		SoulZones.Step(ctx.GetSoulState(owner), ctx)
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local beams = ability.Targets or 1
		local radius = ability.Radius or 0
		local struck: { [Types.Mob]: boolean } = {} -- iri gövdeli bossa ışınların sadece biri işler (Ekin)
		for beam = 1, beams do
			local spread = if beams > 1 then (beam - 1) / (beams - 1) - 0.5 else 0
			local angle = math.rad((ability.Angle or 0) * spread)
			local cos, sin = math.cos(angle), math.sin(angle)
			local direction = Vector3.new(facing.X * cos - facing.Z * sin, 0, facing.X * sin + facing.Z * cos)
			local target = origin + direction * (ability.Range or 0)
			for i = 1, RINGS do
				ctx.SpawnEffect({ EffectId = "MagicBeam", Position = origin:Lerp(target, i / RINGS), Radius = radius })
			end
			for i = 1, Targeting.InLine(ctx, origin, target, radius, hits) do
				local mob = hits[i]
				if not struck[mob] then
					struck[mob] = Config.Bosses[mob.TypeId] ~= nil
					ctx.DealDamage(mob, ability.Damage or 0, source)
				end
			end
		end
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		local spot = origin and Targeting.DensestSpot(ctx, origin, ability.Range or 0, ability.Radius or 0)
		if spot == nil then
			return false
		end
		local state = ctx.GetSoulState(owner)
		state.Spot = spot
		state.Caster = owner.Character
		state.ThrowAt = ctx.Now() + (ability.CastTime or 0)
		state.FallAt, state.LandAt = nil, nil
		return true
	end,
})
