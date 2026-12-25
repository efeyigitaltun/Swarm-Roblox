--!strict
-- Kalıcı silah yükseltmesi (Config/WeaponUpgrade): lobide altınla, profilde WeaponLevels. Oyuncu bütün kart
-- silahlarını yükseltebilir (sahip olmadığı silah da run'da karttan çıkar). İstek OnboardingService'in
-- WeaponRequest'inden ("Upgrade", silah ID'si) gelir; fiyat ve seviye burada, sunucuda hesaplanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponUpgrade = require(ReplicatedStorage.Shared.Progression.WeaponUpgrade)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local WeaponPower = require(ServerScriptService.Server.Core.WeaponPower)
local DataService = require(ServerScriptService.Server.Services.DataService)

local WeaponUpgradeService = {
	Name = "WeaponUpgradeService",
}

-- Hata: (false, "UI.Notice.*", argüman)
function WeaponUpgradeService.Upgrade(
	_self: typeof(WeaponUpgradeService),
	player: Player,
	weaponId: string
): (boolean, string?, number?)
	local data = DataService:GetData(player)
	if data == nil or ServerRole.Get() ~= "Lobby" then
		return false, nil, nil
	end
	local level = WeaponUpgrade.LevelOf(data.WeaponLevels, weaponId)
	local cost = WeaponUpgrade.Cost(weaponId, level)
	if cost == nil then
		return false, nil, nil -- bilinmeyen silah, evrim ya da en üst seviye
	end
	if data.Gold < cost then
		return false, "UI.Notice.NotEnoughGold", cost
	end
	data.Gold -= cost
	data.WeaponLevels[weaponId] = level + 1
	WeaponPower.Set(player, data.WeaponLevels)
	Analytics.GoldSink(player, cost, data.Gold, "WeaponUpgrade", Analytics.Fields(`Weapon - {weaponId}`))
	DataService:PublishCurrency(player)
	return true, nil, nil
end

function WeaponUpgradeService:Init() end

function WeaponUpgradeService:Start()
	DataService:OnLoaded(function(player, data)
		WeaponPower.Set(player, data.WeaponLevels)
	end)
	Players.PlayerRemoving:Connect(WeaponPower.Clear)
end

return WeaponUpgradeService
