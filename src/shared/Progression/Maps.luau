--!strict
-- Harita yardımcıları (Config/Maps). Saf fonksiyonlar; sunucu ve istemci kullanır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local MAPS = Config.Maps.Maps

local Maps = {}

function Maps.IndexOf(id: any): number?
	for index, map in MAPS do
		if map.Id == id then
			return index
		end
	end
	return nil
end

function Maps.Get(id: any): Types.MapConfig?
	local index = Maps.IndexOf(id)
	return if index then MAPS[index] else nil
end

-- Bilinmeyen ya da boş ID varsayılan haritaya düşer.
function Maps.Resolve(id: any): Types.MapConfig
	return Maps.Get(id) or Maps.Get(Config.Maps.Default) :: Types.MapConfig
end

-- Sıradaki harita (seçim düğmesi döngüsü).
function Maps.NextOf(id: any): Types.MapConfig
	local index = Maps.IndexOf(id) or 0
	return MAPS[index % #MAPS + 1]
end

return Maps
