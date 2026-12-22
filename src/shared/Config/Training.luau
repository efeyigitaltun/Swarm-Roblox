--!strict
-- Lobideki antrenman alanı (TrainingService): dojo bölgesine giren oyuncu boş bir alana ışınlanır,
-- ekrandan istediği silahı ve Soul'u (Q, ulti) seçip kuklada dener. Ödül, XP ve kayıt yoktur.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.TrainingSettings = {
	Enabled = true,
	ZoneId = "zone_dojo", -- Config/Lobby Zones: buraya giren ışınlanır
	DummyMobId = "mob_training_dummy", -- kuklanın vuruş yarıçapı (Config/Mobs)
	-- Alanın zemininin ortası. Lobiden görünmeyecek kadar uzakta; ağ konum sınırı ±4096 stud.
	ArenaPosition = Vector3.new(0, 0, 2500),
	ArenaSize = 120, -- kare zeminin bir kenarı (stud); en uzun silah menzili 65
	SpawnOffset = Vector3.new(0, 0, 22), -- oyuncunun geldiği yer (alanın ortasına göre)
	DummyOffset = Vector3.new(0, 0, 0), -- kuklanın yeri (alanın ortasına göre)
	ReturnOffset = Vector3.new(14, 0, 0), -- çıkınca dojo bölgesinin merkezine göre yer; ZoneRadius'un dışında olmalı
	ReenterDelay = 3, -- sn; ışınlamadan sonra bölge bu süre yeniden ışınlamaz
	DpsWindow = 5, -- sn; DPS son bu kadar sn'nin ortalamasıdır
	StatsInterval = 0.25, -- sn; gösterge bu sıklıkta güncellenir
	-- "Kukla vursun" (oyuncu ekrandan açar): can yenileme, kalkan ve dirilme gibi Soul yetenekleri görülsün.
	DummyHitDamage = 12,
	DummyHitInterval = 1, -- sn
	OncePerRunCooldown = 10, -- sn; run'da bir kez olan ulti alanda yeniden denenebilsin
	DownProtection = 1.5, -- sn; canı biten oyuncu ölmez: canı dolar, bu süre hasar almaz
}

return settings
