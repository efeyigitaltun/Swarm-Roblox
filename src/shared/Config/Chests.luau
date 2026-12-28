--!strict
-- Run sonu chest'leri (iş planı F3-4). Sayılar başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Run, RoundLength saniyelik raundlara bölünür. Bir run'da kazanılan chest = (kazanılan puanların
-- toplamı) x zorluk çarpanı (Config/Difficulty Chests), en yakın tam sayıya yuvarlanır. Her chest'in
-- tipi Types ağırlıklarından ayrı ayrı çekilir.
-- İlk raundu tamamlayamayan (o sırada ölen ya da run'ı ilk raundda biten) oyuncu yine de
-- FirstRoundChest'ten 1 tane alır (çarpansız, çekilmez). Bu sadece ilk raund için geçerlidir.
-- Chest'ler profile yazılır ve lobide açılır (açma: F3-5).
local Types = require(script.Parent.Parent.Types)

local settings: Types.ChestSettings = {
	RoundLength = 90, -- sn (1.5 dk) (run saati; kart seçimi duraklaması sayılmaz)
	Sources = {
		Round = 1, -- her raund tamamlanınca o an run'da (hayatta) olan herkese
		MidBoss = 2, -- ara boss ölünce o an run'da (hayatta) olan herkese
		MainBoss = 3, -- ana boss ölünce o an run'da (hayatta) olan herkese
	},
	FirstRoundChest = "chest_common",
	-- Her chest kendi nadirliğinden bir item'ı garanti verir, üst nadirlik asla çıkmaz (Ekin). Bonus: yanında
	-- çıkan fazladan item'lar; her nadirlik ayrı çekilir, 1 = her zaman bir tane, 0.25 = %25 şansla bir tane.
	-- Weapon: item'a ek silahlar (Ekin: birden fazla çıkabilir). Chances[i] = en az i silah çıkma şansı (azalarak gider);
	-- her silah ayrı çekilir: nadirliği Rarities ağırlığıyla, o nadirlikteki silahlar
	-- eşit şansla (evrimler hariç). Her sandıktan kendi nadirliği ve altındaki bütün silahlar çıkar, üstü asla (Ekin).
	-- Mitik silah yok. Ekin: Epic ve Legendary silahlar seyrekleşti (Epic sandıkta Epic 0.45 -> 0.2; Legendary sandıkta
	-- Epic 0.35 -> 0.22, Legendary 0.3 -> 0.06). Mythic sandık Robux'la da satıldığı için kendi silah oranı aynı kaldı.
	-- Weight'ler oransaldır; gösterilen yüzde Progression/Chests.Odds ile hesaplanır.
	Types = {
		chest_common = {
			Id = "chest_common",
			Rarity = "Common",
			Bonus = { Common = 0.25 },
			Weapon = { Chances = { 0.3, 0.1 }, Rarities = { Common = 1 } },
			Weight = 70,
			IconAssetId = "rbxassetid://0",
		},
		chest_rare = {
			Id = "chest_rare",
			Rarity = "Rare",
			Bonus = { Common = 0.6 },
			Weapon = { Chances = { 0.4, 0.15 }, Rarities = { Common = 0.25, Uncommon = 0.4, Rare = 0.35 } },
			Weight = 22,
			IconAssetId = "rbxassetid://0",
		},
		chest_epic = {
			Id = "chest_epic",
			Rarity = "Epic",
			Bonus = { Rare = 0.35, Common = 1 },
			Weapon = { Chances = { 0.4, 0.2 }, Rarities = { Common = 0.18, Uncommon = 0.27, Rare = 0.35, Epic = 0.2 } },
			Weight = 7,
			IconAssetId = "rbxassetid://0",
		},
		chest_legendary = {
			Id = "chest_legendary",
			Rarity = "Legendary",
			Bonus = { Epic = 0.3, Rare = 1, Common = 1 },
			Weapon = {
				Chances = { 1, 0.4, 0.15 },
				Rarities = { Common = 0.14, Uncommon = 0.22, Rare = 0.36, Epic = 0.22, Legendary = 0.06 },
			},
			Weight = 1,
			IconAssetId = "rbxassetid://0",
		},
		-- Run'da çok nadir düşer (~%0.1; Ekin: Mythic item'lar seyrekleşti, 0.2 -> 0.1); mağazada da satılır (Config/Shop chest_mythic).
		chest_mythic = {
			Id = "chest_mythic",
			Rarity = "Mythic",
			Bonus = { Legendary = 0.25, Epic = 1, Rare = 1, Common = 1 },
			Weapon = {
				Chances = { 1, 0.6, 0.25 },
				Rarities = { Common = 0.03, Uncommon = 0.05, Rare = 0.12, Epic = 0.35, Legendary = 0.45 },
			},
			Weight = 0.1,
			IconAssetId = "rbxassetid://0",
		},
	},
}

return settings
