--!strict
-- Shadow Monarch. Pasif: öldürdüğü düşman bazen gölge asker olur. Q: yakındaki düşmanları bir süre ordusuna katar.
-- Ulti: sahne bitince gölge askerler ve haritanın yenilen bossu onun için savaşır (Swarm/Allies).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

local RING = 7 -- stud; ultide askerler sahibin çevresinde bu uzaklıkta doğar
local DEFAULT_SOLDIER = "mob_tiny_spider" -- henüz kimseyi öldürmediyse
-- Ultide çağrılan boss: ikinci boss bu run'da öldürüldüyse o, yoksa ilk boss (Easy ve Normal'da ikinci boss gelmez).
local FIRST_BOSS = { Id = "boss_upper_moon_warrior", Attack = "shockwave" }
local SECOND_BOSS = { Id = "boss_crescent_moon_demon", Attack = "moon_dance" }

local config = Config.Souls["soul_shadow_monarch"]
local passiveConfig = config.Passive :: Types.SoulPassive
local ultimate = config.Ultimate :: Types.SoulAbility

type Fallen = { TypeId: string, Position: Vector3 }

local random = Random.new()
local hits: { Types.Mob } = {}

local function arise(owner: Player, ctx: Types.Context)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return
	end
	local state = ctx.GetSoulState(owner)
	local duration = ultimate.Duration or 0
	local soldiers = ultimate.Allies or 0
	local fallen: { string } = state.LastFallen or {}
	local spec: Types.AllySpec = {
		Group = "arise",
		Duration = duration,
		Damage = ultimate.Damage or 0,
		Interval = ultimate.AllyInterval or 1,
		EffectId = "ShadowAura",
		Source = state.Source,
	}
	for i = 1, soldiers do
		local angle = math.pi * 2 * i / soldiers
		local position = origin + Vector3.new(math.cos(angle) * RING, 0, math.sin(angle) * RING)
		local typeId = if #fallen > 0 then fallen[(i - 1) % #fallen + 1] else DEFAULT_SOLDIER
		ctx.SummonAlly(typeId, position, spec)
	end
	local boss = if ctx.WasBossKilled(SECOND_BOSS.Id) then SECOND_BOSS else FIRST_BOSS
	local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
	ctx.SummonAlly(boss.Id, origin + facing * (RING * 2), {
		Group = "arise",
		Duration = duration,
		Damage = ultimate.BossDamage or 0,
		Interval = ultimate.BossInterval or 1,
		Radius = ultimate.BossRadius,
		AttackId = boss.Attack,
		EffectId = "ShadowAura",
		Source = state.Source,
	})
end

return Behaviors.soul({
	Id = "soul_shadow_monarch",
	OnKill = function(owner, passive, ctx, mob)
		if Config.Bosses[mob.TypeId] then
			return
		end
		local state = ctx.GetSoulState(owner)
		-- Ultide doğacak askerlerin tipleri: son öldürülenler.
		local fallen: { string } = state.LastFallen or {}
		state.LastFallen = fallen
		table.insert(fallen, mob.TypeId)
		if #fallen > (ultimate.Allies or 0) then
			table.remove(fallen, 1)
		end
		if random:NextNumber() < passive.RiseChance then
			local rising: { Fallen } = state.Rising or {}
			state.Rising = rising
			table.insert(rising, { TypeId = mob.TypeId, Position = mob.Position })
		end
	end,
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local rising: { Fallen }? = state.Rising
		if rising then
			state.Rising = nil
			local room = passiveConfig.Allies - ctx.CountAllies(owner, "rise")
			if room > 0 then
				SoulSound.Play(owner, "soul_shadow_monarch", "Passive", ctx)
			end
			for i = 1, math.min(#rising, room) do
				ctx.SummonAlly(rising[i].TypeId, rising[i].Position, {
					Group = "rise",
					Duration = passive.Duration,
					Damage = passive.Damage,
					Interval = passive.AllyInterval,
					EffectId = "ShadowAura",
					Source = state.Source,
				})
			end
		end
		if state.AriseAt and ctx.Now() >= state.AriseAt then
			state.AriseAt = nil
			arise(owner, ctx)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local count = ctx.FindMobsInRadius(origin, ability.Range or 0, hits)
		local left = ability.Targets or 0
		local joined = false
		local hadMobs = count > 0
		while count > 0 and left > 0 do
			local index = random:NextInteger(1, count)
			local mob = hits[index]
			hits[index] = hits[count]
			count -= 1
			if
				ctx.ConvertMob(mob, {
					Group = "army",
					Duration = ability.Duration or 0,
					Damage = ability.Damage or 0,
					Interval = ability.AllyInterval or 1,
					EffectId = "ShadowAura",
					Source = source,
				})
			then
				left -= 1
				joined = true
			end
		end
		return joined, if hadMobs and not joined then "UI.Notice.NoShadows" else nil
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		ctx.GetSoulState(owner).AriseAt = ctx.Now() + (ability.SceneTime or 0)
		return true
	end,
})
