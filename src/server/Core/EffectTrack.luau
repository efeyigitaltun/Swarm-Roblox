--!strict
-- Hareket eden efektlerin takip numarası (EffectSpec.Track). Numara efekt başına 1-255 arasında döner;
-- aynı efektten aynı anda 255'ten az kopya yaşadığı sürece çakışmaz.
local EffectTrack = {}

local last: { [string]: number } = {}

function EffectTrack.Next(effectId: string): number
	local track = (last[effectId] or 0) % 255 + 1
	last[effectId] = track
	return track
end

return EffectTrack
