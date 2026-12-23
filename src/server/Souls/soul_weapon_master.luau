--!strict
-- Weapon Master: ninja silahları (evrimleri dahil) daha çok vurur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local MASTERED: { [string]: boolean } = {}
for _, id in { "weapon_shuriken", "weapon_katana", "weapon_kunai" } do
	MASTERED[id] = true
	local evolution = Config.Weapons[id].EvolvesInto
	if evolution then
		MASTERED[evolution] = true
	end
end

return Behaviors.soul({
	Id = "soul_weapon_master",
	DamageDealt = function(_owner, passive, _ctx, _mob, source)
		return if MASTERED[source.SourceId] then 1 + passive.DamageBonus else 1
	end,
})
