--!strict
-- Hata kaydı (beta için). Sunucu hataları (ScriptContext.Error), sunucu uyarıları (warn) ve istemci
-- hataları toplanır; aynı hata (sayılar "#" yapılarak) tek satırda sayılır. Her sunucu birikeni
-- FlushInterval'de bir MemoryStore'daki ortak özete yazar; test edenler (Config/Security TesterUserIds,
-- oyunun sahibi, Studio) lobideki test panelinden "Hatalar" ile en sık görülenleri okur.
-- Studio'da özet bellek içidir (MemoryStore'a yazılmaz). Ayrıca: SwarmDebugCommand:Invoke("errors").
local Types = require(script.Parent.Parent.Types)

local settings: Types.ErrorLogSettings = {
	Enabled = true,
	StoreName = "ErrorLog_v1",
	Expiration = 7 * 24 * 3600,
	FlushInterval = 60,
	MaxUnique = 100,
	MaxMessageLength = 300,
	MaxShown = 20,
	IncludeWarnings = true,
	ClientBatch = 5,
	ClientSendInterval = 5,
	ClientMaxPerSession = 30,
	Ignore = {
		"StudioAccessToApisNotAllowed",
		"Roblox API services unavailable",
		"failed due to: Asset type does not match requested type",
		"[ErrorLog]",
	},
}

return settings
