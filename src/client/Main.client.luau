--!strict
-- İstemcinin tek giriş noktası. Controller'lar sabit sırayla başlatılır.
local Controllers = script.Parent:WaitForChild("Controllers")

local CONTROLLER_ORDER = {
	"ErrorReportController", -- en önce: diğer controller'ların hatalarını da yakalasın
	"LanguageController", -- önce dil: diğer ekranlar ilk yazılarını doğru dilde yazsın
	"MobSyncController", -- önce ağ: diğerleri mob verisini okur
	"UIController",
	"PartyController",
	"GachaController",
	"SoulController",
	"EquipmentController",
	"ChestController", -- sandık açma ekranı (lobi)
	"PassiveTreeController",
	"ShopController",
	"DailyController", -- günlük ödül ve görevler (lobi)
	"AchievementController", -- başarımlar ve Soul dex ekranı (lobi)
	"LeaderboardController", -- lobideki haftalık Endless Night tablosu
	"LobbyMapController", -- lobi haritasının binalarını istemcide mesh'le kurar (Kasumi)
	"LobbyMistController", -- lobi sisi ve zirve bulutları yavaşça süzülür
	"LobbySkyController", -- lobide Fire Force güneşi (gündüz) ve ay ışığı huzmeleri (gece)
	"LobbySceneController", -- lobide yüzen koi balıkları, gökyüzü bulutları ve giriş kamerası
	"MapEffectsController", -- run haritasının canlı efektleri: su, su halkaları, sınır parıltısı (Kızıl Gelgit)
	"SettingsController", -- Ayarlar ekranı (lobi ve run): sesler, hasar sayıları, sarsıntı, ışık efektleri
	"RoomController", -- lobi odası penceresi (oda sahibi harita ve zorluk seçer)
	"TrainingController", -- antrenman alanının ekranı: silah seçimi, DPS göstergesi (lobi)
	"OnboardingController", -- yeni oyuncu rehberi (lobi)
	"TestController",
	"RunController",
	"DashController", -- Soul atılmaları (karakterin kısa, akıcı taşınması)
	"SoulSceneController", -- Mythic ulti sahnesi (sadece ultiyi atan görür)
	"MobRenderer",
	"BossCinematicController", -- boss giriş ve ölüm sinematiği (MobRenderer'dan bossun modelini kullanır)
	"DamageNumberRenderer", -- mobların üstündeki hasar sayıları (MobRenderer'dan model yüksekliğini okur)
	"ProjectileRenderer",
	"OrbRenderer",
	"MusicController", -- lobi, run, boss ve Endless Night müzikleri
	"SoundController", -- en son: bütün ekranların düğme ve panellerine ses bağlar
}

-- Bir controller hata verirse diğerleri yine başlar (ör. bir UI hatası mob çizimini durdurmasın).
-- Hata F9 konsolunda "[Client] <ad> ..." olarak görünür.
local loaded = {}
local failed = 0
for _, name in CONTROLLER_ORDER do
	local module = Controllers:WaitForChild(name)
	local ok, err = pcall(function()
		local controller = (require :: any)(module)
		controller:Init()
		table.insert(loaded, controller)
	end)
	if not ok then
		failed += 1
		warn(`[Client] {name} başlatılamadı: {err}`)
	end
end

for _, controller in loaded do
	task.spawn(function()
		controller:Start()
	end)
end

if failed == 0 then
	print("[Client] Tüm controller'lar hazır")
else
	warn(`[Client] {failed} controller başlatılamadı`)
end
