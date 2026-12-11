--!strict
-- F1-3 Shuriken ve evrimi Shuriken Barrage aynı davranışı paylaşır (_ShurikenFire).
-- En yakın moba doğru yelpaze şeklinde shuriken atar; sekme ProjectileSystem'de yapılır.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local ShurikenFire = require(script.Parent._ShurikenFire)

return WeaponBase.define({
	Id = "weapon_shuriken",
	Fire = ShurikenFire,
})
