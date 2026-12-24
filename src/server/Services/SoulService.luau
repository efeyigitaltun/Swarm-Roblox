--!strict
-- Soul kuşanma, slotlar ve güçlendirme (iş planı F3-3).
--   * Aynı anda tek Soul kuşanılır: statları (StatService) ve yeteneği (SwarmService) sadece onunki
--     çalışır. Slotlar güç vermez; slottaki diğer Soul'lar lobide hızlı değiştirmek için bekler.
--   * Kuşanmak slota koyar (slot doluysa önce biri çıkarılmalı). Slot sayısı profilde
--     UnlockedSlots.Soul + pasif ağaç (Progression/PassiveTree.Slots; 1, ağaçla 3, Game Pass / Robux ile 5).
--   * Değişiklik sadece lobide: run sunucusunda istekler yok sayılır, run boyunca Soul değişmez.
--   * Run'da Q ve ulti SoulCast ile istenir; beklemeyi ve kullanım hakkını SwarmService tutar. Antrenman
--     alanındaki oyuncunun isteği TrainingService'e gider (denenen Soul).
--   * Güçlendirme: Tier N+1 için o Soul'un nadirliğinden ShardCostPerTier[N+1] parça harcanır.
-- İstemci sadece istek gönderir: (eylem, Soul ID). Durum SoulState ile döner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local StatService = require(ServerScriptService.Server.Services.StatService)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)

local SoulService = {
	Name = "SoulService",
}

-- Q / ulti isteğini run'dan önce görür; true dönerse istek onundur (TrainingService kurar).
export type CastHandler = (player: Player, slot: "Skill" | "Ultimate") -> boolean
local trainingCast: CastHandler? = nil

function SoulService.SetTrainingCast(_self: typeof(SoulService), handler: CastHandler)
	trainingCast = handler
end

-- Kuşanılan Soul ve Tier'ı. SwarmService'in sıcak döngüsünde çağrılır: sadece tablo okur.
local function equippedOf(player: Player): (string?, number)
	local data = DataService:GetData(player)
	local soulId = data and data.EquippedSoul
	local owned = soulId and data and data.Souls[soulId]
	if soulId and owned then
		return soulId, owned.Tier
	end
	return nil, 1
end

-- İstemciye güncel durum (sahip olunan Soul'lar, slotlar, kuşanılan, shard'lar).
-- Soul slot Game Pass'inin verdiği ek slot (ShopService oyuncunun "PassSoulSlots" niteliğine yazar).
local function passSoulSlots(player: Player): number
	return tonumber(player:GetAttribute("PassSoulSlots")) or 0
end

function SoulService.Publish(_self: typeof(SoulService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	Remotes.SoulState:FireClient(player, {
		Souls = data.Souls,
		Slots = data.SoulSlots,
		SlotCount = select(2, Tree.Slots(data.UnlockedSlots, data.TreeNodes, passSoulSlots(player))),
		TreeSlots = Tree.Bonuses(data.TreeNodes).SoulSlots, -- ağaçtan açılanlar: kilitli yuvanın yolunu ekran bilir
		Equipped = data.EquippedSoul,
		Shards = data.Shards,
		Pity = data.Pity, -- mağazadaki garanti çubukları
	})
end

local function refreshStats(player: Player)
	local soulId, tier = equippedOf(player)
	StatService:SetSoul(player, soulId, tier)
end

-- Soul'u kuşanır (gerekirse slota koyar). Hata: (false, "UI.Notice.*", argümanlar...).
function SoulService.Equip(self: typeof(SoulService), player: Player, soulId: string): (boolean, string?)
	local data = DataService:GetData(player)
	if data == nil or ServerRole.Get() ~= "Lobby" or data.Souls[soulId] == nil then
		return false, nil
	end
	if table.find(data.SoulSlots, soulId) == nil then
		local _, slotCount = Tree.Slots(data.UnlockedSlots, data.TreeNodes, passSoulSlots(player))
		if #data.SoulSlots >= slotCount then
			return false, "UI.Notice.SoulSlotsFull"
		end
		table.insert(data.SoulSlots, soulId)
	end
	data.EquippedSoul = soulId
	refreshStats(player)
	self:Publish(player)
	return true, nil
end

-- Soul'u slottan çıkarır (kuşanılıysa kuşanılan Soul kalmaz).
function SoulService.Unslot(self: typeof(SoulService), player: Player, soulId: string): boolean
	local data = DataService:GetData(player)
	if data == nil or ServerRole.Get() ~= "Lobby" then
		return false
	end
	local index = table.find(data.SoulSlots, soulId)
	if index == nil then
		return false
	end
	table.remove(data.SoulSlots, index)
	if data.EquippedSoul == soulId then
		data.EquippedSoul = nil
		refreshStats(player)
	end
	self:Publish(player)
	return true
end

-- Bir sonraki Tier'ı açar. Hata: (false, "UI.Notice.NotEnoughShards", nadirlik, gereken).
function SoulService.Upgrade(
	self: typeof(SoulService),
	player: Player,
	soulId: string
): (boolean, string?, string?, number?)
	local data = DataService:GetData(player)
	local config = Config.Souls[soulId]
	local owned = data and data.Souls[soulId]
	if data == nil or config == nil or owned == nil or ServerRole.Get() ~= "Lobby" then
		return false, nil, nil, nil
	end
	local nextTier = owned.Tier + 1
	if nextTier > #config.Tiers then
		return false, nil, nil, nil
	end
	local cost = config.ShardCostPerTier[nextTier]
	local have = data.Shards[config.Rarity] or 0
	if have < cost then
		return false, "UI.Notice.NotEnoughShards", config.Rarity, cost
	end
	data.Shards[config.Rarity] = have - cost
	Analytics.Sink(
		player,
		"Shards",
		cost,
		Analytics.ShardTotal(data.Shards),
		"Gameplay",
		"SoulUpgrade",
		Analytics.Fields(`Rarity - {config.Rarity}`)
	)
	owned.Tier = nextTier
	if data.EquippedSoul == soulId then
		refreshStats(player)
	end
	self:Publish(player)
	return true, nil, nil, nil
end

local function onRequest(player: Player, action: unknown, soulId: unknown)
	if type(soulId) ~= "string" or Config.Souls[soulId] == nil then
		return
	end
	if action == "Equip" then
		local _, notice = SoulService:Equip(player, soulId)
		if notice then
			Remotes.Notice:FireClient(player, notice)
		end
	elseif action == "Unslot" then
		SoulService:Unslot(player, soulId)
	elseif action == "Upgrade" then
		local _, notice, rarity, cost = SoulService:Upgrade(player, soulId)
		if notice and rarity then
			Remotes.Notice:FireClient(player, notice, `Rarity.{rarity}`, cost)
		end
	end
end

function SoulService:Init()
	SwarmService:SetSoulProvider(equippedOf)
end

function SoulService:Start()
	SecurityService:Guard(Remotes.SoulCast, "SoulCast", function(player, slot: unknown)
		if (slot == "Skill" or slot == "Ultimate") and not (trainingCast and trainingCast(player, slot)) then
			SwarmService:RequestSoulCast(player, slot)
		end
	end)
	SecurityService:Guard(Remotes.SoulRequest, "SoulRequest", onRequest)
	DataService:OnLoaded(function(player)
		SoulService:Publish(player)
	end)
end

return SoulService
