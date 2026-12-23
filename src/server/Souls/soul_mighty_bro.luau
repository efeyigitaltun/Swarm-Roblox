--!strict
-- The Mighty Bro: kendisinin ve yakındaki takım arkadaşlarının hasarını artırır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local BUFF_TIME = 1 -- sn; pasif yarım saniyede bir yeniler, menzilden çıkanda bu sürede kalkar
local BONUSES: Types.StatBonuses =
	{ Damage = (Config.Souls["soul_mighty_bro"].Passive :: Types.SoulPassive).DamageBonus }

return Behaviors.soul({
	Id = "soul_mighty_bro",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end
		for _, player in ctx.GetPlayers() do
			local position = ctx.GetPlayerPosition(player)
			if position then
				local dx, dz = position.X - origin.X, position.Z - origin.Z
				if dx * dx + dz * dz <= passive.Range * passive.Range then
					ctx.BuffPlayer(player, "soul_mighty_bro", BONUSES, BUFF_TIME)
				end
			end
		end
	end,
})
