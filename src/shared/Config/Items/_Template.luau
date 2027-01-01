--!strict
-- ŞABLON: yeni ekipman için kopyalayın, adını item'ın ID'si yapın (item_<yuva>_<ad>.luau).
-- Stat değerleri item'da yazılmaz: nadirliğine göre StatPool'un ilk statlarından hesaplanır
-- (Config/Equipment, Progression/Equipment). Görünen adı Localization/Strings/Items'a ekleyin.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_template",
	Rarity = "Common", -- tier: item sadece bu nadirlikte çıkar
	Slot = "Ring", -- Config/Equipment Slots'tan biri
	DisplayNameKey = "Item.Template.Name",
	IconAssetId = "rbxassetid://0",
	-- Kask, zırh, eldiven ve çizmede karakterde görünen model (assets/Items/<ModelName>, docs/UI-sozlesmesi.md);
	-- yüzük ve kolyede yazılmaz, karakterde görünmezler. Düşük nadirlikte yazılır ama gösterilmez (VisibleRarities).
	-- ModelName = "Template",
	-- Bu item'da çıkabilecek statlar (her biri Config/Equipment StatRanges'te olmalı).
	-- Nadirlik kaç tane seçileceğini belirler (StatsPerRarity).
	StatPool = { "Damage", "CritChance", "Luck" },
}

return config
