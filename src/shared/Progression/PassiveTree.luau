--!strict
-- Pasif ağaç kuralları (Config/PassiveTree). Saf modül: sunucu karar verir, istemci aynı sonucu gösterir.
--   Bonuses(unlocked)          açılmış düğümlerin toplam statı, ek yuvaları ve stat dışı ödülleri (Perks)
--   Perk(unlocked, perk)       tek bir stat dışı ödülün toplamı (kart hakları, çevrimdışı altın ...)
--   Visibility(unlocked, id)   ekranda görünür mü: başta küçük ağaç, açtıkça büyür
--   Slots(unlockedSlots, nodes) etkin silah ve Soul yuvası (profil tabanı + ağaç, tavanlı)
--   CanUnlock(unlocked, id)    düğüm açılabilir mi (altın hariç)
local Config = require(script.Parent.Parent.Config)
local Types = require(script.Parent.Parent.Types)

local PassiveTree = {}

local byId: { [string]: Types.PassiveTreeNode } = {}
for _, node in Config.PassiveTree.Nodes do
	byId[node.Id] = node
end

function PassiveTree.Node(id: string): Types.PassiveTreeNode?
	return byId[id]
end

export type Bonuses = {
	Stats: Types.StatBonuses,
	Perks: { [Types.TreePerk]: number },
	WeaponSlots: number,
	SoulSlots: number,
}

function PassiveTree.Bonuses(unlocked: { string }): Bonuses
	local result: Bonuses = { Stats = {}, Perks = {}, WeaponSlots = 0, SoulSlots = 0 }
	for _, id in unlocked do
		local node = byId[id]
		if node then
			for stat, value in node.Stats or {} do
				result.Stats[stat] = (result.Stats[stat] or 0) + value
			end
			for perk, value in node.Perks or {} do
				result.Perks[perk] = (result.Perks[perk] or 0) + value
			end
			result.WeaponSlots += node.WeaponSlots or 0
			result.SoulSlots += node.SoulSlots or 0
		end
	end
	return result
end

-- Etkin yuvalar: profildeki taban (başlangıç + Robux ürünü) + ağaç + Game Pass (extraSoul), tavanlarla.
function PassiveTree.Slots(
	unlockedSlots: { Weapon: number, Soul: number },
	nodes: { string },
	extraSoul: number?
): (number, number)
	local bonuses = PassiveTree.Bonuses(nodes)
	local weapon = math.min(unlockedSlots.Weapon + bonuses.WeaponSlots, Config.Progression.MaxWeapons)
	local soul = math.min(unlockedSlots.Soul + bonuses.SoulSlots + (extraSoul or 0), Config.PassiveTree.MaxSoulSlots)
	return weapon, soul
end

-- "Owned" | "Locked" (önkoşul eksik) | "Unknown"; açılabilirse nil.
function PassiveTree.CanUnlock(unlocked: { string }, id: string): string?
	local node = byId[id]
	if node == nil then
		return "Unknown"
	end
	if table.find(unlocked, id) then
		return "Owned"
	end
	for _, required in node.Requires do
		if table.find(unlocked, required) == nil then
			return "Locked"
		end
	end
	return nil
end

-- Kademe numarası Roma rakamıyla (1 -> I, 14 -> XIV). Ekrandaki ad: "<dal adı> <numara>".
local ROMAN_VALUES = { 10, 9, 5, 4, 1 }
local ROMAN_DIGITS = { "X", "IX", "V", "IV", "I" }
function PassiveTree.Roman(number: number): string
	local parts = {}
	local rest = math.max(math.floor(number), 0)
	for i, value in ROMAN_VALUES do
		while rest >= value do
			table.insert(parts, ROMAN_DIGITS[i])
			rest -= value
		end
	end
	return table.concat(parts)
end

-- Dalın kaç kademesi var (tek kademeli dallarda numara yazılmaz).
local branchTiers: { [string]: number } = {}
for _, branch in Config.PassiveTree.Branches do
	branchTiers[branch.Key] = branch.Tiers
end
function PassiveTree.BranchTiers(key: string): number
	return branchTiers[key] or 1
end

function PassiveTree.Perk(unlocked: { string }, perk: Types.TreePerk): number
	local total = 0
	for _, id in unlocked do
		local node = byId[id]
		local perks = node and node.Perks
		if perks then
			total += perks[perk] or 0
		end
	end
	return total
end

-- Ekranda görünürlük (sadece gösterim; açma kuralı CanUnlock):
--   "Owned" açılmış, "Available" açılabilir, "Teaser" bir sonraki adım ("?" olarak görünür), "Hidden" gizli.
function PassiveTree.Visibility(unlocked: { string }, id: string): string
	local reason = PassiveTree.CanUnlock(unlocked, id)
	if reason == "Owned" then
		return "Owned"
	elseif reason == nil then
		return "Available"
	end
	local node = byId[id]
	if node == nil then
		return "Hidden"
	end
	for _, required in node.Requires do
		if table.find(unlocked, required) == nil and PassiveTree.CanUnlock(unlocked, required) ~= nil then
			return "Hidden"
		end
	end
	return "Teaser"
end

return PassiveTree
