--!strict
-- Cain & Abel evrimi: davranış weapon_cain_abel ile aynı modül; 360 derece salvo Config'teki VolleyInterval'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_cain_abel)

return WeaponBase.define({
	Id = "weapon_sin_virtue",
	Fire = Base.Fire,
})
