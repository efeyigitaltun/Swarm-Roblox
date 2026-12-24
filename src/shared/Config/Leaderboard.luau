--!strict
-- Lobideki haftalık liderlik tabloları (iş planı F4-2; lobi haritası 2026-12-14). Güneyden avluya
-- giden yolun iki yanında iki pano: solda en uzun hayatta kalma (Endless Night'ta ulaşılan en yüksek
-- dalga), sağda bir run'da en çok öldürülen mob (takımın o run'daki toplam öldürmesi). Hafta
-- Pazartesi 00:00 UTC'de döner; her hafta ayrı bir kapsamdır (scope), eski haftalar silinmez ama
-- gösterilmez. Her tablo oyuncunun bu haftaki en iyi skorunu tutar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.LeaderboardSettings = {
	TopCount = 10, -- her tabloda gösterilen sıra sayısı
	RefreshInterval = 60, -- lobi tabloları kaç sn'de bir yeniler
	-- false: lobide pano çizilmez (skorlar yine yazılır; kesme sırası).
	ShowBoard = true,
	BoardSize = Vector3.new(12.5, 8.3, 0.4), -- yer tutucu pano boyutu (stud); Kasumi'nin pano yüzüyle aynı
	Boards = {
		{
			Id = "Survival",
			Stat = "EndlessWave",
			-- OrderedDataStore adı. Yayınlandıktan sonra değişmez (değişirse tablo sıfırlanır).
			StoreName = "EndlessWeekly_v1",
			MaxValue = 100000, -- bundan büyük değer yazılmaz (hatalı değere karşı)
			-- Pano: Workspace.Lobby.<BoardName> (Kişi 3'ün parçası; ön yüzüne tablo çizilir), yoksa
			-- Position'a yer tutucu konur; ön yüzü Facing yönüne bakar (yola ve doğma noktasına).
			BoardName = "EndlessBoard",
			GuiName = "EndlessBoardGui", -- istemcinin kurduğu SurfaceGui'nin adı
			-- Kasumi'deki "HAYATTA KALMA" panosunun önü (haritanın sabit yazısının ve başlığının önüne çizilir).
			Position = Vector3.new(-66.204, 5.8, 92.612),
			Facing = Vector3.new(0.5, 0, 0.9),
			TitleKey = "UI.Board.Title",
			ValueKey = "UI.Board.Wave",
			EmptyKey = "UI.Board.Empty",
			YouKey = "UI.Board.You",
			YouNoneKey = "UI.Board.YouNone",
		},
		{
			Id = "Kills",
			Stat = "RunKills",
			StoreName = "KillsWeekly_v1",
			MaxValue = 1000000,
			BoardName = "KillsBoard",
			GuiName = "KillsBoardGui",
			-- Kasumi'deki "MOB AVLAMA" panosunun hemen önü.
			Position = Vector3.new(66.204, 5.8, 92.612),
			Facing = Vector3.new(-0.5, 0, 0.9),
			TitleKey = "UI.Board.Kills.Title",
			ValueKey = "UI.Board.Kills.Value",
			EmptyKey = "UI.Board.Kills.Empty",
			YouKey = "UI.Board.Kills.You",
			YouNoneKey = "UI.Board.Kills.YouNone",
		},
	},
}

return settings
