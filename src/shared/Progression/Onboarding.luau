--!strict
-- Yeni oyuncu rehberi (iş planı F3-9) adımları. Profilde TutorialStep olarak tutulur; sunucu ve
-- istemci aynı sayıları buradan okur. Adımlar sırayla ilerler, geri gitmez.
--   1 Weapon  lobide silah kuşan
--   2 Roll    bedava Soul roll'u (en az Config.Onboarding.FreeRollMinRarity)
--   3 Run     kısa Easy run (ölümle bitse de en az 1 chest)
--   4 Chest   kazanılan chest'i aç
--   5 Done    rehber bitti (ya da geçildi)
local Onboarding = {}

Onboarding.Steps = table.freeze({
	Weapon = 1,
	Roll = 2,
	Run = 3,
	Chest = 4,
	Done = 5,
})

-- Rehber hâlâ sürüyor mu.
function Onboarding.Active(step: number): boolean
	return step < Onboarding.Steps.Done
end

return Onboarding
