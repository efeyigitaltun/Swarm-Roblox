--!strict
-- Oyuncu ayarlarının kuralı (Config/Settings): geçerli değer hangisi, varsayılanı ne. Sunucu (kayıt) ve istemci ortak kullanır.
local Config = require(script.Parent.Parent.Config)
local Types = require(script.Parent.Parent.Types)

export type Value = number | boolean

local PlayerSettings = {}

local byId: { [string]: Types.PlayerSettingItem } = {}
for _, item in Config.Settings.Items do
	byId[item.Id] = item
end

function PlayerSettings.Default(id: string): Value
	return byId[id].Default
end

-- Geçerli değeri döner (sayı 0..100 tam sayıya çekilir); bilinmeyen ayar ya da yanlış tip nil.
function PlayerSettings.Clean(id: unknown, value: unknown): Value?
	local item = if type(id) == "string" then byId[id] else nil
	if item == nil then
		return nil
	elseif item.Kind == "Toggle" then
		return if type(value) == "boolean" then value else nil
	elseif type(value) ~= "number" or value ~= value then
		return nil
	end
	return math.clamp(math.round(value), 0, 100)
end

return PlayerSettings
