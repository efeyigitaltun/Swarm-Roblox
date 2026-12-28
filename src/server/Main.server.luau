--!strict
-- Sunucunun tek giriş noktası. Servisler burada, sabit sırayla başlatılır.
-- Yeni servis eklerken SERVICE_ORDER listesine ekleyin.
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService.Server
local Services = Server.Services

-- İçerik önce yüklenir: hatalı bir Config veya eksik davranış modülü oyunu burada durdurur.
require(Server.Core.Content)
print("[Server] İçerik yüklendi")

local SERVICE_ORDER = {
	"DataService", -- önce veri: diğer servisler profile ihtiyaç duyar
	"SettingsService", -- Ayarlar ekranı: oyuncunun seçimleri profilde
	"PlayerCollisionService", -- oyuncular birbirinin içinden geçer (çarpışma grubu)
	"AvatarVoiceService", -- hasar sesi: oyuncunun Roblox karakterine göre
	"ComplianceService", -- PolicyService: ücretli rastgele ürün kısıtı (Gacha ve mağaza okur)
	"ShopService",
	"GachaService",
	"SwarmService",
	"StatService", -- SwarmService'e stat sağlayıcısını kurar
	"SoulService", -- StatService'ten sonra: kuşanılan Soul'un statı ve run'daki yeteneği
	"EquipmentService", -- StatService'ten sonra: kuşanılan ekipmanın statları
	"PassiveTreeService", -- StatService'ten sonra: ağaç statları; yuvalar Soul ve kart seçimine
	"TestService", -- test paneli (sadece Studio, oyunun sahibi ve TesterUserIds)
	"ProgressionService", -- SwarmService'ten sonra: XP ve stat bağlantılarını ona kurar
	"MapService", -- haritaları depoya alır; MatchService run haritasını etkinleştirir
	"SkyService", -- gökyüzü: lobide mavi, run'da haritanınki (Config/Skies)
	"MatchService", -- run sunucusu: run'ı başlatır
	"PartyService", -- lobi: parti davetleri (LobbyService'ten önce)
	"LobbyService", -- lobi sunucusu: portallar ve teleport
	"TrainingService", -- LobbyService'ten sonra: dojo bölgesi ve antrenman alanı (sadece lobi)
	"LeaderboardService", -- MatchService'ten sonra: Endless Night dalgası haftalık tabloya
	"DailyService", -- MatchService, EquipmentService ve GachaService'ten sonra: günlük ödül ve görevler
	"AchievementService", -- DailyService'ten sonra: başarım ilerlemesi ve Soul dex (ödülü Daily ile aynı yoldan)
	"CommunityService", -- DailyService'ten sonra: ödül kodları ve topluluk ödülü (ödülü Daily ile aynı yoldan)
	"OnboardingService", -- LobbyService ve EquipmentService'ten sonra: yeni oyuncu rehberi, silah kuşanma
	"ErrorLogService", -- hata kaydı (TestService'ten sonra: panel sadece test edenlere)
	"SecurityService", -- EN SONDA: korumasız kalan remote'ları yakalar (diğerleri Guard'ı önce çağırır)
}

local loaded = {}
for _, name in SERVICE_ORDER do
	local module = Services:FindFirstChild(name)
	assert(module and module:IsA("ModuleScript"), `Servis bulunamadı: {name}`)
	local service = (require :: any)(module)
	service:Init()
	table.insert(loaded, service)
	print(`[Server] {name} Init`)
end

for _, service in loaded do
	task.spawn(function()
		service:Start()
	end)
	print(`[Server] {service.Name} Start`)
end

print("[Server] Tüm servisler hazır")
