--!strict
-- Sadece Studio: istemcinin gördüğü mob durumunu test araçlarına açar.
-- Studio araçları ayrı bir Lua ortamında çalıştığı için controller'a bu BindableFunction ile ulaşılır:
--   Players.LocalPlayer.PlayerScripts.MobSyncDebugCommand:Invoke("state")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local MobRenderer = require(script.Parent.Parent.Controllers.MobRenderer)
local OrbRenderer = require(script.Parent.Parent.Controllers.OrbRenderer)
local MobSyncController = require(script.Parent.Parent.Controllers.MobSyncController)
local PartyController = require(script.Parent.Parent.Controllers.PartyController)
local RunController = require(script.Parent.Parent.Controllers.RunController)
local UIController = require(script.Parent.Parent.Controllers.UIController)
local AchievementController = require(script.Parent.Parent.Controllers.AchievementController)
local GachaController = require(script.Parent.Parent.Controllers.GachaController)
local SoulController = require(script.Parent.Parent.Controllers.SoulController)
local EquipmentController = require(script.Parent.Parent.Controllers.EquipmentController)
local PassiveTreeController = require(script.Parent.Parent.Controllers.PassiveTreeController)
local ShopController = require(script.Parent.Parent.Controllers.ShopController)
local OnboardingController = require(script.Parent.Parent.Controllers.OnboardingController)
local DailyController = require(script.Parent.Parent.Controllers.DailyController)
local ProjectileRenderer = require(script.Parent.Parent.Controllers.ProjectileRenderer)
local Sfx = require(script.Parent.Parent.Util.Sfx)

local command = Instance.new("BindableFunction")
command.Name = "MobSyncDebugCommand"
command.OnInvoke = function(action: string, ...: any): any
	if action == "state" then
		local positions: { [string]: { number } } = {}
		for slot, mob in MobSyncController:GetMobs() do
			if mob.Alive then
				positions[tostring(slot)] = { mob.Uid, mob.Position.X, mob.Position.Y, mob.Position.Z }
			end
		end
		return { Alive = MobSyncController:GetAliveCount(), Positions = positions }
	elseif action == "stats" then
		return MobSyncController:TakeStats()
	elseif action == "hud" then
		return UIController:GetState()
	elseif action == "gacha" then
		return GachaController:GetState()
	elseif action == "souls" then
		return SoulController:GetState()
	elseif action == "equipment" then
		return EquipmentController:GetState()
	elseif action == "shop" then
		return ShopController:GetState()
	elseif action == "onboarding" then
		return OnboardingController:GetState()
	elseif action == "daily" then
		return DailyController:GetState()
	elseif action == "achievements" then
		-- ("achievements", "Achievements" | "Dex"): ekranın görünen hali (sekmeyi de değiştirir)
		return AchievementController:GetState(...)
	elseif action == "autoroll" then
		-- ("autoroll", true/false): otomatik roll düğmesine basmak gibi (ekranı açar)
		GachaController:SetAutoRoll(... == true)
		return GachaController:GetState()
	elseif action == "tree" then
		-- ("tree", düğüm ID'si?): düğümü seçer (verilirse), ekranın durumunu döner
		local id = ...
		if type(id) == "string" then
			PassiveTreeController:Select(id)
		end
		return PassiveTreeController:GetState()
	elseif action == "run" then
		return RunController:GetState()
	elseif action == "party" then
		return PartyController:GetState()
	elseif action == "partyrequest" then
		-- ("partyrequest", eylem, hedef): istemciden gerçek istek gönderir (doğrulama testi için)
		local Remotes = require(game:GetService("ReplicatedStorage").Shared.Net.Remotes)
		Remotes.PartyRequest:FireServer(...)
		return true
	elseif action == "render" then
		return MobRenderer:GetStats()
	elseif action == "orbs" then
		return OrbRenderer:GetStats()
	elseif action == "ui" then
		-- Ekrandaki kart seçim durumu (test için).
		local gui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
		local pick = gui:FindFirstChild("CardPickGui") :: ScreenGui?
		local hud = gui:FindFirstChild("HudGui")
		local cards = {}
		if pick then
			for _, button in pick:GetDescendants() do
				if button:IsA("GuiButton") and button.Visible then
					local name = button:FindFirstChild("NameLabel", true) :: TextLabel?
					local kind = button:FindFirstChild("KindLabel", true) :: TextLabel?
					if name and kind then
						table.insert(cards, `{button.Name}: {name.Text} ({kind.Text})`)
					end
				end
			end
		end
		local level = hud and hud:FindFirstChild("LevelLabel", true) :: TextLabel?
		local waiting = hud and hud:FindFirstChild("WaitingLabel", true) :: TextLabel?
		return {
			PickOpen = pick and pick.Enabled,
			Cards = table.concat(cards, " | "),
			Level = level and level.Text,
			Waiting = waiting and waiting.Visible,
		}
	elseif action == "pick" then
		require(game:GetService("ReplicatedStorage").Shared.Net.Remotes).CardPick:FireServer(...)
		return true
	elseif action == "sounds" then
		return Sfx.GetCounts() -- ses -> kaç kez çaldı
	elseif action == "projectiles" then
		return ProjectileRenderer:TakeStats()
	end
	return nil
end
command.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerScripts")
