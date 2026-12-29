--!strict
-- Oyun müzikleri (Efe). Sadece istemcide çalar (client MusicController); oyun mantığını etkilemez.
-- Dosyalar Hidora Games grubuna yüklüdür ve hepsi aynı yüksekliktedir (-18 LUFS); başa dönüşleri dosyada
-- hazırlandığı için kesintisiz döner. Id boşsa ("") o müzik sessizce atlanır.
--   Volume       genel müzik yüksekliği. Müzik çok ya da az duyuluyorsa önce bunu değiştirin.
--   DuckVolume   kart seçerken ve düşünce müzik bu kadarına iner (1 = hiç kısılmaz)
--   Crossfade    birden çok müzikli listede (lobi) sıradakine geçişin süresi (sn)
--   BossGap      boss gelince eski müziğin kısılmaya başlamasından boss müziğine kadar geçen süre (sn);
--                BossFadeOut'tan uzun olan kısmı sessizliktir
--   VictoryQuiet ana boss ölünce zafer jingle'ı yalnız duyulsun diye müziğin sustuğu süre (sn; jingle 7,7 sn)
-- Aynı anda tek müzik seçilir: sonuç ekranı (müzik yok, jingle çalar) > boss > Endless Night > run'ın aşaması.
local Types = require(script.Parent.Parent.Types)

local settings: Types.MusicSettings = {
	Enabled = true,
	Volume = 0.18,
	DuckVolume = 0.6,
	DuckTime = 1,
	FadeIn = 2.5,
	FadeOut = 2.5,
	Crossfade = 4,
	BossFadeOut = 0.6,
	BossGap = 1.2,
	VictoryQuiet = 7,

	Tracks = {
		Lobby1 = { Id = "rbxassetid://87370292210237", Volume = 1 }, -- music_lobby_1 (sakin)
		Lobby2 = { Id = "rbxassetid://80857775707327", Volume = 1 }, -- music_lobby_2 (neşeli)
		Castle1 = { Id = "rbxassetid://129529409423980", Volume = 1 }, -- music_castle_1 (110 BPM)
		Castle2 = { Id = "rbxassetid://115989758849043", Volume = 1 }, -- music_castle_2 (140 BPM)
		Castle3 = { Id = "rbxassetid://132964616751021", Volume = 1 }, -- music_castle_3 (150 BPM)
		MidBoss1 = { Id = "rbxassetid://116696371171822", Volume = 1.1 }, -- music_midboss_1
		MidBoss2 = { Id = "rbxassetid://107596831169980", Volume = 1.1 }, -- music_midboss_2
		FinalBoss = { Id = "rbxassetid://90454294968130", Volume = 1.15 }, -- music_finalboss
		Endless = { Id = "rbxassetid://101672534879357", Volume = 1 }, -- music_endless (160 BPM elektronik, 2:48)
	},

	-- Lobide rastgele biriyle başlar, sonra sırayla çalar.
	Lobby = { "Lobby1", "Lobby2" },
	-- Run'ın aşamaları: From = ana boss'un geliş zamanının oranı (0..1), küçükten büyüğe. Oran olduğu için run
	-- süresi değişince (Config/Waves) ayar gerekmez. 6 dakikalık run'da 0.3 = 1:48, 0.75 = 4:30.
	Stages = {
		{ From = 0, Track = "Castle1" },
		{ From = 0.3, Track = "Castle2" },
		{ From = 0.75, Track = "Castle3" },
	},
	-- Endless Night'ın kendi müziği: kale temasından bilerek farklı. Birden çok müzik yazılırsa sırayla çalar.
	Endless = { "Endless" },
	-- Boss ID'si -> müzik; listede olmayan boss türüne göre çalar.
	Bosses = {
		boss_crescent_moon_demon = "MidBoss2",
	},
	MidBoss = "MidBoss1",
	MainBoss = "FinalBoss",
}

return settings
