--!strict
-- Oyuncu profil şeması. Bu dosyayı değiştiren HER değişiklikte:
-- 1) SCHEMA_VERSION'ı 1 artırın, 2) Migrations.luau'ya bir adım ekleyin,
-- 3) Default'u güncelleyin. Ayrıntı: .claude/skills/veri-semasi
--
-- Sürümler:
--   v1  ilk şema
--   v2  EquippedWeapon eklendi; yeni hesap başlangıç silahlarına sahip (Config/Account)
--   v3  ClearedDifficulties, v4 OnboardingStep
--   v5  RollTickets (Soul roll bileti)
--   v6  SoulSlots (slotlardaki Soul'lar; kuşanılan Soul bunlardan biri)
--   v7  Chests (açılmamış run chest'leri)
--   v8  EquippedItems (yuva -> item tohumu), AutoSellBelow (otomatik altına çevirme)
--   v9  TreeNodes (açılmış pasif ağaç düğümleri)
--   v10 ReviveStones (diriltme taşı), Purchases (mağaza ürünü -> alınma sayısı)
--   v11 TutorialStep (yeni oyuncu rehberi adımı, Progression/Onboarding)
--   v12 Daily (giriş serisi ve günlük görevler, UTC gün numarası)
--   v13 Stats (hesap ömrü sayaçları), Achievements (ödülü alınan başarımlar), SeenSouls (Soul dex)
--   v14 taban silah yuvası 2 (node_weapon_slot_2 kalktı)
--   v15 LastOnline (çevrimdışı altın için son çevrimiçi zamanı)
--   v16 HiddenSlots (karakterde gizlenen ekipman yuvaları)
--   v17 RedeemedCodes (kullanılan ödül kodları), GroupRewardClaimed (topluluk ödülü)
--   v18 Item.Copies (aynı item'lar tek yuvada birikir), Weapons (silahların kalıcı seviyesi ve kopyaları)
--   v19 ilk 6 eski item kaldırıldı (altın karşılığı verilir)
--   v20 pasif ağaçta 16-20. kademeler ve Kart Atlama dalı kaldırıldı (altını geri verilir)
--   v21 Settings (Ayarlar ekranı)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local Schema = {}

Schema.SCHEMA_VERSION = 21

-- Item kısa formatı: ID + nadirlik + seviye + kimlik (Seed) + yedek kopya. Aynı item profilde bir kez durur.
-- Profilde en fazla Config.Account.MaxItems item tutulur.
-- Günlük görev kaydı: görev ID'si (Config/Daily) + ilerleme + ödül alındı mı.
export type DailyQuestState = { Id: string, Progress: number, Claimed: boolean }
-- Gün = UTC gün numarası (os.time() // 86400, sunucu saati). 0 = hiç.
export type DailyState = {
	LastLoginDay: number, -- giriş ödülünün en son alındığı gün
	Streak: number, -- art arda giriş günü (son alınan gün dahil)
	QuestDay: number, -- Quests'in çekildiği gün
	Quests: { DailyQuestState },
}

export type Item = {
	Id: string, -- "item_ring_xxx"
	Rarity: Types.Rarity,
	Level: number,
	Seed: number, -- tam sayı, profilde tekil: item'ın kimliği
	Copies: number, -- yedek kopyalar (item'ın kendisi hariç); seviye atlarken harcanır
}

export type Profile = {
	SchemaVersion: number,
	Gold: number,
	AccountLevel: number,
	AccountXp: number,
	OwnedWeapons: { string }, -- silah ID'leri
	-- Kalıcı silah seviyesi ve yedek kopyalar (Progression/WeaponLevel); kaydı olmayan silah Seviye 1, kopya 0
	Weapons: { [string]: { Level: number, Copies: number } },
	EquippedWeapon: string, -- run'a bununla girilir; OwnedWeapons içinde
	Souls: { [string]: { Tier: number } }, -- Soul ID -> Tier
	Shards: { [string]: number }, -- nadirlik -> adet
	EquippedSoul: string?, -- aktif tek Soul (stat + yetenek); SoulSlots içinde
	-- Slotlardaki Soul'lar (en fazla UnlockedSlots.Soul). Slotlar güç vermez: sadece kuşanılan çalışır,
	-- diğerleri lobide hızlı değiştirmek için bekler.
	SoulSlots: { string },
	Equipment: { Item },
	EquippedItems: { [string]: number }, -- yuva (Config/Equipment Slots) -> kuşanılan item'ın Seed'i
	HiddenSlots: { [string]: boolean }, -- kuşanılı ama karakterde gösterilmeyen yuvalar
	-- Chest açarken bu nadirliğin ALTINDAKİ item'lar otomatik altına çevrilir (nil = kapalı).
	AutoSellBelow: string?,
	-- Yuva tabanı: başlangıç + satın alma. Etkin yuva = bu + pasif ağaç (Progression/PassiveTree.Slots).
	UnlockedSlots: { Weapon: number, Soul: number },
	TreeNodes: { string }, -- açılmış pasif ağaç düğümleri (Config/PassiveTree)
	ProcessedPurchases: { [string]: boolean }, -- PurchaseId -> true (idempotent)
	Purchases: { [string]: number }, -- mağaza ürünü Key (Config/Shop) -> alınma sayısı (Limit için)
	ReviveStones: number, -- diriltme taşı (mağazadan; run'da ölünce kullanılır, F3-8)
	Pity: { [string]: number }, -- "<banner>:<nadirlik>" -> pity sayacı (Progression/Gacha)
	RollTickets: number, -- Soul roll bileti (Robux ürünleri ve ödüllerle gelir)
	Chests: { [string]: number }, -- açılmamış chest'ler: tip ID (Config/Chests) -> adet
	ClearedDifficulties: { string }, -- zaferle bitirilen zorluk modu ID'leri (sıradakini açar)
	OnboardingStep: number, -- analitik onboarding funnel'ında gönderilen son adım (Core/Analytics)
	TutorialStep: number, -- yeni oyuncu rehberinin adımı (Progression/Onboarding.Steps; 5 = bitti)
	Daily: DailyState, -- giriş serisi ve günlük görevler (DailyService)
	-- Hesap ömrü sayaçları (başarımlar): tür (Types.AchievementKind) -> değer. EndlessWave en yüksek
	-- değerdir, diğerleri toplam. SoulsOwned ve DifficultiesCleared kayıttan türetilir, burada tutulmaz.
	Stats: { [string]: number },
	Achievements: { string }, -- ödülü alınmış başarım ID'leri (Config/Achievements)
	-- Soul dex: run'da takım arkadaşında görülen ama sahip olunmayan Soul ID'leri (sahip olunanlar Souls'ta)
	SeenSouls: { string },
	-- Son çevrimiçi zamanı (sunucunun os.time(), sn; 0 = hiç). Oyundayken dakikada bir yazılır; lobiye
	-- girince aradaki süre pasif ağaç "Çevrimdışı Altın"ı verir (DailyService).
	LastOnline: number,
	RedeemedCodes: { [string]: boolean }, -- kullanılmış ödül kodları (CommunityService); sadece geçerli kodlar yazılır
	GroupRewardClaimed: boolean, -- topluluk (Roblox grubu) ödülü alındı mı
	-- Ayarlar ekranı (Config/Settings): ayar ID'si -> değer; varsayılanda kalan ayar yazılmaz (SettingsService)
	Settings: { [string]: number | boolean },
}

function Schema.Default(): Profile
	return {
		SchemaVersion = Schema.SCHEMA_VERSION,
		Gold = 0,
		AccountLevel = 1,
		AccountXp = 0,
		OwnedWeapons = table.clone(Config.Account.StartingWeapons),
		Weapons = {},
		EquippedWeapon = Config.Account.StartingEquippedWeapon,
		Souls = {},
		Shards = {},
		EquippedSoul = nil,
		SoulSlots = {},
		Equipment = {},
		EquippedItems = {},
		HiddenSlots = {},
		AutoSellBelow = nil,
		UnlockedSlots = { Weapon = 2, Soul = 1 }, -- 2 silah yuvası açık (biri lobide seçilen ilk silah)
		TreeNodes = {},
		ProcessedPurchases = {},
		Purchases = {},
		ReviveStones = 0,
		Pity = {},
		RollTickets = 0,
		Chests = {},
		ClearedDifficulties = {},
		OnboardingStep = 0,
		TutorialStep = 1,
		Daily = { LastLoginDay = 0, Streak = 0, QuestDay = 0, Quests = {} },
		Stats = {},
		Achievements = {},
		SeenSouls = {},
		LastOnline = 0,
		RedeemedCodes = {},
		GroupRewardClaimed = false,
		Settings = {},
	}
end

return Schema
