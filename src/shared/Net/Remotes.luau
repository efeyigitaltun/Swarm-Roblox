--!strict
-- Tüm RemoteEvent'ler tek yerde. Sunucu yaratır, istemci bekler.
-- Yeni remote eklerken buraya ekleyin; kodda ReplicatedStorage'dan isimle aramayın.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local DEFINITIONS: { [string]: "RemoteEvent" | "UnreliableRemoteEvent" } = {
	MobSnapshot = "UnreliableRemoteEvent", -- toplu mob konumları (kaybolabilir)
	MobEvents = "RemoteEvent", -- doğum / ölüm / temizleme (kaybolmaz)
	DamageNumbers = "UnreliableRemoteEvent", -- sunucu -> istemci: oyuncunun verdiği hasarlar (sadece görsel, kaybolabilir)
	ProjectileEvents = "RemoteEvent", -- mermi doğumu / erken bitişi / alan efekti (sadece görsel)
	OrbEvents = "RemoteEvent", -- XP orb'u doğumu / toplanması (sadece görsel)
	CardOffer = "RemoteEvent", -- sunucu -> istemci: seçilecek kartlar (nil = ekranı kapat)
	CardPick = "RemoteEvent", -- istemci -> sunucu: seçilen kartın sırası (1..CardOptions), başka değer yok
	-- istemci -> sunucu: kart ekranı hakkı "Reroll" | ("Banish", kartın sırası); haklar pasif ağaçtan.
	-- "SceneDone": oyuncu evrim sahnesini atladı, run beklemesin
	CardAction = "RemoteEvent",
	PartyRequest = "RemoteEvent", -- istemci -> sunucu: (eylem adı, hedef UserId?) parti isteği
	PartyState = "RemoteEvent", -- sunucu -> istemci: parti üyeleri, lider, bekleyen davetler
	RunEnded = "RemoteEvent", -- sunucu -> istemci: run sonu özeti (Types.RunSummary)
	ReviveRequest = "RemoteEvent", -- istemci -> sunucu: diril (argüman yok): taş varsa kullanır, yoksa satın alma penceresi
	Notice = "RemoteEvent", -- sunucu -> istemci: kısa bildirim ("UI.Notice.*" anahtarı, argümanlar)
	RollRequest = "RemoteEvent", -- istemci -> sunucu: (banner ID, adet: 1 ya da MultiCount, "Ticket" | "Gold")
	RollResult = "RemoteEvent", -- sunucu -> istemci: roll sonuçları (GachaService.RollResult listesi)
	SoulRequest = "RemoteEvent", -- istemci -> sunucu: ("Equip" | "Unslot" | "Upgrade", Soul ID)
	SoulCast = "RemoteEvent", -- istemci -> sunucu: "Skill" (Q) | "Ultimate" (R) run'da yetenek kullan
	PlayerDash = "RemoteEvent", -- sunucu -> istemci: (bitiş noktası, süre, tepe yüksekliği, havada kayma hızı, sonda durma süresi, yerinde mi durur) Soul atılması
	SoulScene = "RemoteEvent", -- sunucu -> istemci: (Soul ID'si) ulti sahnesi, sadece ultiyi atan görür
	SoulState = "RemoteEvent", -- sunucu -> istemci: sahip olunan Soul'lar, slotlar, kuşanılan, shard'lar
	-- istemci -> sunucu: ("OpenOne" | "OpenAll") | ("Equip" | "Upgrade" | "SellCopy" | "Sell", Seed)
	--   | ("UpgradeWeapon", silah ID'si)
	--   | ("Unequip", yuva) | ("AutoSell", nadirlik | "None")
	EquipmentRequest = "RemoteEvent",
	EquipmentState = "RemoteEvent", -- sunucu -> istemci: item'lar, silah seviyeleri, kuşanılanlar, chest'ler, son açılış
	TreeRequest = "RemoteEvent", -- istemci -> sunucu: (düğüm ID'si) pasif ağaçta aç
	TreeState = "RemoteEvent", -- sunucu -> istemci: açılmış düğümler, etkin silah ve Soul yuvası
	ShopRequest = "RemoteEvent", -- istemci -> sunucu: (ürün ya da Game Pass Key'i) satın alma penceresini aç
	ShopState = "RemoteEvent", -- sunucu -> istemci: alınan ürün sayıları, diriltme taşı, sahip olunan pass'ler
	WeaponRequest = "RemoteEvent", -- istemci -> sunucu: ("Equip", silah ID'si) lobide başlangıç silahını kuşan
	TutorialRequest = "RemoteEvent", -- istemci -> sunucu: "FreeRoll" | "GoPortal" | "Skip" (yeni oyuncu rehberi)
	DailyRequest = "RemoteEvent", -- istemci -> sunucu: "ClaimLogin" | "ClaimQuest" (görev sırası)
	DailyState = "RemoteEvent", -- sunucu -> istemci: giriş serisi, bugünün görevleri, sıfırlanma anı
	CommunityRequest = "RemoteEvent", -- istemci -> sunucu: ("Redeem", kod) | ("ClaimGroup")
	CommunityState = "RemoteEvent", -- sunucu -> istemci: { GroupClaimed, Action?, Result?, Reward? } (CommunityService)
	AchievementRequest = "RemoteEvent", -- istemci -> sunucu: ("Claim", başarım ID'si)
	AchievementState = "RemoteEvent", -- sunucu -> istemci: sayaçlar, alınan başarımlar, Soul dex
	SettingsRequest = "RemoteEvent", -- istemci -> sunucu: (ayar ID'si, sayı | boolean) Ayarlar ekranı (Config/Settings)
	SettingsState = "RemoteEvent", -- sunucu -> istemci: kayıtlı ayarlar { ID -> değer }, profil yüklenince bir kez
	MapSelect = "RemoteEvent", -- istemci -> sunucu: (harita ID'si) lobide run haritasını seç
	RoomState = "RemoteEvent", -- sunucu -> istemci: odadaki herkese oda durumu { Room, Map, Difficulty, Allowed, Started, EndsAt, Owner, Players, Max } (nil = kapat)
	RoomSelect = "RemoteEvent", -- istemci -> sunucu: (oda ID'si, harita ID'si, zorluk ID'si) oda sahibi seçer
	ZoneTeleport = "RemoteEvent", -- istemci -> sunucu: (bölge ID'si) lobide menü düğmesi oyuncuyu bölgeye ışınlar
	RoomStart = "RemoteEvent", -- istemci -> sunucu: (oda ID'si, true = Başlat | false = İptal)
	EndlessSpeedVote = "RemoteEvent", -- istemci -> sunucu: (boolean) Endless Night x2 hız oyu
	ReturnToLobby = "RemoteEvent", -- istemci -> sunucu: run sonu ekranında "Lobiye dön" (beklemeden)
	ClientErrors = "RemoteEvent", -- istemci -> sunucu: { { Message, Source } } istemci hataları (toplu, seyrek)
	ErrorLogRequest = "RemoteEvent", -- istemci -> sunucu: hata özeti iste (sadece test edenler)
	ErrorLogState = "RemoteEvent", -- sunucu -> istemci: { Global = { ErrorLogEntry }, Local = { ErrorLogEntry } }
	TutorialState = "RemoteEvent", -- sunucu -> istemci: rehber adımı, sahip olunan ve kuşanılan silah
	-- istemci -> sunucu, sadece antrenman alanında: ("Weapon", silah ID'si, seviye) | ("Soul", Soul ID'si, Tier;
	-- ID yoksa Soul'suz) | ("DummyHits", açık mı) | ("Reset") | ("Exit")
	TrainingRequest = "RemoteEvent",
	-- sunucu -> istemci: { Weapon, Level, Soul?, SoulTier, DummyHits, Dummy (kuklanın yeri) }; nil = alandan çıktı
	TrainingState = "RemoteEvent",
	TrainingStats = "UnreliableRemoteEvent", -- sunucu -> istemci: (DPS, toplam hasar, en yüksek vuruş), sadece gösterge
	TestGrant = "RemoteEvent", -- istemci -> sunucu: ("Chests" | "Tickets" | "Gold" | "Shards" | "ReviveStones"), sadece test edenler
}

local folder: Instance
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for name, className in DEFINITIONS do
		if folder:FindFirstChild(name) == nil then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

local function get(name: string): any
	return if RunService:IsServer() then folder:FindFirstChild(name) else folder:WaitForChild(name)
end

return {
	MobSnapshot = get("MobSnapshot") :: UnreliableRemoteEvent,
	MobEvents = get("MobEvents") :: RemoteEvent,
	DamageNumbers = get("DamageNumbers") :: UnreliableRemoteEvent,
	ProjectileEvents = get("ProjectileEvents") :: RemoteEvent,
	OrbEvents = get("OrbEvents") :: RemoteEvent,
	CardOffer = get("CardOffer") :: RemoteEvent,
	CardPick = get("CardPick") :: RemoteEvent,
	CardAction = get("CardAction") :: RemoteEvent,
	PartyRequest = get("PartyRequest") :: RemoteEvent,
	PartyState = get("PartyState") :: RemoteEvent,
	RunEnded = get("RunEnded") :: RemoteEvent,
	ReviveRequest = get("ReviveRequest") :: RemoteEvent,
	Notice = get("Notice") :: RemoteEvent,
	RollRequest = get("RollRequest") :: RemoteEvent,
	RollResult = get("RollResult") :: RemoteEvent,
	SoulRequest = get("SoulRequest") :: RemoteEvent,
	SoulCast = get("SoulCast") :: RemoteEvent,
	PlayerDash = get("PlayerDash") :: RemoteEvent,
	SoulScene = get("SoulScene") :: RemoteEvent,
	SoulState = get("SoulState") :: RemoteEvent,
	EquipmentRequest = get("EquipmentRequest") :: RemoteEvent,
	EquipmentState = get("EquipmentState") :: RemoteEvent,
	ShopRequest = get("ShopRequest") :: RemoteEvent,
	ShopState = get("ShopState") :: RemoteEvent,
	TestGrant = get("TestGrant") :: RemoteEvent,
	TrainingRequest = get("TrainingRequest") :: RemoteEvent,
	TrainingState = get("TrainingState") :: RemoteEvent,
	TrainingStats = get("TrainingStats") :: UnreliableRemoteEvent,
	WeaponRequest = get("WeaponRequest") :: RemoteEvent,
	TutorialRequest = get("TutorialRequest") :: RemoteEvent,
	TutorialState = get("TutorialState") :: RemoteEvent,
	DailyRequest = get("DailyRequest") :: RemoteEvent,
	DailyState = get("DailyState") :: RemoteEvent,
	CommunityRequest = get("CommunityRequest") :: RemoteEvent,
	CommunityState = get("CommunityState") :: RemoteEvent,
	AchievementRequest = get("AchievementRequest") :: RemoteEvent,
	AchievementState = get("AchievementState") :: RemoteEvent,
	SettingsRequest = get("SettingsRequest") :: RemoteEvent,
	SettingsState = get("SettingsState") :: RemoteEvent,
	MapSelect = get("MapSelect") :: RemoteEvent,
	RoomState = get("RoomState") :: RemoteEvent,
	RoomSelect = get("RoomSelect") :: RemoteEvent,
	RoomStart = get("RoomStart") :: RemoteEvent,
	ZoneTeleport = get("ZoneTeleport") :: RemoteEvent,
	EndlessSpeedVote = get("EndlessSpeedVote") :: RemoteEvent,
	ReturnToLobby = get("ReturnToLobby") :: RemoteEvent,
	ClientErrors = get("ClientErrors") :: RemoteEvent,
	ErrorLogRequest = get("ErrorLogRequest") :: RemoteEvent,
	ErrorLogState = get("ErrorLogState") :: RemoteEvent,
	TreeRequest = get("TreeRequest") :: RemoteEvent,
	TreeState = get("TreeState") :: RemoteEvent,
}
