--!strict
-- F1-4: Thunderbolt ve evrimi Storm Cloud aynı atışı paylaşır (_LightningFire); farkları Config'te.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local LightningFire = require(script.Parent._LightningFire)

return WeaponBase.define({
	Id = "weapon_thunderbolt",
	Fire = LightningFire,
})
