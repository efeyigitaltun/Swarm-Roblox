--!strict
-- F2-5 evrimi: davranış weapon_sun_axe ile aynı modül; fark sadece Config değerlerinde.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_sun_axe)

return WeaponBase.define({
	Id = "weapon_pride_axe",
	Fire = Base.Fire,
})
