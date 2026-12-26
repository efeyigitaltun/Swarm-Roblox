--!strict
-- Pasif ağaç (iş planı F3-6): lobide altınla açılan kalıcı düğümler. Kişi 2 düzenler.
--
-- Ağaç dallardan oluşur. Ortada "Yetenek Ağacı" (bedava, hep açık), dört ana kol:
--   sol = Can, sağ = Hasar, aşağı = Hız, yukarı = Şans. Yan dallar ana kolun bir kademesinden
--   45 derece çapraz çıkar (aynı çeyrekteki çaprazlar paralel, birbirini kesmez).
-- Her dal Tiers kadar kademedir (Hasar I, Hasar II ...). Bir kademe, öncekisi açılınca açılabilir.
-- Ekran başta küçük başlar: sadece açılmış, açılabilir ve onların bir sonrası ("?") görünür.
--
-- Dal alanları (Types.PassiveTreeBranch):
--   Key        düğüm ID'leri "node_<Key>_<kademe>"; yayınlandıktan sonra Key DEĞİŞMEZ, Tiers sadece artar
--   NameKey    görünen ad (Localization/Strings/PassiveTree); ekranda sonuna 1, 2 ... eklenir
--   From / FromTier  hangi dalın hangi kademesinden çıkar (yoksa ortadan); o dal listede önce yazılır
--   Direction  ekranda uzandığı yön; ana kollar Left/Right/Up/Down, yan dallar çapraz;
--              FirstStep ilk kademeyi başka yöne koyar (iki düğüm aynı altıgene düşerse oyun açılışta söyler)
--   BaseCost, CostGrowth  kademe fiyatı = BaseCost x CostGrowth^(kademe-1), yuvarlanır; ya da Costs elle
--   Stats / Perks / WeaponSlots / SoulSlots  KADEME BAŞINA ödül (20 kademe x 0.02 Hasar = +%40)
--   Ids        eski yayınlanmış düğüm ID'leri (oyuncu kayıtları bozulmasın diye)
-- Perks (Types.TreePerk): CardRerolls, CardSkips, CardBanishes (run başına kart ekranı hakları),
--   BonusChestChance (run sonu +1 chest ihtimali), OfflineGoldPerHour, DailyLoginGold, FriendGoldBonus.
-- Silah yuvası: oyuncu 2 ile başlar, her "Silah Yuvası" kademesi +1 (III ... VI). Taban profilde.
-- Bütün sayılar başlangıç değeridir (Ekin ayarlar). Stat tavanları Config/StatRules'ta.
local Types = require(script.Parent.Parent.Types)

