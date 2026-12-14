--!strict
-- Mob yavaşlatma (ör. Sand Tornado): ctx.SlowMob mob.State'e yazar, hareket eden her kod hızını bununla çarpar
-- (SwarmService chase, Bloated Spider, RangedMovement kullanan moblar). Bosslar ve itilemez moblar yavaşlamaz
-- (SwarmService kontrol eder).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local MobSlow = {}

-- Mobun şu anki hız çarpanı (1 = yavaşlama yok). now = run saati (ctx.Now()).
function MobSlow.Factor(mob: Types.Mob, now: number): number
	local state = mob.State
	if now < (state.SlowUntil or 0) then
		return state.SlowFactor or 1
	end
	return 1
end

-- Yavaşlatmayı uygular: süre en geç bitişe uzar, çarpan en güçlüsü olur (üst üste binmez).
function MobSlow.Apply(mob: Types.Mob, factor: number, duration: number, now: number)
	local state = mob.State
	local active = now < (state.SlowUntil or 0)
	state.SlowFactor = if active then math.min(state.SlowFactor or 1, factor) else factor
	state.SlowUntil = math.max(if active then state.SlowUntil else 0, now + duration)
end

return MobSlow
