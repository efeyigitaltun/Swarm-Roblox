--!strict
-- Longinus evrimi: davranış weapon_longinus ile aynı modül; yan kesikler Config'teki SlashDamage'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_longinus)

return WeaponBase.define({
	Id = "weapon_divine_rupture",
	Fire = Base.Fire,
})
