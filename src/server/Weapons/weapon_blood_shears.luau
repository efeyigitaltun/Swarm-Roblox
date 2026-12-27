--!strict
-- Grand Shears evrimi: davranış weapon_grand_shears ile aynı modül; kanama Config'teki DotPerSecond'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_grand_shears)

return WeaponBase.define({
	Id = "weapon_blood_shears",
	Fire = Base.Fire,
})
