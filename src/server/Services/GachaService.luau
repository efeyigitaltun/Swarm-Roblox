--!strict
-- Soul roll (iş planı F3-1). Seçim sunucuda: nadirlik oranları ve pity Config/Gacha'da, mantık
-- Progression/Gacha'da (istemci oranları aynı modülden gösterir). Pity sayaçları profilde.
--   * Yeni Soul -> profile Tier 1 olarak eklenir.
--   * Kopya Soul -> o nadirliğin shard'ı (Config.Gacha.DuplicateShards) verilir.
-- İstemci sadece istek gönderir: (banner ID, adet, ödeme). Sonuç RollResult ile döner.
-- Roll sadece lobide yapılır. Biletle roll ücretli rastgele üründür: PolicyService kısıtlıysa
-- (ComplianceService) kabul edilmez; altınla roll serbesttir (altın Robux'la satılmıyor).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local ComplianceService = require(ServerScriptService.Server.Services.ComplianceService)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SoulService = require(ServerScriptService.Server.Services.SoulService)

export type Payment = "Ticket" | "Gold" | "Free"
export type RollResult = {
	SoulId: string,
	Rarity: Types.Rarity,
	New: boolean, -- ilk kez çıktı
	Shards: number, -- kopya ise verilen shard (yeni ise 0)
}

local GachaService = {
	Name = "GachaService",
}

local random = Random.new()
local rolledCallbacks: { (player: Player, count: number) -> () } = {}

-- Roll yapılınca çağrılır (ör. günlük görev "Soul roll").
function GachaService.OnRolled(_self: typeof(GachaService), callback: (Player, number) -> ())
	table.insert(rolledCallbacks, callback)
end

-- Ödemeyi alıp count kadar roll yapar ve profile yazar. Hata varsa (nil, "UI.Notice.*" anahtarı, argüman).
-- payment "Free": ödeme alınmaz (sunucu içi: onboarding'in bedava roll'u, testler).
-- minRarity: sonuç en az bu nadirlikte (rehberin bedava roll'u, Config/Onboarding).
function GachaService.Roll(
	_self: typeof(GachaService),
	player: Player,
	bannerId: string,
	count: number,
	payment: Payment,
	minRarity: Types.Rarity?
): ({ RollResult }?, string?, number?)
	local data = DataService:GetData(player)
	local banner = Config.Gacha.Banners[bannerId]
	if data == nil or banner == nil or count < 1 then
		return nil, nil, nil
	end
	if payment == "Ticket" then
		local cost = banner.TicketCost * count
		if data.RollTickets < cost then
			return nil, "UI.Notice.NotEnoughTickets", cost
		end
		data.RollTickets -= cost
		Analytics.Sink(player, "RollTickets", cost, data.RollTickets, "Gameplay", "SoulRoll")
	elseif payment == "Gold" then
		if banner.GoldCost == nil then
			return nil, nil, nil
		end
		local cost = banner.GoldCost * count
		if data.Gold < cost then
			return nil, "UI.Notice.NotEnoughGold", cost
		end
		data.Gold -= cost
		Analytics.GoldSink(player, cost, data.Gold, "SoulRoll", Analytics.Fields(`Banner - {bannerId}`))
	end

	local results: { RollResult } = {}
	local best = 1
	for _ = 1, count do
		local soulId, rarity = Gacha.Roll(random, bannerId, data.Pity, nil, minRarity)
		if soulId == nil or rarity == nil then
			break -- Config doğrulaması her banner'da çekilebilir bir Soul olmasını garanti eder
		end
		local result: RollResult = { SoulId = soulId, Rarity = rarity, New = false, Shards = 0 }
		if data.Souls[soulId] then
			result.Shards = Config.Gacha.DuplicateShards[rarity]
			data.Shards[rarity] = (data.Shards[rarity] or 0) + result.Shards
		else
			data.Souls[soulId] = { Tier = 1 }
			result.New = true
		end
		best = math.max(best, Gacha.Rank(rarity))
		table.insert(results, result)
	end
	local shardsGained = 0
	for _, result in results do
		shardsGained += result.Shards
	end
	Analytics.Source(
		player,
		"Shards",
		shardsGained,
		Analytics.ShardTotal(data.Shards),
		"Gameplay",
		"DuplicateSoul",
		Analytics.Fields(`Banner - {bannerId}`)
	)
	Analytics.Custom(
		player,
		"SoulRoll",
		count,
		Analytics.Fields(`Banner - {bannerId}`, `Payment - {payment}`, `Best - {Gacha.ORDER[best]}`)
	)
	DataService:PublishCurrency(player)
	SoulService:Publish(player)
	for _, callback in rolledCallbacks do
		task.spawn(callback, player, #results)
	end
	return results, nil, nil
end

local function onRollRequest(player: Player, bannerId: unknown, count: unknown, payment: unknown)
	if ServerRole.Get() ~= "Lobby" or type(bannerId) ~= "string" then
		return
	end
	local banner = Config.Gacha.Banners[bannerId]
	if banner == nil or (count ~= 1 and count ~= banner.MultiCount) then
		return
	end
	if payment ~= "Ticket" and payment ~= "Gold" then
		return
	end
	if payment == "Ticket" and ComplianceService:ArePaidRandomItemsRestricted(player) then
		return -- UI bu düğmeyi göstermez
	end
	local results, notice, amount = GachaService:Roll(player, bannerId, count :: number, payment :: Payment)
	if results then
		Remotes.RollResult:FireClient(player, { Banner = bannerId, Results = results })
	elseif notice then
		Remotes.Notice:FireClient(player, notice, amount)
	end
end

function GachaService:Init() end

function GachaService:Start()
	SecurityService:Guard(Remotes.RollRequest, "RollRequest", onRollRequest)
end

return GachaService