-- 20 kademeli dalların varsayılan fiyat artışı: ilk kademeler ucuz, son kademeler çok pahalı (Efe: 1.2 -> 1.35 -> 1.45;
-- 150'den başlayan dalın 10. kademesi ~4.250, 20. kademesi ~175.000 altın).
local GROWTH = 1.45

local settings: Types.PassiveTreeConfig = {
	Branches = {
		-- Ana kollar ------------------------------------------------------------------------------
		{
			Key = "max_health",
			NameKey = "Tree.MaxHealth.Name",
			Tiers = 20,
			Direction = "Left",
			BaseCost = 100,
			CostGrowth = GROWTH,
			Stats = { MaxHealth = 5 },
			Ids = { [1] = "node_vigor" },
		},
		{
			Key = "damage",
			NameKey = "Tree.Damage.Name",
			Tiers = 20,
			Direction = "Right",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { Damage = 0.02 },
			Ids = { [1] = "node_power" },
		},
		{
			Key = "move_speed",
			NameKey = "Tree.MoveSpeed.Name",
			Tiers = 20,
			Direction = "Down",
			BaseCost = 100,
			CostGrowth = GROWTH,
			Stats = { MoveSpeed = 0.01 },
			Ids = { [1] = "node_swift" },
		},
		{
			Key = "luck",
			NameKey = "Tree.Luck.Name",
			Tiers = 20,
			Direction = "Up",
			BaseCost = 120,
			CostGrowth = GROWTH,
			Stats = { Luck = 0.05 },
			Ids = { [1] = "node_fortune" },
		},

		-- Can kolu (sol) --------------------------------------------------------------------------
		{
			Key = "dodge",
			NameKey = "Tree.Dodge.Name",
			Tiers = 20,
			From = "max_health",
			FromTier = 2,
			Direction = "UpLeft",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { DodgeChance = 0.005 },
		},
		{
			Key = "armor",
			NameKey = "Tree.Armor.Name",
			Tiers = 20,
			From = "max_health",
			FromTier = 4,
			Direction = "UpLeft",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { DamageReduction = 0.005 },
		},
		{
			Key = "thorns",
			NameKey = "Tree.Thorns.Name",
			Tiers = 20,
			From = "max_health",
			FromTier = 6,
			Direction = "UpLeft",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { DamageReflect = 0.05 },
		},
		{
			Key = "regen",
			NameKey = "Tree.Regen.Name",
			Tiers = 20,
			From = "max_health",
			FromTier = 2,
			Direction = "DownLeft",
			BaseCost = 120,
			CostGrowth = GROWTH,
			Stats = { HealthRegen = 0.05 },
		},
		{
			Key = "life_steal",
			NameKey = "Tree.LifeSteal.Name",
			Tiers = 20,
			From = "max_health",
			FromTier = 4,
			Direction = "DownLeft",
			BaseCost = 200,
			CostGrowth = GROWTH,
			Stats = { LifeSteal = 0.001 },
		},

		-- Hasar kolu (sağ) ------------------------------------------------------------------------
		{
			Key = "weapon_slot",
			NameKey = "Tree.WeaponSlot.Name",
			Tiers = 4,
			NumberOffset = 2, -- III, IV, V, VI
			From = "damage",
			FromTier = 1,
			Direction = "DownRight",
			BaseCost = 1000,
			CostGrowth = 1,
			Costs = { 1000, 2500, 6000, 15000 },
			WeaponSlots = 1,
			Ids = {
				[1] = "node_weapon_slot_3",
				[2] = "node_weapon_slot_4",
				[3] = "node_weapon_slot_5",
				[4] = "node_weapon_slot_6",
			},
		},
		{
			Key = "crit_chance",
			NameKey = "Tree.CritChance.Name",
			Tiers = 20,
			From = "damage",
			FromTier = 2,
			Direction = "UpRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { CritChance = 0.005 },
			Ids = { [1] = "node_sharp_eye" },
		},
		{
			Key = "attack_speed",
			NameKey = "Tree.AttackSpeed.Name",
			Tiers = 20,
			From = "damage",
			FromTier = 3,
			Direction = "DownRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { AttackSpeed = 0.01 },
		},
		{
			Key = "crit_damage",
			NameKey = "Tree.CritDamage.Name",
			Tiers = 20,
			From = "damage",
			FromTier = 4,
			Direction = "UpRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { CritDamage = 0.025 },
		},
		{
			Key = "boss_damage",
			NameKey = "Tree.BossDamage.Name",
			Tiers = 20,
			From = "damage",
			FromTier = 5,
			Direction = "DownRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { BossDamage = 0.02 },
		},
		{
			-- Tek kademe: mermi sayısı tavanı 2 (Config/StatRules), kartlara da yer kalsın.
			Key = "multishot",
			NameKey = "Tree.Multishot.Name",
			Tiers = 1,
			From = "damage",
			FromTier = 6,
			Direction = "UpRight",
			BaseCost = 75000,
			CostGrowth = 1,
			Stats = { ProjectileCount = 1 },
		},
		{
			Key = "area",
			NameKey = "Tree.Area.Name",
			Tiers = 20,
			From = "damage",
			FromTier = 7,
			Direction = "DownRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { Area = 0.01 },
		},
		{
			-- Tek kademe: sekme tavanı 3 (Config/StatRules).
			Key = "bounce",
			NameKey = "Tree.Bounce.Name",
			Tiers = 1,
			From = "damage",
			FromTier = 8,
			Direction = "UpRight",
			BaseCost = 60000,
			CostGrowth = 1,
			Stats = { Bounces = 1 },
		},

		-- Hız kolu (aşağı) ------------------------------------------------------------------------
		{
			Key = "pickup_range",
			NameKey = "Tree.PickupRange.Name",
			Tiers = 20,
			From = "move_speed",
			FromTier = 2,
			Direction = "DownLeft",
			FirstStep = "Left", -- çapraz komşusu Hareket Hızı 3
			BaseCost = 100,
			CostGrowth = GROWTH,
			Stats = { PickupRange = 0.4 },
		},
		{
			Key = "xp_gain",
			NameKey = "Tree.XpGain.Name",
			Tiers = 20,
			From = "move_speed",
			FromTier = 2,
			Direction = "DownRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { XpGain = 0.01 },
		},

		-- Şans kolu (yukarı) ----------------------------------------------------------------------
		{
			Key = "soul_slot",
			NameKey = "Tree.SoulSlot.Name",
			Tiers = 2,
			NumberOffset = 1, -- II, III
			From = "luck",
			FromTier = 1,
			Direction = "UpLeft",
			BaseCost = 1000,
			CostGrowth = 1,
			Costs = { 1000, 4000 },
			SoulSlots = 1,
			Ids = { [1] = "node_soul_slot_1", [2] = "node_soul_slot_2" },
		},
		{
			Key = "gold_gain",
			NameKey = "Tree.GoldGain.Name",
			Tiers = 20,
			From = "luck",
			FromTier = 2,
			Direction = "UpRight",
			BaseCost = 150,
			CostGrowth = GROWTH,
			Stats = { GoldGain = 0.02 },
		},
		{
			Key = "card_reroll",
			NameKey = "Tree.CardReroll.Name",
			Tiers = 5,
			From = "luck",
			FromTier = 3,
			Direction = "UpLeft",
			BaseCost = 1500,
			CostGrowth = 1,
			Costs = { 1500, 4000, 10000, 25000, 60000 },
			Perks = { CardRerolls = 1 },
		},
		{
			Key = "bonus_chest",
			NameKey = "Tree.BonusChest.Name",
			Tiers = 10,
			From = "luck",
			FromTier = 4,
			Direction = "UpRight",
			BaseCost = 500,
			CostGrowth = 1.5,
			Perks = { BonusChestChance = 0.05 },
		},
		{
			Key = "card_skip",
			NameKey = "Tree.CardSkip.Name",
			Tiers = 3,
			From = "luck",
			FromTier = 5,
			Direction = "UpLeft",
			BaseCost = 1000,
			CostGrowth = 1,
			Costs = { 1000, 3000, 9000 },
			Perks = { CardSkips = 1 },
		},
		{
			Key = "offline_gold",
			NameKey = "Tree.OfflineGold.Name",
			Tiers = 5,
			From = "luck",
			FromTier = 6,
			Direction = "UpRight",
			BaseCost = 800,
			CostGrowth = 2.5,
			Perks = { OfflineGoldPerHour = 40 },
		},
		{
			Key = "card_banish",
			NameKey = "Tree.CardBanish.Name",
			Tiers = 3,
			From = "luck",
			FromTier = 7,
			Direction = "UpLeft",
			BaseCost = 2000,
			CostGrowth = 1,
			Costs = { 2000, 6000, 18000 },
			Perks = { CardBanishes = 1 },
		},
		{
			Key = "friend_bonus",
			NameKey = "Tree.FriendBonus.Name",
			Tiers = 4,
			From = "luck",
			FromTier = 8,
			Direction = "UpRight",
			BaseCost = 600,
			CostGrowth = 2.2,
			Perks = { FriendGoldBonus = 0.05 },
		},
		{
			Key = "daily_gold",
			NameKey = "Tree.DailyGold.Name",
			Tiers = 5,
			From = "luck",
			FromTier = 10,
			Direction = "UpRight",
			BaseCost = 500,
			CostGrowth = 2.2,
			Perks = { DailyLoginGold = 200 },
		},
	},
	-- Yuva tavanları (ağaç + satın alma toplamı bunu geçemez). Silah tavanı Progression.MaxWeapons.
	MaxSoulSlots = 5,
	-- Çevrimdışı altın: en fazla bu kadar saat sayılır; bundan kısa aralar sayılmaz.
	OfflineMaxHours = 12,
	OfflineMinMinutes = 10,
}

return settings
