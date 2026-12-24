--!strict
-- Endless Night (iş planı F4-1): her modda ana boss yenilince run bitmez, sonsuz dalgalar başlar ve
-- bir çıkış portalı açılır. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
--   * Dalga = WaveLength sn. Her dalgada mob canı, mobun verdiği hasar ve doğuş hızı artar.
--   * Ödül çarpanı her dalgada (raund) MultiplierPerWave artar: 1. dalga x1, 2. dalga x1.05 ... en fazla MaxMultiplier.
--   * Her CheckpointEvery dalgada checkpoint: o an hayatta olan herkesin ödülü (çarpanıyla) kaydedilir.
--   * Portala ölmeden giren, o ana kadar kazandığı her şeyi güncel çarpanla alır.
--   * Ölen (ve dirilmeyen) son checkpoint'teki ödülünü o checkpoint'in çarpanıyla alır.
--     İlk checkpoint'ten önce ölen, ana boss yenildiği andaki ödülü alır (çarpan 1).
--   Her oyuncu için ayrıdır: takımdan biri çıkınca diğerleri devam eder.
local Types = require(script.Parent.Parent.Types)

local settings: Types.EndlessSettings = {
	Enabled = true,
	WaveSet = "waves_endless", -- Config/Waves: Endless Night'ın mob tablosu (zamanlar Endless başından)
	XpScale = 0, -- Endless Night'ta XP çarpanı: 0 = XP yok (seviye atlanmaz, kart çıkmaz)
	GoldScale = 0, -- Endless Night'ta moblardan düşen altın çarpanı: 0 = altın yok, sadece ödül çarpanı büyür
	WaveLength = 30, -- sn
	CheckpointEvery = 10, -- dalga
	MultiplierPerWave = 0.05, -- dalga (raund) başına ödül çarpanı artışı (x1 -> x1.05 -> x1.1 ...)
	MaxMultiplier = 3, -- ödül çarpanının tavanı (Ekin)
	-- Dalga başına artış (1. dalga = taban; 11. dalgada can x1.8 gibi)
	HealthPerWave = 0.08,
	DamagePerWave = 0.05,
	SpawnRatePerWave = 0.03,
	-- x2 hız: oyuncular HUD'daki düğmeyle oy verir. Açıkken dalga saati FastSpeed kat akar: dalgalar
	-- (WaveLength), checkpoint'ler, güç artışı ve mob doğuşu birlikte hızlanır (canlı mob sınırı aynı).
	-- Portaldan çıkmamış oyuncuların en az FastVoteRatio kadarı isterse açılır (tek kişide hemen).
	FastSpeed = 2,
	FastVoteRatio = 0.5,
	-- Çıkış portalı: haritada bu adda bir BasePart varsa orası; yoksa arenanın doğma noktasına göre
	-- PortalOffset'te yer tutucu portal çizilir.
	PortalName = "ExitPortal",
	PortalOffset = Vector3.new(0, 0, -40),
	PortalRadius = 7, -- stud: portalın yarıçapı; "Çık" istemi bu mesafenin biraz dışından görünür
	PortalPromptHold = 0, -- portalın yanına gelince "Çık"a (E) basınca çıkar; değmek yetmez
}

return settings
