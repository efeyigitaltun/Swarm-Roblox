--!strict
-- Kalıcı silah yükseltmesi: lobide altınla, silah başına. Run içindeki kart seviyesinden (Levels) ayrıdır.
-- Yükseltilen silah run'da nereden gelirse gelsin (kuşanılan ya da kart) hasarı artar; evrimi de aynı
-- seviyeyi kullanır. Evrimler ayrıca yükseltilmez. Sayılar başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.WeaponUpgradeSettings = {
	MaxLevel = 15, -- 1 = yükseltilmemiş
	DamagePerLevel = 0.03, -- seviye başına silahın hasarına +%3 (Seviye 15: +%42)
	-- Seviye N -> N+1 maliyeti: Base x Rarity[nadirlik] x Growth^(N-1), altın.
	-- Common bir silahı en üste çıkarmak ~80.000, son adımı ~25.000 altın.
	UpgradeCost = {
		Base = 200,
		Growth = 1.45,
		Rarity = { Common = 1, Uncommon = 1.25, Rare = 1.5, Epic = 2 },
	},
}

return settings
