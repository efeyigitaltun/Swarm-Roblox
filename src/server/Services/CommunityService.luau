--!strict
-- Ödül kodları ve topluluk (Roblox grubu) ödülü. Ayarlar Config/Community.
--   * Kodlar Creator Hub > Configs'teki JSON kaydından okunur (ConfigService, sadece sunucu): yeni kod için
--     oyunu yayınlamak gerekmez ve kodlar istemciye ya da depoya sızmaz. Kayıt kuralları Core/PromoCodes.
--   * Her kod hesap başına bir kez (profilde RedeemedCodes). Kod sonradan silinip yine eklense de tekrar vermez.
--   * Topluluk ödülü hesap başına bir kez (GroupRewardClaimed); üyeliği sunucu sorar. Katılma penceresini
--     istemci açar (GroupService:PromptJoinAsync sadece istemcide çalışır).
-- İstemci CommunityRequest gönderir: ("Redeem", kod) | ("ClaimGroup"). Cevap CommunityState:
-- { GroupClaimed, Action?, Result?, Reward? }; Action cevaplanan istek, Result = "UI.Codes.Result.<Result>" metninin adı.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local PromoCodes = require(ServerScriptService.Server.Core.PromoCodes)
local DailyService = require(ServerScriptService.Server.Services.DailyService)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

export type Result =
	"Redeemed"
	| "Invalid"
	| "Expired"
	| "Used"
	| "Unavailable" -- kod listesi okunamadı
	| "GroupClaimed"
	| "NotMember"

local CommunityService = {
	Name = "CommunityService",
}

local snapshot: any = nil -- ConfigSnapshot
local busy: { [Player]: boolean } = {} -- isteği işlenen oyuncular (ağ beklerken ikinci istek alınmaz)

-- Kod listesi: Creator Hub'daki son hali. nil = okunamadı.
local function loadCodes(): { [string]: unknown }?
	local ok, value = pcall(function(): unknown
		if snapshot == nil then
			snapshot = (game :: any):GetService("ConfigService"):GetConfigAsync()
		else
			snapshot:Refresh()
		end
		return snapshot:GetValue(Config.Community.CodesConfigKey)
	end)
	if not ok then
		warn(`[Community] kod listesi okunamadı: {value}`)
		return nil
	end
	return if type(value) == "table" then value :: any else {}
end

local function publish(player: Player, action: string?, result: Result?, reward: Types.DailyReward?)
	local data = DataService:GetData(player)
	if data then
		Remotes.CommunityState:FireClient(player, {
			GroupClaimed = data.GroupRewardClaimed,
			Action = action,
			Result = result,
			Reward = reward,
		})
	end
end

function CommunityService.Redeem(
	_self: typeof(CommunityService),
	player: Player,
	input: unknown
): (Result, Types.DailyReward?)
	local code = PromoCodes.Normalize(input)
	if code == nil then
		return "Invalid", nil
	end
	local codes = loadCodes()
	if codes == nil then
		return "Unavailable", nil
	end
	local entry = codes[code]
	if entry == nil then
		return "Invalid", nil
	end
	local promo, problem = PromoCodes.Parse(entry)
	if promo == nil then
		warn(`[Community] "{code}" kodu hatalı: {problem}`)
		return "Invalid", nil
	end
	-- Profil ağ beklemesinden SONRA alınır; kontrol, işaretleme ve ödül arasında bekleme yok.
	local data = DataService:GetData(player)
	if data == nil then
		return "Unavailable", nil
	end
	local now = os.time()
	if data.RedeemedCodes[code] then
		return "Used", nil
	elseif promo.StartsAt and now < promo.StartsAt then
		return "Invalid", nil -- henüz açıklanmamış kodun varlığı belli edilmez
	elseif promo.EndsAt and now >= promo.EndsAt then
		return "Expired", nil
	end
	data.RedeemedCodes[code] = true
	DailyService:Grant(player, data, promo.Reward, "PromoCode")
	Analytics.Custom(player, "PromoCode", 1, Analytics.Fields(`Code - {code}`))
	return "Redeemed", promo.Reward
end

function CommunityService.ClaimGroup(_self: typeof(CommunityService), player: Player): (Result, Types.DailyReward?)
	local ok, member = pcall(player.IsInGroupAsync, player, Config.Community.GroupId)
	if not ok then
		warn(`[Community] grup üyeliği okunamadı ({player.Name}): {member}`)
		return "Unavailable", nil
	elseif not member then
		return "NotMember", nil
	end
	local data = DataService:GetData(player)
	if data == nil then
		return "Unavailable", nil
	elseif data.GroupRewardClaimed then
		return "Used", nil
	end
	data.GroupRewardClaimed = true
	DailyService:Grant(player, data, Config.Community.GroupReward, "GroupReward")
	Analytics.Custom(player, "GroupReward", 1)
	return "GroupClaimed", Config.Community.GroupReward
end

local function onRequest(player: Player, action: unknown, code: unknown)
	if busy[player] or DataService:GetData(player) == nil then
		return
	end
	busy[player] = true
	local ok, result, reward = pcall(function(): (Result?, Types.DailyReward?)
		if action == "Redeem" then
			return CommunityService:Redeem(player, code)
		elseif action == "ClaimGroup" then
			return CommunityService:ClaimGroup(player)
		end
		return nil, nil
	end)
	busy[player] = nil
	if not ok then
		error(result, 0) -- SecurityService sayar ve yazar
	elseif result then
		publish(player, action :: string, result, reward)
	end
end

function CommunityService:Init() end

function CommunityService:Start()
	SecurityService:Guard(Remotes.CommunityRequest, "CommunityRequest", onRequest)
	DataService:OnLoaded(function(player)
		publish(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return CommunityService
