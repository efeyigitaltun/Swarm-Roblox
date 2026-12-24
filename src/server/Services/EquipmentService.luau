--!strict
-- Ekipman ve chest açma (iş planı F3-5). Sadece lobide.
--   * Chest açma: her chest kendi nadirliğinden bir item verir, yanında şansa bağlı fazladan item'lar
--     (Config/Chests Bonus). Item o nadirliktekilerden rastgele (Config/Items), statları tohumdan
--     (Progression/Equipment). "Hepsini aç" hepsini tek istekte açar.
--   * Otomatik altına çevirme: AutoSellBelow nadirliğinin altındaki yeni item'lar hemen satılır.
--   * 6 yuva (Config/Equipment Slots): her item kendi yuvasına kuşanılır; yuvadaki eskisinin yerine geçer.
--   * Yükseltme altınla (UpgradeCost), satış altın verir (SellValue). Kuşanılan item satılamaz.
--   * Kuşanılan kask, zırh, eldiven ve çizme karakterde görünür (Shared/ItemLook), herkes görür.
--   * Kuşanılan item'ların stat toplamı StatService "Equipment" kaynağıdır (run sunucusunda da).
-- İstemci sadece istek gönderir; item kimliği Seed'dir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(ReplicatedStorage.Shared.Progression.Equipment)
local ItemLook = require(ReplicatedStorage.Shared.ItemLook)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local Schema = require(ServerScriptService.Server.Data.Schema)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local StatService = require(ServerScriptService.Server.Services.StatService)

type Profile = Schema.Profile

export type DroppedItem = { Id: string, Rarity: string, Level: number, Seed: number, Sold: boolean }
export type OpenResult = {
	Opened: number,
	Kept: { [string]: number }, -- nadirlik -> envantere giren
	Sold: number, -- otomatik altına çevrilen
	Gold: number, -- otomatik satıştan gelen altın
	Full: boolean, -- envanter dolduğu için durdu
	Chest: string?, -- açılan en iyi sandığın ID'si
	Items: { DroppedItem }, -- çıkanlar (istemcinin açılış animasyonu), en fazla MAX_SHOWN
}

local EquipmentService = {
	Name = "EquipmentService",
}

local random = Random.new()
local MAX_SHOWN = 60

local function findItem(data: Profile, seed: number): (Types.Item?, number?)
	for index, item in data.Equipment do
		if item.Seed == seed then
			return item :: Types.Item, index
		end
	end
	return nil, nil
end

local function isEquipped(data: Profile, seed: number): boolean
	for _, equipped in data.EquippedItems do
		if equipped == seed then
			return true
		end
	end
	return false
end

-- Karakteri kuşanılan item'larla giydirir.
local function dress(player: Player)
	local data = DataService:GetData(player)
	local character = player.Character
	if data == nil or character == nil then
		return
	end
	local ids: { string } = {}
	for slot, seed in data.EquippedItems do
		local item = findItem(data, seed)
		if item and not data.HiddenSlots[slot] then
			table.insert(ids, item.Id)
		end
	end
	ItemLook.Dress(character, ids)
end

