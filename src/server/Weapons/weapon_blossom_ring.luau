--!strict
-- F2-5 evrimi: davranış weapon_petal_blades ile aynı modül; fark sadece Config değerlerinde.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_petal_blades)

return WeaponBase.define({
	Id = "weapon_blossom_ring",
	Fire = Base.Fire,
})
