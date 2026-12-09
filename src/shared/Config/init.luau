--!strict
-- Config kayıt defteri: klasördeki tüm içerik modüllerini ID'leriyle yükler.
-- Adı "_" ile başlayan modüller (şablonlar) atlanır.
local Types = require(script.Parent.Types)

local function loadFolder<T>(folder: Instance): { [string]: T }
	local registry: { [string]: T } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 1) ~= "_" then
			local data = (require :: any)(child)
			assert(data.Id == child.Name, `Config ID dosya adıyla aynı olmalı: {child:GetFullName()}`)
			assert(registry[data.Id] == nil, `Tekrarlanan ID: {data.Id}`)
			registry[data.Id] = data
		end
	end
	return registry
end

local Config = {
	Weapons = loadFolder(script.Weapons) :: { [string]: Types.WeaponConfig },
	Souls = loadFolder(script.Souls) :: { [string]: Types.SoulConfig },
	Mobs = loadFolder(script.Mobs) :: { [string]: Types.MobConfig },
}

return Config