-- Kuşanılan item'ların statlarını StatService'e yazar ve karakterin görünümünü yeniler.
function EquipmentService.ApplyStats(_self: typeof(EquipmentService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local equipped: { Types.Item } = {}
	for slot, seed in data.EquippedItems do
		local item = findItem(data, seed)
		if item and Config.Items[item.Id] and Config.Items[item.Id].Slot == slot then
			table.insert(equipped, item)
		else
			data.EquippedItems[slot] = nil -- silinmiş ya da geçersiz item
		end
	end
	StatService:SetSource(player, "Equipment", Equipment.Total(equipped))
	dress(player)
end

function EquipmentService.Publish(_self: typeof(EquipmentService), player: Player, opened: OpenResult?)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	Remotes.EquipmentState:FireClient(player, {
		Items = data.Equipment,
		Equipped = data.EquippedItems,
		Hidden = data.HiddenSlots,
		Chests = data.Chests,
		AutoSell = data.AutoSellBelow,
		Opened = opened,
	})
end

local function inLobby(data: Profile?): boolean
	return data ~= nil and ServerRole.Get() == "Lobby"
end

-- count kadar chest açar (nil = hepsi). Sıra: düşük nadirlikten yükseğe.
local openedCallbacks: { (player: Player, opened: number) -> () } = {}

-- Chest açılınca çağrılır (ör. yeni oyuncu rehberi "chest aç" adımını geçer).
function EquipmentService.OnChestsOpened(_self: typeof(EquipmentService), callback: (Player, number) -> ())
	table.insert(openedCallbacks, callback)
end

-- only: sadece bu tip açılır (Config/Chests ID'si); nil = hepsi.
function EquipmentService.OpenChests(
	self: typeof(EquipmentService),
	player: Player,
	count: number?,
	only: string?
): OpenResult?
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return nil
	end
	local result: OpenResult = { Opened = 0, Kept = {}, Sold = 0, Gold = 0, Full = false, Chest = nil, Items = {} }
	local usedSeeds: { [number]: boolean } = {}
	for _, item in data.Equipment do
		usedSeeds[item.Seed] = true
	end
	local limit = count or math.huge
	local autoRank = if data.AutoSellBelow then Equipment.Rank(data.AutoSellBelow :: Types.Rarity) else 0
	local function receive(rarity: Types.Rarity)
		local item = Equipment.NewItem(random, rarity, usedSeeds)
		local sold = Equipment.Rank(rarity) < autoRank
		if #result.Items < MAX_SHOWN then
			table.insert(
				result.Items,
				{ Id = item.Id, Rarity = item.Rarity, Level = item.Level, Seed = item.Seed, Sold = sold }
			)
		end
		if sold then
			usedSeeds[item.Seed] = nil
			result.Sold += 1
			result.Gold += Equipment.SellValue(item)
		else
			table.insert(data.Equipment, item)
			result.Kept[rarity] = (result.Kept[rarity] or 0) + 1
		end
	end
	for _, chestId in Chests.Order() do
		if only and only ~= chestId then
			continue
		end
		local rarity = Config.Chests.Types[chestId].Rarity
		local room = 1 + #Chests.BonusOdds(chestId) -- fazladan çıkabilecek item'lara da yer olmalı
		while result.Opened < limit and (data.Chests[chestId] or 0) > 0 do
			if Equipment.Rank(rarity) >= autoRank and #data.Equipment + room > Config.Account.MaxItems then
				result.Full = true
				break
			end
			data.Chests[chestId] -= 1
			if data.Chests[chestId] <= 0 then
				data.Chests[chestId] = nil
			end
			result.Opened += 1
			result.Chest = chestId
			receive(rarity)
			for _, bonus in Chests.RollBonus(random, chestId) do
				receive(bonus)
			end
		end
	end
	if result.Opened == 0 then
		return result
	end
	if result.Gold > 0 then
		data.Gold += result.Gold
		Analytics.GoldSource(player, result.Gold, data.Gold, "ItemSold", Analytics.Fields("Source - AutoSell"))
	end
	Analytics.Custom(player, "ChestsOpened", result.Opened, Analytics.Fields(`Sold - {result.Sold}`))
	DataService:PublishCurrency(player)
	self:Publish(player, result)
	for _, callback in openedCallbacks do
		task.spawn(callback, player, result.Opened)
	end
	return result
end

function EquipmentService.Equip(self: typeof(EquipmentService), player: Player, seed: number): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return false
	end
	local item = findItem(data, seed)
	local config = item and Config.Items[item.Id]
	if config == nil then
		return false
	end
	data.EquippedItems[config.Slot] = seed
	self:ApplyStats(player)
	self:Publish(player)
	return true
end

function EquipmentService.Unequip(self: typeof(EquipmentService), player: Player, slot: string): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) or data.EquippedItems[slot] == nil then
		return false
	end
	data.EquippedItems[slot] = nil
	self:ApplyStats(player)
	self:Publish(player)
	return true
end

-- Hata: (false, "UI.Notice.*", argüman)
function EquipmentService.Upgrade(
	self: typeof(EquipmentService),
	player: Player,
	seed: number
): (boolean, string?, number?)
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return false, nil, nil
	end
	local item = findItem(data, seed)
	local cost = item and Equipment.UpgradeCost(item)
	if item == nil or cost == nil then
		return false, nil, nil
	end
	if data.Gold < cost then
		return false, "UI.Notice.NotEnoughGold", cost
	end
	data.Gold -= cost
	item.Level += 1
	Analytics.GoldSink(player, cost, data.Gold, "EquipmentUpgrade", Analytics.Fields(`Rarity - {item.Rarity}`))
	DataService:PublishCurrency(player)
	if isEquipped(data, seed) then
		self:ApplyStats(player)
	end
	self:Publish(player)
	return true, nil, nil
end

function EquipmentService.Sell(self: typeof(EquipmentService), player: Player, seed: number): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) or isEquipped(data, seed) then
		return false
	end
	local item, index = findItem(data, seed)
	if item == nil or index == nil then
		return false
	end
	local gold = Equipment.SellValue(item)
	table.remove(data.Equipment, index)
	data.Gold += gold
	Analytics.GoldSource(player, gold, data.Gold, "ItemSold", Analytics.Fields("Source - Manual"))
	DataService:PublishCurrency(player)
	self:Publish(player)
	return true
end

function EquipmentService.SetAutoSell(self: typeof(EquipmentService), player: Player, rarity: string?): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return false
	end
	data.AutoSellBelow = rarity
	self:Publish(player)
	return true
end

function EquipmentService.ToggleHidden(self: typeof(EquipmentService), player: Player, slot: string)
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return
	end
	data.HiddenSlots[slot] = if data.HiddenSlots[slot] then nil else true
	dress(player)
	self:Publish(player)
end

local function onRequest(player: Player, action: unknown, arg: unknown)
	if action == "OpenOne" or action == "OpenAll" then
		local only = if type(arg) == "string" and Config.Chests.Types[arg] then arg else nil
		local result = EquipmentService:OpenChests(player, if action == "OpenOne" then 1 else nil, only)
		if result and result.Full then
			Remotes.Notice:FireClient(player, "UI.Notice.InventoryFull", Config.Account.MaxItems)
		end
	elseif action == "Unequip" then
		if type(arg) == "string" and table.find(Config.Equipment.Slots, arg :: any) then
			EquipmentService:Unequip(player, arg)
		end
	elseif action == "Hide" then
		if type(arg) == "string" and table.find(Config.Equipment.VisibleSlots, arg :: any) then
			EquipmentService:ToggleHidden(player, arg)
		end
	elseif action == "AutoSell" then
		if arg == "None" then
			EquipmentService:SetAutoSell(player, nil)
		elseif type(arg) == "string" and Config.Equipment.RarityPower[arg :: any] then
			EquipmentService:SetAutoSell(player, arg)
		end
	elseif type(arg) == "number" and arg == math.floor(arg) then
		if action == "Equip" then
			EquipmentService:Equip(player, arg)
		elseif action == "Upgrade" then
			local _, notice, cost = EquipmentService:Upgrade(player, arg)
			if notice then
				Remotes.Notice:FireClient(player, notice, cost)
			end
		elseif action == "Sell" then
			EquipmentService:Sell(player, arg)
		end
	end
end

function EquipmentService:Init() end

function EquipmentService:Start()
	SecurityService:Guard(Remotes.EquipmentRequest, "EquipmentRequest", onRequest)
	-- Avatarın parçaları görünümü yüklenince değişebilir, o yüzden o anda giydirilir.
	local function watch(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			dress(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	DataService:OnLoaded(function(player)
		EquipmentService:ApplyStats(player)
		EquipmentService:Publish(player)
	end)
end

return EquipmentService
