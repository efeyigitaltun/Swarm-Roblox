--!strict
-- F2-5 evrimi: davranış weapon_aqua_splash ile aynı modül; fark sadece Config değerlerinde.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_aqua_splash)

return WeaponBase.define({
	Id = "weapon_tsunami",
	Fire = Base.Fire,
})
