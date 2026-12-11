--!strict
-- Pasif ağaç kuralları (Config/PassiveTree). Saf modül: sunucu karar verir, istemci aynı sonucu gösterir.
--   Bonuses(unlocked)          açılmış düğümlerin toplam statı ve ek yuvaları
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

export type Bonuses = { Stats: Types.StatBonuses, WeaponSlots: number, SoulSlots: number }

function PassiveTree.Bonuses(unlocked: { string }): Bonuses
	local result: Bonuses = { Stats = {}, WeaponSlots = 0, SoulSlots = 0 }
	for _, id in unlocked do
		local node = byId[id]
		if node then
			for stat, value in node.Stats or {} do
				result.Stats[stat] = (result.Stats[stat] or 0) + value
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

return PassiveTree
