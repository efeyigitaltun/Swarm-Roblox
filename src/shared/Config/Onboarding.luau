--!strict
-- Yeni oyuncu rehberi (iş planı F3-9). Adımlar: Progression/Onboarding. Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.OnboardingSettings = {
	FreeRollBanner = "banner_standard", -- bedava ilk roll bu banner'dan
	FreeRollMinRarity = "Rare", -- bedava ilk roll en az bu nadirlikte
	-- İlk run: grubun hepsi rehberin run adımındaysa run bu kadar sn sonra başarıyla biter
	-- (sonuç "Complete": ödül verilir, zorluk bitirilmiş sayılmaz). Böylece yeni oyuncu ~5 dakikada
	-- roll + run + chest açmayı yaşar.
	FirstRunTime = 150,
	FirstRunDifficulty = "Easy", -- rehberin "beni portala götür" düğmesi bu modun portalına taşır
	FirstRunChest = "chest_common", -- ilk run sonunda hiç chest yoksa verilen chest
}

return settings
