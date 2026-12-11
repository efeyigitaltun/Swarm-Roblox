--!strict
-- Haftalık Endless Night liderlik tablosu (iş planı F4-2): oyuncunun bu hafta Endless Night'ta
-- ulaştığı en yüksek dalga. Hafta Pazartesi 00:00 UTC'de döner; her hafta ayrı bir kapsamdır (scope),
-- eski haftalar silinmez ama gösterilmez.
local Types = require(script.Parent.Parent.Types)

local settings: Types.LeaderboardSettings = {
	-- OrderedDataStore adı. Yayınlandıktan sonra değişmez (değişirse tablo sıfırlanır).
	StoreName = "EndlessWeekly_v1",
	TopCount = 10, -- tabloda gösterilen sıra sayısı
	RefreshInterval = 60, -- lobi tabloyu kaç sn'de bir yeniler
	MaxWave = 100000, -- bundan büyük dalga yazılmaz (hatalı değere karşı)
	-- Lobideki tablo: Workspace.Lobby.<BoardName> (Kişi 3'ün parçası; ön yüzüne tablo çizilir).
	-- Yoksa BoardPosition'a yer tutucu bir pano konur. ShowBoard = false: pano hiç çizilmez (kesme sırası).
	ShowBoard = true,
	BoardName = "EndlessBoard",
	BoardPosition = Vector3.new(0, 7, -48),
	BoardSize = Vector3.new(16, 12, 1),
}

return settings
