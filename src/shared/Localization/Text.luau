--!strict
-- Görünen metin okuma. Anahtar yoksa anahtarın kendisi döner (eksik çeviri ekranda göze batsın diye).
local Strings = require(script.Parent.Strings)

local Text = {}

function Text.Get(key: string): string
	return Strings[key] or key
end

-- Text.Format("UI.Hud.Level", 5) -> "Seviye 5"
function Text.Format(key: string, ...: any): string
	local result = Text.Get(key)
	for i = 1, select("#", ...) do
		-- "%" değer içinde gsub kalıbı sayılmasın ("%16.7" gibi).
		local value = string.gsub(tostring(select(i, ...)), "%%", "%%%%")
		result = string.gsub(result, `\{{i - 1}\}`, value)
	end
	return result
end

return Text
