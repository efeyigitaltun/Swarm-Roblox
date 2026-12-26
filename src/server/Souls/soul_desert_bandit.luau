--!strict
-- Desert Bandit: aralıklarla en yakın düşmana art arda pençe. Hedef ölürse kalan pençeler sıradaki en yakına gider.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

return Behaviors.soul({
	Id = "soul_desert_bandit",
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local hitsLeft = state.HitsLeft or 0
		if now < (state.NextAt or 0) then
			return
		end
		local origin = ctx.GetPlayerPosition(owner)
		local mob = origin and ctx.FindNearestMob(origin, passive.Range)
		if mob == nil then
			return
		end
		if hitsLeft <= 0 then
			hitsLeft = passive.Hits
			state.ComboEnd = now + passive.Interval
			SoulSound.Play(owner, "soul_desert_bandit", "Passive", ctx)
		end
		ctx.SpawnEffect({ EffectId = "BeastClaw", Position = mob.Position, Radius = 2.5 })
		ctx.DealDamage(mob, passive.Damage, state.Source)
		state.HitsLeft = hitsLeft - 1
		state.NextAt = if hitsLeft > 1 then now + passive.HitInterval else math.max(state.ComboEnd, now)
	end,
})
