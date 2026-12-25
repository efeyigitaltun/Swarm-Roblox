--!strict
-- Görünen metin okuma. Ana dil İngilizce (Strings/), Türkçe ikinci dil (Translations/tr).
-- Dil istemcide LanguageController'ın kurduğu dildir (oyuncunun Roblox dili); sunucuda varsayılan
-- İngilizcedir ve oyuncuya özel metin için GetFor / FormatFor kullanılır (Player.LocaleId).
-- Anahtar o dilde yoksa İngilizcesi, o da yoksa anahtarın kendisi döner (eksik metin göze batsın).
local Strings = require(script.Parent.Strings)
local Translations = require(script.Parent.Translations)

local Text = {}

Text.SOURCE = "en"
-- Desteklenen diller (ilk = ana dil).
Text.LANGUAGES = { "en", "tr" }

local current = Text.SOURCE
local callbacks: { (language: string) -> () } = {}

-- "tr-tr", "tr" -> "tr"; desteklenmeyen dil -> "en".
function Text.LanguageOf(localeId: string?): string
	local code = string.lower(string.sub(localeId or "", 1, 2))
	return if table.find(Text.LANGUAGES, code) then code else Text.SOURCE
end

function Text.GetLanguage(): string
	return current
end

-- Dili değiştirir ve dinleyenleri çağırır (ekranlar metinlerini yeniden yazar).
function Text.SetLanguage(language: string)
	local code = Text.LanguageOf(language)
	if code == current then
		return
	end
	current = code
	for _, callback in callbacks do
		task.spawn(callback, code)
	end
end

-- Dil değişince çağrılır.
function Text.OnChanged(callback: (language: string) -> ())
	table.insert(callbacks, callback)
end

function Text.GetIn(language: string, key: string): string
	local translated = if language ~= Text.SOURCE then Translations[language] else nil
	return (translated and translated[key]) or Strings[key] or key
end

local function format(text: string, ...: any): string
	local result = text
	for i = 1, select("#", ...) do
		-- "%" değer içinde gsub kalıbı sayılmasın ("%16.7" gibi).
		local value = string.gsub(tostring(select(i, ...)), "%%", "%%%%")
		result = string.gsub(result, `\{{i - 1}\}`, value)
	end
	return result
end

function Text.Get(key: string): string
	return Text.GetIn(current, key)
end

-- Text.Format("UI.Dex.Tier", 5) -> "Level 5"
function Text.Format(key: string, ...: any): string
	return format(Text.Get(key), ...)
end

-- Metin argümanları da anahtar olabilir ("Difficulty.Easy.Name" -> "Kolay"); anahtar değilse
-- (oyuncu adı gibi) kendisi kalır. Sunucudan anahtarla gelen metinler (bildirim, portal) için.
function Text.FormatKeyed(key: string, ...: any): string
	local args = table.pack(...)
	for i = 1, args.n do
		if type(args[i]) == "string" then
			args[i] = Text.Get(args[i])
		end
	end
	return format(Text.Get(key), table.unpack(args, 1, args.n))
end

-- Sunucu: oyuncunun dilinde (Player.LocaleId).
function Text.GetFor(player: Player, key: string): string
	return Text.GetIn(Text.LanguageOf(player.LocaleId), key)
end

function Text.FormatFor(player: Player, key: string, ...: any): string
	return format(Text.GetFor(player, key), ...)
end

-- Dile göre büyük harf: Türkçede i -> İ, ı -> I; ç ğ ö ş ü da büyür (string.upper sadece ASCII).
local TR_UPPER =
	{ ["i"] = "İ", ["ı"] = "I", ["ç"] = "Ç", ["ğ"] = "Ğ", ["ö"] = "Ö", ["ş"] = "Ş", ["ü"] = "Ü" }
function Text.Upper(text: string): string
	local result = text
	for lower, upper in TR_UPPER do
		if lower ~= "i" or current == "tr" then
			result = string.gsub(result, lower, upper)
		end
	end
	return string.upper(result)
end

return Text
