--!strict
-- Mermi atan bütün normal mobların ortak hareketi (bosslar kullanmaz): hedefi her zaman atabileceği en uzak
-- mesafeden (FireRange) ateş etmektir. Oyuncu uzaktaysa FireRange'e kadar takip eder, oyuncu yaklaşırsa ters
-- yöne aynı hızla geri çekilir, oyuncu kaçarsa yine peşinden gider.
-- Yeni bir menzilli mob yazarken mesafe kuralını kopyalamayın, bu modülü çağırın (örnek: mob_cannon_demon).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

-- Mob, menzilin bu kadar içindeki dar bantta durur: sınırda ileri geri titremesin ve oyuncu ufak bir adım
-- atınca menzilden çıkmasın.
local HOLD_INNER = 3
local HOLD_OUTER = 1

local RangedMovement = {}

-- toTarget: mobdan oyuncuya yatay birim yön, distance: yatay uzaklık (hareketten önce).
function RangedMovement.Step(
	mob: Types.Mob,
	toTarget: Vector3,
	distance: number,
	fireRange: number,
	moveSpeed: number,
	dt: number
)
	local outer = fireRange - HOLD_OUTER
	local inner = math.max(fireRange - HOLD_INNER, 0)
	if distance > outer then
		mob.Position += toTarget * math.min(moveSpeed * dt, distance - outer)
	elseif distance < inner then
		mob.Position -= toTarget * math.min(moveSpeed * dt, inner - distance)
	end
end

return RangedMovement
