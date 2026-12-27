--!strict
-- Spear of Heaven evrimi: davranış weapon_spear_of_heaven ile aynı modül; öldürdükçe büyüme Config'teki KillRadius'tan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_spear_of_heaven)

return WeaponBase.define({
	Id = "weapon_last_chance",
	Fire = Base.Fire,
})
