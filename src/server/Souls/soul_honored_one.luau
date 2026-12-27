--!strict
-- The Honored One. Pasif: yakınındaki düşmanlar yavaşlar, aralıklarla bir darbe ona ulaşmaz. Q: Mavi ilerideki
-- noktaya çeker; Q'ya yeniden basınca Kırmızı o noktaya uçar ve toplananları patlatır. Ulti: sahne bitince haritadaki
-- bütün düşmanlar donar ve daha çok hasar alır. Bosslar çekilmez (ctx.PushMob), ulti onlara da işler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local SLOW_TIME = 0.8 -- sn; pasif yarım saniyede bir yeniler, uzaklaşan düşmanda bu sürede kalkar
local ORB_WIDTH = 4 -- stud; Mavi ve Kırmızı kürelerinin çapı (sadece görsel)
local HOLD_RANGE = 30 -- duran kürenin kaydındaki menzil; istemci ömrü Range / Speed'den bulur, küre yerinden oynamaz
local VOID_RADIUS = 40 -- stud; ulti efektinin çizilen yarıçapı (etki bütün haritada)
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local config = Config.Souls["soul_honored_one"]
local skill = config.Skill :: Types.SoulAbility
local ultimate = config.Ultimate :: Types.SoulAbility

local hits: { Types.Mob } = {}

-- Sadece görsel küre: kimseye çarpmaz.
local function spawnOrb(
	visual: string,
	from: Vector3,
	direction: Vector3,
	range: number,
	speed: number,
	ctx: Types.Context,
	source: Types.DamageSource
)
	ctx.SpawnProjectile({
		Origin = from,
		Direction = direction,
		Speed = speed,
		Range = range,
		Pierce = 1,
		Damage = 0,
		HitRadius = ORB_WIDTH / 2,
		VisualId = visual,
		NoHit = true,
	}, source)
end

local function explode(point: Vector3, ctx: Types.Context, source: Types.DamageSource)
	local radius = skill.Radius or 0
	ctx.SpawnEffect({ EffectId = "RedBurst", Position = point, Radius = radius })
	for i = 1, Targeting.InCircle(ctx, point, radius, hits) do
		local mob = hits[i]
		local away = Vector3.new(mob.Position.X - point.X, 0, mob.Position.Z - point.Z)
		if away.Magnitude > 1e-3 then
			ctx.PushMob(mob, away.Unit * (skill.Push or 0))
		end
		ctx.DealDamage(mob, skill.Damage or 0, source)
	end
end

local function openVoid(owner: Player, ctx: Types.Context)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return
	end
	local range, duration = ultimate.Range or 0, ultimate.Duration or 0
	ctx.SpawnEffect({ EffectId = "EndlessVoid", Position = origin, Radius = VOID_RADIUS })
	for i = 1, Targeting.InCircle(ctx, origin, range, hits) do
		local mob = hits[i]
		local weaken = if Config.Bosses[mob.TypeId] then ultimate.BossWeaken else ultimate.Weaken
		ctx.FreezeMob(mob, duration, ultimate.BossFreezeTime)
		ctx.WeakenMob(mob, weaken or 0, duration)
	end
end

return Behaviors.soul({
	Id = "soul_honored_one",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local origin = ctx.GetPlayerPosition(owner)
		if origin then
			for i = 1, ctx.FindMobsInRadius(origin, passive.Range, hits) do
				ctx.SlowMob(hits[i], 1 - passive.Slow, SLOW_TIME)
			end
		end
	end,
	BlocksHit = function(owner, passive, ctx, _source)
		local state = ctx.GetSoulState(owner)
		if ctx.Now() < (state.ReadyAt or 0) then
			return false
		end
		state.ReadyAt = ctx.Now() + passive.Interval
		SoulSound.Play(owner, "soul_honored_one", "Passive", ctx)
		return true
	end,
	Tick = function(owner, _passive, ctx, dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local point: Vector3? = state.BluePoint
		if point then
			if now >= state.BlueUntil then
				state.BluePoint = nil
			else
				if now >= state.BlueEffect then
					state.BlueEffect = now + EFFECT_EVERY
					ctx.SpawnEffect({ EffectId = "BlueVoid", Position = point, Radius = 5 })
				end
				-- Küre noktaya varınca orada durur; Kırmızı Mavi'nin süresini uzatırsa yenisi çizilir.
				if now >= state.OrbUntil then
					local left = math.max(state.BlueUntil - now, 0.1)
					state.OrbUntil = now + left
					spawnOrb("BlueOrbHold", point, Vector3.zAxis, HOLD_RANGE, HOLD_RANGE / left, ctx, state.Source)
				end
				Targeting.Pull(ctx, point, skill.SpreadRange or 0, skill.Pull or 0, dt)
			end
		end
		local redPoint: Vector3? = state.RedPoint
		if redPoint and now >= state.RedAt then
			state.RedPoint = nil
			explode(redPoint, ctx, state.Source)
			SoulSound.Play(owner, "soul_honored_one", "Blast", ctx)
		end
		if state.VoidAt and now >= state.VoidAt then
			state.VoidAt = nil
			openVoid(owner, ctx)
		end
	end,
	-- İlk basış Mavi, Mavi sürerken ikinci basış Kırmızı.
	Skill = function(owner, ability, _tier, ctx, source)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if now < (state.RecastUntil or 0) then
			local from = ctx.GetPlayerPosition(owner)
			local target: Vector3? = state.BluePoint
			if from == nil or target == nil then
				return false
			end
			local path = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
			local distance, speed = path.Magnitude, ability.ProjectileSpeed or 1
			if distance > 1 then
				spawnOrb("RedOrb", from, path.Unit, distance, speed, ctx, source) -- hasarı patlama verir
			end
			state.RecastUntil = nil
			state.RedPoint = target
			state.RedAt = now + distance / speed
			-- Mavi, Kırmızı varana kadar düşmanları tutar.
			state.BlueUntil = math.max(state.BlueUntil, state.RedAt)
			return true
		end
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local point = origin + facing * (ability.BlueRange or 0)
		if Targeting.InCircle(ctx, point, ability.SpreadRange or 0, hits) == 0 then
			return false
		end
		state.BluePoint = point
		state.BlueEffect = now
		local distance, speed = ability.BlueRange or 0, ability.ProjectileSpeed or 1
		state.OrbUntil = now + distance / speed
		if distance > 0 then
			spawnOrb("BlueOrb", origin, facing, distance, speed, ctx, source)
		end
		state.BlueUntil = now + (ability.Duration or 0)
		state.RecastUntil = state.BlueUntil
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local sceneTime = ability.SceneTime or 0
		ctx.GetSoulState(owner).VoidAt = ctx.Now() + sceneTime
		ctx.PauseSpawns(sceneTime + (ability.Duration or 0))
		return true
	end,
})
