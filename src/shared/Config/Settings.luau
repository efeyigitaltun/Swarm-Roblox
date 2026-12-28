--!strict
-- Oyuncunun Ayarlar ekranında değiştirebildikleri. Seçimler profile yazılır (Schema `Settings`), lobide ve run'da geçerlidir.
--   Kind = "Volume"  0..100 kaydırma çubuğu; 100 = Config/Music ve Config/Sounds'taki yükseklik, 0 = sessiz
--   Kind = "Toggle"  aç / kapat
--   Default          hiç dokunmamış oyuncunun değeri (dokunulmayan ayar profile yazılmaz)
-- Id profilde tutulur, yayınlandıktan sonra değişmez. Ekrandaki sıra listedeki sıradır; adı ve açıklaması
-- Localization `UI.Settings.<Id>.Name` / `.Hint`. Ayarı okuyan kod: istemcide Util/SettingsStore.
local Types = require(script.Parent.Parent.Types)

local settings: Types.PlayerSettingsConfig = {
	VolumeStep = 5, -- kaydırma çubuğunun adımı (yüzde)
	Items = {
		{ Id = "Music", Kind = "Volume", Default = 100 }, -- MusicController
		{ Id = "Sfx", Kind = "Volume", Default = 100 }, -- Util/Sfx (arayüz, silah, Soul ve boss sesleri)
		{ Id = "DamageNumbers", Kind = "Toggle", Default = true }, -- DamageNumberRenderer
		{ Id = "ScreenShake", Kind = "Toggle", Default = true }, -- BossCinematicController (sarsıntı ve beyaz parlama)
		{ Id = "LightEffects", Kind = "Toggle", Default = true }, -- SettingsController (gölgeler, Bloom, güneş huzmeleri)
	},
}

return settings
