--!strict
-- Mr. Prince. Pasif: yere takım arkadaşlarının alacağı yemek bırakır (tek başınaysa kendisi alır). Q: yanan tekmeler.
-- Ulti: hızlanır, az hasar alır, bastığı yer (dururken de altı) yanar, aralıklarla en yakın düşmanı tekmeler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)

local KICK_GAP = 0.2 -- sn
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
-- FoodPlate yarıçapı istemciye tabağın durumunu söyler (Util/PrinceVFX): yerde, biri aldı, süresi doldu.
local PLATE_DOWN, PLATE_TAKEN, PLATE_OVER = 1.5, 1, 0.5
local STEP_LENGTH = 4 -- stud; yanan izin parça boyu
local MAX_STEP = 20 -- stud; bundan uzun yer değiştirme ışınlanmadır, iz bırakmaz
local config = Config.Souls["soul_mr_prince"]
local skill = config.Skill :: Types.SoulAbility
local ultimate = config.Ultimate :: Types.SoulAbility
local BONUSES: Types.StatBonuses = { MoveSpeed = ultimate.MoveSpeed or 0 }

type Food = { Position: Vector3, Until: number }

local function kick(owner: Player, ctx: Types.Context, ability: Types.SoulAbility): boolean
	local origin = ctx.GetPlayerPosition(owner)
	local target = origin and ctx.FindNearestMob(origin, ability.Range or 0)
	if origin == nil or target == nil then
		return false
	end
	local source = ctx.GetSoulState(owner).Source
	local toward = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
	ctx.SpawnEffect({
		EffectId = "PrinceKick",
		Position = origin,
		Radius = toward.Magnitude,
		Direction = if toward.Magnitude > 0.1 then toward.Unit else ctx.GetPlayerFacing(owner) or Vector3.zAxis,
		Anchor = owner,
	})
	ctx.SpawnEffect({ EffectId = "FireKick", Position = target.Position, Radius = 4 })
	if ability.BurnPerSecond then
		ctx.BurnMob(target, {
			Kind = "KickFire",
			DamagePerSecond = ability.BurnPerSecond,
			Duration = ability.BurnDuration or 0,
			Source = source,
			EffectId = "BurningStep",
		})
	end
	ctx.DealDamage(target, ability.Damage or 0, source)
	return true
end

-- Yemeği alacak kadar yakındaki takım arkadaşı.
local function takerOf(owner: Player, food: Food, range: number, ctx: Types.Context): Player?
	local players = ctx.GetPlayers()
	for _, player in players do
		local position = ctx.GetPlayerPosition(player)
		if position and (player ~= owner or #players == 1) then
			local dx, dz = position.X - food.Position.X, position.Z - food.Position.Z
			if dx * dx + dz * dz <= range * range then
				return player
			end
		end
	end
	return nil
end

return Behaviors.soul({
	Id = "soul_mr_prince",
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end

		-- Yemek: aynı anda bir tane; canı dolu oyuncu almaz, yerde bekler.
		state.NextFood = state.NextFood or now + passive.Interval
		if now >= state.NextFood then
			state.NextFood = now + passive.Interval
			state.Food = { Position = origin, Until = now + passive.FoodDuration }
			SoulSound.Play(owner, "soul_mr_prince", "Passive", ctx)
		end
		local food: Food? = state.Food
		if food then
			if now >= (state.FoodEffect or 0) then
				state.FoodEffect = now + EFFECT_EVERY
				ctx.SpawnEffect({ EffectId = "FoodPlate", Position = food.Position, Radius = PLATE_DOWN })
			end
			local taker = takerOf(owner, food, passive.PickupRange, ctx)
			local taken = taker ~= nil and ctx.HealPlayer(taker, passive.Heal) > 0
			if taken or now >= food.Until then
				state.Food = nil
				ctx.SpawnEffect({
					EffectId = "FoodPlate",
					Position = food.Position,
					Radius = if taken then PLATE_TAKEN else PLATE_OVER,
				})
			end
		end

		if (state.KicksLeft or 0) > 0 and now >= state.NextKick then
			state.KicksLeft -= 1
			state.NextKick = now + KICK_GAP
			kick(owner, ctx, skill)
		end

		if state.BlazeUntil then
			-- Oyuncunun altındaki alan onunla gelir; izle üst üste binince hasar katlanmaz (SoulZones).
			local under: SoulZones.Zone = state.StepZone
			under.From, under.To = origin, origin
			local last: Vector3 = state.LastStep
			local moved = (origin - last).Magnitude
			if moved > MAX_STEP then
				state.LastStep = origin
			elseif moved >= STEP_LENGTH then
				state.LastStep = origin
				SoulZones.Add(state, {
					From = last,
					To = origin,
					Radius = ultimate.Radius or 0,
					DamagePerSecond = ultimate.DamagePerSecond or 0,
					Until = now + (ultimate.TrailDuration or 0),
					EffectId = "BurningStep",
					Rings = 1,
				}, now)
			end
			if now >= state.NextBlazeKick then
				state.NextBlazeKick += ultimate.Interval or 1
				kick(owner, ctx, ultimate)
			end
			if state.NextBlazeKick > state.BlazeUntil + 1e-3 then
				state.BlazeUntil = nil
			end
		end
		SoulZones.Step(state, ctx)
	end,
	DamageTaken = function(owner, _passive, ctx)
		local blazeUntil: number? = ctx.GetSoulState(owner).BlazeUntil
		return if blazeUntil and ctx.Now() < blazeUntil then 1 - (ultimate.DamageReduction or 0) else 1
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		if not kick(owner, ctx, ability) then
			return false
		end
		local state = ctx.GetSoulState(owner)
		state.KicksLeft = (ability.Hits or 1) - 1
		state.NextKick = ctx.Now() + KICK_GAP
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local state = ctx.GetSoulState(owner)
		local duration = ability.Duration or 0
		state.BlazeUntil = ctx.Now() + duration
		state.NextBlazeKick = ctx.Now() + (ability.Interval or 1)
		state.LastStep = origin
		ctx.SpawnEffect({
			EffectId = "PrinceBlaze",
			Position = origin,
			Radius = ability.Radius or 0,
			Direction = ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
		state.StepZone = {
			From = origin,
			To = origin,
			Radius = ability.Radius or 0,
			DamagePerSecond = ability.DamagePerSecond or 0,
			Until = state.BlazeUntil + (ability.TrailDuration or 0),
			EffectId = "BurningStep",
			Rings = 1,
		}
		SoulZones.Add(state, state.StepZone, ctx.Now())
		ctx.BuffPlayer(owner, "soul_mr_prince", BONUSES, duration)
		return true
	end,
})
