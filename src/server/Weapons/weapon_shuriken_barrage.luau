--!strict
-- F1-3 evrimi Shuriken Barrage: Shuriken ile aynı atış; Config'te Bounces = -1 ve Duration ile
-- shuriken'ler süre dolana kadar sınırsız seker.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local ShurikenFire = require(script.Parent._ShurikenFire)

return WeaponBase.define({
	Id = "weapon_shuriken_barrage",
	Fire = ShurikenFire,
})
