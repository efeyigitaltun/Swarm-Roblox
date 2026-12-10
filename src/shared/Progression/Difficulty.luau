--!strict
-- Zorluk modu yardımcıları (Config/Difficulty). Saf fonksiyonlar; sunucu ve istemci kullanır.
-- Açılma kuralı: ilk mod baştan açık; bir mod, kendisi veya bir önceki mod bitirilmişse açıktır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local MODES = Config.Difficulty.Modes

local Difficulty = {}

function Difficulty.IndexOf(id: string): number?
	for index, mode in MODES do
		if mode.Id == id then
			return index
		end
	end
	return nil
end

function Difficulty.Get(id: string): Types.DifficultyMode?
	local index = Difficulty.IndexOf(id)
	return if index then MODES[index] else nil
end

function Difficulty.IsUnlocked(cleared: { string }, id: string): boolean
	local index = Difficulty.IndexOf(id)
	if index == nil then
		return false
	end
	if index == 1 or table.find(cleared, id) then
		return true
	end
	return table.find(cleared, MODES[index - 1].Id) ~= nil
end

-- Varsayılan mod (join verisi yoksa): Normal varsa o, yoksa ilk mod.
Difficulty.DEFAULT = if Difficulty.IndexOf("Normal") then "Normal" else MODES[1].Id

-- Sıradaki mod (son moddaysa nil).
function Difficulty.NextOf(id: string): string?
	local index = Difficulty.IndexOf(id)
	local nextMode = index and MODES[index + 1]
	return if nextMode then nextMode.Id else nil
end

-- clearedLists: her oyuncunun bitirdiği modlar. Hepsinde açık olan, istenene en yakın (en fazla
-- istenen kadar zor) modu verir.
function Difficulty.Resolve(requested: string, clearedLists: { { string } }): string
	local index = Difficulty.IndexOf(requested) or 1
	for i = index, 1, -1 do
		local id = MODES[i].Id
		local ok = true
		for _, cleared in clearedLists do
			if not Difficulty.IsUnlocked(cleared, id) then
				ok = false
				break
			end
		end
		if ok then
			return id
		end
	end
	return MODES[1].Id
end

return Difficulty
