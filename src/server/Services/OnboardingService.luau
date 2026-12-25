--!strict
-- Yeni oyuncu rehberi (iş planı F3-9) ve lobide silah kuşanma.
-- Adımlar (Progression/Onboarding, profilde TutorialStep): silah kuş -> bedava roll (en az
-- Config.Onboarding.FreeRollMinRarity) -> kısa Easy run -> chest aç -> bitti. Run adımı ve ilk run'ın
-- chest garantisi MatchService'te (profildeki TutorialStep'i okur); burada lobideki adımlar.
-- İstemci sadece istek gönderir: WeaponRequest ("Equip" | "Upgrade", silah; yükseltme WeaponUpgradeService'te) ve TutorialRequest ("FreeRoll" |
-- "GoPortal" | "Skip"). Her istek o anki adım ve profil sunucuda kontrol edilerek işlenir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Onboarding = require(ReplicatedStorage.Shared.Progression.Onboarding)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
local EquipmentService = require(ServerScriptService.Server.Services.EquipmentService)
local GachaService = require(ServerScriptService.Server.Services.GachaService)
local LobbyService = require(ServerScriptService.Server.Services.LobbyService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local WeaponUpgradeService = require(ServerScriptService.Server.Services.WeaponUpgradeService)

local Steps = Onboarding.Steps
local STEP_NAMES: { [number]: string } = {}
for name, step in Steps do
	STEP_NAMES[step] = name
end

local OnboardingService = {
	Name = "OnboardingService",
}

function OnboardingService.Publish(_self: typeof(OnboardingService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	-- Evrim silahları run içinde kazanılır, lobide kuşanılmaz.
	local weapons = {}
	for _, id in data.OwnedWeapons do
		local weapon = Config.Weapons[id]
		if weapon and not weapon.IsEvolution then
			table.insert(weapons, id)
		end
	end
	Remotes.TutorialState:FireClient(player, {
		Step = data.TutorialStep,
		Weapons = weapons,
		Equipped = data.EquippedWeapon,
		WeaponLevels = data.WeaponLevels,
	})
end

-- Adımı bir ileri alır (sadece şu an from adımındaysa). Diğer servisler de çağırır (MatchService
-- profildeki alanı kendisi yazar, Publish'i lobi yapar).
function OnboardingService.Advance(self: typeof(OnboardingService), player: Player, from: number)
	local data = DataService:GetData(player)
	if data == nil or data.TutorialStep ~= from then
		return
	end
	data.TutorialStep = from + 1
	Analytics.Custom(player, "TutorialStep", data.TutorialStep, Analytics.Fields(`Step - {STEP_NAMES[from + 1]}`))
	self:Publish(player)
end

local function onWeaponRequest(player: Player, action: unknown, weaponId: unknown)
	if ServerRole.Get() ~= "Lobby" or type(weaponId) ~= "string" then
		return
	end
	if action == "Upgrade" then
		local upgraded, notice, cost = WeaponUpgradeService:Upgrade(player, weaponId)
		if upgraded then
			OnboardingService:Publish(player)
		elseif notice then
			Remotes.Notice:FireClient(player, notice, cost)
		end
		return
	end
	if action ~= "Equip" then
		return
	end
	local data = DataService:GetData(player)
	local weapon = Config.Weapons[weaponId]
	if data == nil or weapon == nil or weapon.IsEvolution or table.find(data.OwnedWeapons, weaponId) == nil then
		return
	end
	data.EquippedWeapon = weaponId
	OnboardingService:Publish(player)
	OnboardingService:Advance(player, Steps.Weapon)
end

local function onTutorialRequest(player: Player, action: unknown)
	if ServerRole.Get() ~= "Lobby" then
		return
	end
	local data = DataService:GetData(player)
	if data == nil or not Onboarding.Active(data.TutorialStep) then
		return
	end
	local settings = Config.Onboarding
	if action == "FreeRoll" and data.TutorialStep == Steps.Roll then
		-- Adım önce ilerler: aynı anda gelen ikinci istek ikinci bir bedava roll alamaz.
		OnboardingService:Advance(player, Steps.Roll)
		local results = GachaService:Roll(player, settings.FreeRollBanner, 1, "Free", settings.FreeRollMinRarity)
		if results then
			Remotes.RollResult:FireClient(player, { Banner = settings.FreeRollBanner, Results = results })
		end
	elseif action == "GoPortal" and data.TutorialStep == Steps.Run then
		LobbyService:SendToPortal(player, settings.FirstRunDifficulty)
	elseif action == "Skip" then
		data.TutorialStep = Steps.Done
		Analytics.Custom(player, "TutorialStep", Steps.Done, Analytics.Fields("Step - Skipped"))
		OnboardingService:Publish(player)
	end
end

function OnboardingService:Init() end

function OnboardingService:Start()
	SecurityService:Guard(Remotes.WeaponRequest, "WeaponRequest", onWeaponRequest)
	SecurityService:Guard(Remotes.TutorialRequest, "TutorialRequest", onTutorialRequest)
	EquipmentService:OnChestsOpened(function(player, opened)
		if opened > 0 then
			OnboardingService:Advance(player, Steps.Chest)
		end
	end)
	DataService:OnLoaded(function(player)
		OnboardingService:Publish(player)
	end)
	-- Studio: run bitince aynı sunucu lobiye döner; rehber run sonrası adımı göstersin.
	ServerRole.Changed:Connect(function(role)
		if role == "Lobby" then
			for _, player in Players:GetPlayers() do
				OnboardingService:Publish(player)
			end
		end
	end)
end

return OnboardingService
