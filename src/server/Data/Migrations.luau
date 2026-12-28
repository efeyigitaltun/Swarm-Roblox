--!strict
-- Profil migration'ları. Migrations[n], n sürümündeki profili n+1 sürümüne taşır.
-- Eski adımlar ASLA silinmez veya değiştirilmez; sadece yenisi eklenir.
-- Her adım idempotent olmalı (iki kez çalışsa da bozmamalı).
local Schema = require(script.Parent.Schema)

type Step = (profile: any) -> ()

local Migrations: { [number]: Step } = {
	-- v1 -> v2: kuşanılı silah ve başlangıç silahları. Değerler bu sürümün değerleridir ve
	-- Config değişse de burada değişmez (eski adım hep aynı sonucu vermeli).
	[1] = function(profile)
		profile.OwnedWeapons = profile.OwnedWeapons or {}
		for _, weaponId in { "weapon_kunai", "weapon_spirit_pulse" } do
			if table.find(profile.OwnedWeapons, weaponId) == nil then
				table.insert(profile.OwnedWeapons, weaponId)
			end
		end
		if type(profile.EquippedWeapon) ~= "string" then
			profile.EquippedWeapon = "weapon_kunai"
		end
	end,
	-- v2 -> v3: zorluk modu ilerlemesi (bitirilen modlar). Eski hesaplar hiçbir modu bitirmemiş sayılır.
	[2] = function(profile)
		if type(profile.ClearedDifficulties) ~= "table" then
			profile.ClearedDifficulties = {}
		end
	end,
	-- v3 -> v4: analitik onboarding adımı. Eski hesaplar 0'dan başlar (AnalyticsService zaten
	-- daha önce kaydedilmiş adımları yok sayar).
	[3] = function(profile)
		if type(profile.OnboardingStep) ~= "number" then
			profile.OnboardingStep = 0
		end
	end,
	-- v4 -> v5: Soul roll bileti. Pity anahtarları "<banner>:<nadirlik>" biçimine geçti; eski şemada
	-- Pity hiç yazılmadığı için taşınacak sayaç yok.
	[4] = function(profile)
		if type(profile.RollTickets) ~= "number" then
			profile.RollTickets = 0
		end
		if type(profile.Pity) ~= "table" then
			profile.Pity = {}
		end
	end,
	-- v5 -> v6: Soul slotları. Kuşanılmış bir Soul varsa ilk slota konur.
	[5] = function(profile)
		if type(profile.SoulSlots) ~= "table" then
			profile.SoulSlots = {}
			if type(profile.EquippedSoul) == "string" then
				table.insert(profile.SoulSlots, profile.EquippedSoul)
			end
		end
	end,
	-- v6 -> v7: açılmamış chest'ler.
	[6] = function(profile)
		if type(profile.Chests) ~= "table" then
			profile.Chests = {}
		end
	end,
	-- v7 -> v8: kuşanılan ekipman (yuva -> Seed). AutoSellBelow nil (kapalı) kalır.
	[7] = function(profile)
		if type(profile.EquippedItems) ~= "table" then
			profile.EquippedItems = {}
		end
		if type(profile.Equipment) ~= "table" then
			profile.Equipment = {}
		end
	end,
	-- v8 -> v9: pasif ağaç.
	[8] = function(profile)
		if type(profile.TreeNodes) ~= "table" then
			profile.TreeNodes = {}
		end
	end,
	-- v9 -> v10: diriltme taşı ve mağaza alım sayıları.
	[9] = function(profile)
		if type(profile.Purchases) ~= "table" then
			profile.Purchases = {}
		end
		if type(profile.ReviveStones) ~= "number" then
			profile.ReviveStones = 0
		end
	end,
	-- v10 -> v11: yeni oyuncu rehberi. Daha önce run oynamış ya da Soul çekmiş oyuncu rehberi
	-- görmez (bitti = 5); diğerleri baştan başlar (1).
	[10] = function(profile)
		if type(profile.TutorialStep) ~= "number" then
			local played = (profile.OnboardingStep or 0) >= 2 or next(profile.Souls or {}) ~= nil
			profile.TutorialStep = if played then 5 else 1
		end
	end,
	-- v11 -> v12: günlük ödül ve görevler. Herkes seriye sıfırdan başlar; görevler ilk girişte çekilir.
	[11] = function(profile)
		if type(profile.Daily) ~= "table" then
			profile.Daily = { LastLoginDay = 0, Streak = 0, QuestDay = 0, Quests = {} }
		end
	end,
	-- v12 -> v13: başarımlar ve Soul dex. Sayaçlar 0'dan başlar (geçmiş run'lar kayıtlı değil);
	-- sahip olunan Soul'lar ve bitirilen modlar kayıttan sayıldığı için o başarımlar hemen ilerler.
	[12] = function(profile)
		if type(profile.Stats) ~= "table" then
			profile.Stats = {}
		end
		if type(profile.Achievements) ~= "table" then
			profile.Achievements = {}
		end
		if type(profile.SeenSouls) ~= "table" then
			profile.SeenSouls = {}
		end
	end,
	-- v13 -> v14: oyuncu 2 silah yuvasıyla başlar (biri lobide seçilen ilk silah); ağaç 3..6'yı verir.
	-- "node_weapon_slot_2" ağaçtan kalktı: açan oyuncunun düğümü silinir, ödediği 500 altın geri verilir
	-- (toplam yuva aynı kalır: taban 2 + kalan düğümler).
	[13] = function(profile)
		if type(profile.UnlockedSlots) == "table" then
			profile.UnlockedSlots.Weapon = math.max(tonumber(profile.UnlockedSlots.Weapon) or 1, 2)
		end
		if type(profile.TreeNodes) == "table" then
			local index = table.find(profile.TreeNodes, "node_weapon_slot_2")
			if index then
				table.remove(profile.TreeNodes, index)
				profile.Gold = (tonumber(profile.Gold) or 0) + 500
			end
		end
	end,
	-- v14 -> v15: çevrimdışı altın için son çevrimiçi zamanı. Eski hesaplar 0 başlar (ilk girişte
	-- geçmişe dönük altın verilmez, sadece bundan sonraki aralar sayılır).
	[14] = function(profile)
		if type(profile.LastOnline) ~= "number" then
			profile.LastOnline = 0
		end
	end,
	-- v15 -> v16: karakterde gizlenen ekipman yuvaları. Eski hesapta hepsi görünür.
	[15] = function(profile)
		if type(profile.HiddenSlots) ~= "table" then
			profile.HiddenSlots = {}
		end
	end,
	-- v16 -> v17: ödül kodları ve topluluk ödülü. Eski hesaplar hiçbirini almamış başlar.
	[16] = function(profile)
		if type(profile.RedeemedCodes) ~= "table" then
			profile.RedeemedCodes = {}
		end
		if type(profile.GroupRewardClaimed) ~= "boolean" then
			profile.GroupRewardClaimed = false
		end
	end,
	-- v17 -> v18: aynı item'lar tek yuvada birikir, seviye atlamak kopya ister. Aynı ID ve nadirlikteki item'lardan
	-- en yüksek seviyelisi kalır, diğerleri ona kopya olur; onların yükseltmesine harcanan altın geri verilir.
	-- Fiyatlar bu sürümün değerleridir (50 x nadirlik x 1.35^(seviye-1)). Silahların kalıcı seviyesi 1'den başlar.
	[17] = function(profile)
		if type(profile.Weapons) ~= "table" then
			profile.Weapons = {}
		end
		local price = { Common = 1, Rare = 2, Epic = 4, Legendary = 8, Mythic = 15 }
		local refund = 0
		local kept: { [string]: any } = {}
		local moved: { [number]: number } = {} -- silinen item'ın Seed'i -> kalanınki
		local items = if type(profile.Equipment) == "table" then profile.Equipment else {}
		table.sort(items, function(a, b)
			return if a.Level ~= b.Level then a.Level > b.Level else a.Seed < b.Seed
		end)
		local merged = {}
		for _, item in items do
			item.Copies = tonumber(item.Copies) or 0
			local key = `{item.Id}:{item.Rarity}`
			local best = kept[key]
			if best == nil then
				kept[key] = item
				table.insert(merged, item)
				continue
			end
			best.Copies += 1 + item.Copies
			moved[item.Seed] = best.Seed
			for level = 1, item.Level - 1 do
				refund += math.floor(50 * (price[item.Rarity] or 1) * 1.35 ^ (level - 1) + 0.5)
			end
		end
		profile.Equipment = merged
		if type(profile.EquippedItems) == "table" then
			for slot, seed in table.clone(profile.EquippedItems) do
				profile.EquippedItems[slot] = moved[seed] or seed
			end
		end
		profile.Gold = (tonumber(profile.Gold) or 0) + refund
	end,
	-- v18 -> v19: ilk 6 item (60 yeni item'dan önceki yer tutucular) oyundan kaldırıldı. Sahibi satış değerini
	-- (kopyaları dahil) ve yükseltmeye harcadığı altının tamamını alır; kuşanılıysa yuvası boşalır.
	-- Fiyatlar bu sürümün değerleridir (satış + 50 x nadirlik x 1.35^(seviye-1)).
	[18] = function(profile)
		local removed = {
			item_head_scout_hood = true,
			item_body_wanderer_coat = true,
			item_hands_ember_gloves = true,
			item_feet_wind_boots = true,
			item_ring_fox_ring = true,
			item_amulet_moon_charm = true,
		}
		local sell = { Common = 5, Rare = 15, Epic = 50, Legendary = 200, Mythic = 800 }
		local price = { Common = 1, Rare = 2, Epic = 4, Legendary = 8, Mythic = 15 }
		local refund = 0
		local kept = {}
		local gone: { [number]: boolean } = {} -- silinen item'ların Seed'i
		for _, item in if type(profile.Equipment) == "table" then profile.Equipment else {} do
			if not removed[item.Id] then
				table.insert(kept, item)
				continue
			end
			gone[item.Seed] = true
			refund += (sell[item.Rarity] or 5) * (1 + (tonumber(item.Copies) or 0))
			for level = 1, (tonumber(item.Level) or 1) - 1 do
				refund += math.floor(50 * (price[item.Rarity] or 1) * 1.35 ^ (level - 1) + 0.5)
			end
		end
		profile.Equipment = kept
		if type(profile.EquippedItems) == "table" then
			for slot, seed in table.clone(profile.EquippedItems) do
				if gone[seed] then
					profile.EquippedItems[slot] = nil
				end
			end
		end
		profile.Gold = (tonumber(profile.Gold) or 0) + refund
	end,
	-- v19 -> v20: pasif ağacın 20 kademeli dalları 15 kademeye indi, Kart Atlama dalı kalktı. Kalkan düğümler
	-- kayıttan silinir, altını geri verilir. Kayıtta ödenen fiyat yok: son fiyat (150 x 1.45^(kademe-1) gibi,
	-- 50'ye yuvarlı) verilir; eski sürümde ucuza alan fazlasını alır, kimse eksik almaz.
	[19] = function(profile)
		if type(profile.TreeNodes) ~= "table" then
			return
		end
		local base: { [string]: number } = {
			max_health = 100,
			damage = 150,
			move_speed = 100,
			luck = 120,
			dodge = 150,
			armor = 150,
			thorns = 150,
			regen = 120,
			life_steal = 200,
			crit_chance = 150,
			attack_speed = 150,
			crit_damage = 150,
			boss_damage = 150,
			area = 150,
			pickup_range = 100,
			xp_gain = 150,
			gold_gain = 150,
		}
		local price: { [string]: number } = {
			node_card_skip_1 = 1000,
			node_card_skip_2 = 3000,
			node_card_skip_3 = 9000,
		}
		for key, cost in base do
			for tier = 16, 20 do
				price[`node_{key}_{tier}`] = math.floor(cost * 1.45 ^ (tier - 1) / 50 + 0.5) * 50
			end
		end
		local refund = 0
		local kept = {}
		for _, id in profile.TreeNodes do
			if price[id] then
				refund += price[id]
			else
				table.insert(kept, id)
			end
		end
		profile.TreeNodes = kept
		profile.Gold = (tonumber(profile.Gold) or 0) + refund
	end,
	-- v20 -> v21: Ayarlar ekranı. Eski hesaplar bütün ayarlarda varsayılanla başlar.
	[20] = function(profile)
		if type(profile.Settings) ~= "table" then
			profile.Settings = {}
		end
	end,
}

-- Profili yerinde günceller. steps/target sadece test içindir (varsayılan: gerçek adımlar ve
-- Schema.SCHEMA_VERSION). Profil hedeften yeniyse (daha yeni bir sunucu sürümü yazmış) hata verir:
-- eski kod yeni veriyi bozmasın.
local function migrate(profile: any, steps: { [number]: Step }?, target: number?): Schema.Profile
	local list = steps or Migrations
	local goal = target or Schema.SCHEMA_VERSION
	local version = profile.SchemaVersion or 1
	assert(version <= goal, `Profil sürümü ({version}) bu sunucudan ({goal}) yeni`)
	while version < goal do
		local step = list[version]
		assert(step, `Eksik migration: {version} -> {version + 1}`)
		step(profile)
		version += 1
		profile.SchemaVersion = version
	end
	return profile :: Schema.Profile
end

return migrate
