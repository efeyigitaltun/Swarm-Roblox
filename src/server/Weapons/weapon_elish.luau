--!strict
-- Enuma evrimi: davranış weapon_enuma ile aynı modül; lazer Config'teki BeamDamage'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_enuma)

return WeaponBase.define({
	Id = "weapon_elish",
	Fire = Base.Fire,
})
