--!strict
-- Grand Shears: baktığı yöndeki Angle (180) derecelik yarım daireyi, Delay sn sonra tam karşısını keser.
-- Çevrede (Range) düşman yoksa başlamaz. İkinci kesiş ilkinin yönünün tersidir (oyuncu bu arada dönse de).
-- DotPerSecond varsa (evrimi Blood Shears) kesilen düşman kanar. Bu modülü weapon_blood_shears de kullanır.
-- Bekleme kendisi tutulur (ikinci kesiş işlensin diye Fire hep false döner).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local applyDot = require(script.Parent._Dot)

type State = { NextCast: number, SecondAt: number?, Back: Vector3 }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local hits: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_grand_shears",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { NextCast = now, SecondAt = nil, Back = Vector3.zAxis }
			states[weapon] = state
		end
		local radius = level.Range * (1 + (stats.Area or 0))
		local function cut(facing: Vector3)
			for i = 1, Targeting.InArc(ctx, origin, facing, radius, level.Angle or 180, hits) do
				ctx.DealDamage(hits[i], level.Damage, weapon.Source)
				applyDot(weapon, ctx, level, hits[i], "Bleed", "Bleed")
			end
			ctx.SpawnEffect({
				EffectId = if level.DotPerSecond then "BloodCut" else "ShearCut",
				Position = origin + facing * (radius * 0.5),
				Radius = radius * 0.5,
				Direction = facing,
				Anchor = weapon.Owner,
			})
			weapon:Sound(ctx, "Fire")
		end
		local secondAt = state.SecondAt
		if secondAt and now >= secondAt then
			state.SecondAt = nil
			cut(state.Back)
		end
		if now >= state.NextCast and Targeting.InCircle(ctx, origin, radius, hits) > 0 then
			local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)
			local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
			state.NextCast = now + level.Cooldown / attackSpeed
			state.SecondAt = now + (level.Delay or 0) / attackSpeed
			state.Back = -facing
			cut(facing)
		end
		return false
	end,
})
