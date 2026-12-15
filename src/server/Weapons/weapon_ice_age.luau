--!strict
-- F4-4 evrimi Ice Age: davranış weapon_ice_walker ile aynı modül (buz izi + VolleyInterval'lı buz sarkıtları).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_ice_walker)

return WeaponBase.define({
	Id = "weapon_ice_age",
	Fire = Base.Fire,
})
