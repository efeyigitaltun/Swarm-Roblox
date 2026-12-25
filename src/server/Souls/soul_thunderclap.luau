--!strict
-- Thunderclap. Pasif: canı azken saldırı hızı. Q: baktığı yöne atılır, yolundaki herkesi keser; canı azken art arda.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local DashStrike = require(ServerScriptService.Server.Core.DashStrike)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

local BUFF_TIME = 1 -- sn; pasif yarım saniyede bir yeniler, can toparlanınca bu sürede kalkar

local DASH_GAP = 0.35 -- sn; art arda atılmaların arası (yeni konumun sunucuya ulaşma payı dahil)

local passiveConfig = Config.Souls["soul_thunderclap"].Passive :: Types.SoulPassive
local BONUSES: Types.StatBonuses = { AttackSpeed = passiveConfig.AttackSpeed }
local skill = Config.Souls["soul_thunderclap"].Skill :: Types.SoulAbility

local function dash(owner: Player, ctx: Types.Context)
	DashStrike(owner, skill, ctx, ctx.GetSoulState(owner).Source, "ThunderDash")
	SoulSound.Play(owner, "soul_thunderclap", "Dash", ctx)
end

return Behaviors.soul({
	Id = "soul_thunderclap",
	Passive = function(owner, passive, _tier, ctx, _dt)
		if ctx.GetHealthRatio(owner) < passive.Threshold then
			ctx.BuffPlayer(owner, "soul_thunderclap", BONUSES, BUFF_TIME)
		end
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if (state.DashesLeft or 0) > 0 and ctx.Now() >= state.NextDash then
			state.DashesLeft -= 1
			state.NextDash = ctx.Now() + DASH_GAP
			dash(owner, ctx)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local low = ctx.GetHealthRatio(owner) < passiveConfig.Threshold
		state.DashesLeft = (if low then ability.Hits or 1 else 1) - 1
		state.NextDash = ctx.Now() + DASH_GAP
		dash(owner, ctx)
		return true
	end,
})
