--!strict
-- Nervous Hunter: canı azken kaçınma ve hız kazanır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local BUFF_TIME = 1 -- sn; pasif yarım saniyede bir yeniler, can toparlanınca bu sürede kalkar
local passiveConfig = Config.Souls["soul_nervous_hunter"].Passive :: Types.SoulPassive
local BONUSES: Types.StatBonuses = { DodgeChance = passiveConfig.DodgeChance, MoveSpeed = passiveConfig.MoveSpeed }

return Behaviors.soul({
	Id = "soul_nervous_hunter",
	Passive = function(owner, passive, _tier, ctx, _dt)
		if ctx.GetHealthRatio(owner) < passive.Threshold then
			ctx.BuffPlayer(owner, "soul_nervous_hunter", BONUSES, BUFF_TIME)
		end
	end,
})
