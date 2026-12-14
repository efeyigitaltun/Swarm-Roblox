--!strict
-- Aynı mobu en fazla "interval" sn'de bir vuran silahların ortak sayacı (Sand Tornado, Petal Blades).
-- ("_" ile başladığı için Content bunu silah saymaz.) Mob Uid'ine göre tutulur; havuzdan yeniden çıkan mob
-- yeni Uid alır, yani eski kayıt ona yanlışlıkla uygulanmaz. Süresi geçen kayıtlar ara ara silinir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local PRUNE_EVERY = 2 -- sn

export type Timer = { Next: { [number]: number }, NextPrune: number }

local MobHitTimer = {}

function MobHitTimer.new(): Timer
	return { Next = {}, NextPrune = 0 }
end

-- Mob şimdi vurulabiliyorsa true döner ve bir sonraki vuruşu now + interval'a ayarlar.
function MobHitTimer.Ready(timer: Timer, mob: Types.Mob, now: number, interval: number): boolean
	local nextHit = timer.Next[mob.Uid]
	if nextHit ~= nil and now < nextHit then
		return false
	end
	timer.Next[mob.Uid] = now + interval
	return true
end

function MobHitTimer.Prune(timer: Timer, now: number)
	if now < timer.NextPrune then
		return
	end
	timer.NextPrune = now + PRUNE_EVERY
	for uid, nextHit in timer.Next do
		if nextHit <= now then
			timer.Next[uid] = nil
		end
	end
end

return MobHitTimer
