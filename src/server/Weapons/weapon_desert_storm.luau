--!strict
-- F2-5 evrimi: davranış weapon_sand_tornado ile aynı modül; fark sadece Config değerlerinde.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Base = require(script.Parent.weapon_sand_tornado)

return WeaponBase.define({
	Id = "weapon_desert_storm",
	Fire = Base.Fire,
})
