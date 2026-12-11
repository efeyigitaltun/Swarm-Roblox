--!strict
-- F1-4 Thunderbolt: yıldırım ve zincir _LightningFire'da; sayılar Config'te.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local LightningFire = require(script.Parent._LightningFire)

return WeaponBase.define({
	Id = "weapon_thunderbolt",
	Fire = LightningFire.Fire,
})
