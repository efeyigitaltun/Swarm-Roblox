--!strict
-- Ekipman, silah koleksiyonu ve chest açma (iş planı F3-5). Sadece lobide.
--   * Chest açma: her chest kendi nadirliğinden bir item verir, yanında şansa bağlı fazladan item'lar
--     ve şansa bağlı bir silah (Config/Chests Bonus, Weapon). Aynı item ya da silah yeniden çıkarsa ayrı
--     yuva açmaz, kopyası artar; en üst seviyedeyse kopya hemen altına çevrilir. "Hepsini aç" hepsini tek istekte açar.
--   * Otomatik altına çevirme: AutoSellBelow nadirliğinin altındaki yeni item'lar hemen satılır.
--   * 6 yuva (Config/Equipment Slots): her item kendi yuvasına kuşanılır; yuvadaki eskisinin yerine geçer.
--   * Yükseltme altın ve kopya ister (Progression/Equipment, silahta WeaponLevel). Satış altın verir: SellCopy
--     tek yedek kopyayı, Sell item'ın kendisini satar. Kuşanılan item satılamaz, kopyası satılabilir.
--   * Silahın kalıcı seviyesi hasar çarpanıdır (Core/WeaponMastery, run sunucusunda da).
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
local WeaponLevel = require(ReplicatedStorage.Shared.Progression.WeaponLevel)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local WeaponMastery = require(ServerScriptService.Server.Core.WeaponMastery)
local Schema = require(ServerScriptService.Server.Data.Schema)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local StatService = require(ServerScriptService.Server.Services.StatService)

type Profile = Schema.Profile

-- Weapon: Id bir silah (Seed 0). Copies: çıktıktan sonra toplam adet (kendisi dahil). Gold: satıldıysa altını.
export type DroppedItem = {
	Id: string,
	Rarity: string,
	Level: number,
	Seed: number,
	Copies: number,
	Weapon: boolean,
	Sold: boolean,
	Gold: number,
}
export type OpenResult = {
	Opened: number,
	Kept: { [string]: number }, -- nadirlik -> envantere giren
	Sold: number, -- otomatik altına çevrilen
	Gold: number, -- otomatik satıştan gelen altın
	Full: boolean, -- envanter dolduğu için durdu
	Chest: string?, -- açılan en iyi sandığın ID'si
	Items: { DroppedItem }, -- çıkanlar (istemcinin açılış animasyonu); çoksa en iyi MAX_SHOWN tanesi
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

-- Sahip olunan silahların kalıcı seviyeleri (istemciye).
local function weaponStates(data: Profile): { [string]: Types.WeaponProgress }
	local states = {}
	for _, id in data.OwnedWeapons do
		local config = Config.Weapons[id]
		if config and not config.IsEvolution then
			states[id] = WeaponLevel.Get(data.Weapons, id)
		end
	end
	return states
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
		Weapons = weaponStates(data),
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
	local stacks: { [string]: Types.Item } = {} -- item ID'si -> envanterdeki yuvası
	for _, item in data.Equipment :: { Types.Item } do
		usedSeeds[item.Seed] = true
		if Config.Items[item.Id] and Config.Items[item.Id].Rarity == item.Rarity then
			stacks[item.Id] = item
		end
	end
	local function show(drop: DroppedItem)
		table.insert(result.Items, drop)
		if drop.Sold then
			result.Sold += 1
			result.Gold += drop.Gold
		else
			result.Kept[drop.Rarity] = (result.Kept[drop.Rarity] or 0) + 1
		end
	end
	local limit = count or math.huge
	local autoRank = if data.AutoSellBelow then Equipment.Rank(data.AutoSellBelow :: Types.Rarity) else 0
	local function receive(rarity: Types.Rarity)
		local id = Equipment.RollId(random, rarity)
		local stack = stacks[id]
		-- Otomatik satış sınırının altındaki item ya da en üst seviyedeki item'ın fazla kopyası altın olur.
		local sold = Equipment.Rank(rarity) < autoRank or (stack ~= nil and stack.Level >= Config.Equipment.MaxLevel)
		if not sold then
			if stack then
				stack.Copies += 1
			else
				stack = Equipment.NewItem(random, id, rarity, usedSeeds)
				stacks[id] = stack
				table.insert(data.Equipment, stack)
			end
		end
		show({
			Id = id,
			Rarity = rarity,
			Level = if stack then stack.Level else 1,
			Seed = if stack then stack.Seed else 0,
			Copies = if stack then stack.Copies + 1 else 0,
			Weapon = false,
			Sold = sold,
			Gold = if sold then Equipment.CopyValue(rarity) else 0,
		})
	end
	local function receiveWeapon(id: string)
		local progress = WeaponLevel.Get(data.Weapons, id)
		local level, copies = progress.Level, progress.Copies
		local sold = level >= Config.Equipment.MaxLevel
		if table.find(data.OwnedWeapons, id) == nil then
			table.insert(data.OwnedWeapons, id)
			sold = false
		elseif not sold then
			copies += 1
			data.Weapons[id] = { Level = level, Copies = copies }
		end
		show({
			Id = id,
			Rarity = Config.Weapons[id].Rarity,
			Level = level,
			Seed = 0,
			Copies = copies + 1,
			Weapon = true,
			Sold = sold,
			Gold = if sold then WeaponLevel.CopyValue(id) else 0,
		})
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
			for _, weapon in Chests.RollWeapons(random, chestId) do
				receiveWeapon(weapon)
			end
		end
	end
	if result.Opened == 0 then
		return result
	end
	-- Sandıklar düşükten yükseğe açılır: liste baştan kesilseydi çok sandıkta sadece Sıradan'dan çıkanlar görünürdü.
	if #result.Items > MAX_SHOWN then
		table.sort(result.Items, function(a: DroppedItem, b: DroppedItem)
			local ra, rb = Equipment.Rank(a.Rarity :: any), Equipment.Rank(b.Rarity :: any)
			if ra ~= rb then
				return ra > rb
			end
			return a.Id < b.Id
		end)
		for index = #result.Items, MAX_SHOWN + 1, -1 do
			result.Items[index] = nil
		end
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

-- En üst seviyeye çıkan eşyanın kalan kopyaları altına çevrilir.
local function sellSpares(player: Player, data: Profile, gold: number)
	data.Gold += gold
	Analytics.GoldSource(player, gold, data.Gold, "ItemSold", Analytics.Fields("Source - MaxLevel"))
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
	local copies = Equipment.CopiesNeeded(item.Rarity, item.Level)
	if item.Copies < copies then
		return false, "UI.Notice.NotEnoughCopies", copies
	end
	if data.Gold < cost then
		return false, "UI.Notice.NotEnoughGold", cost
	end
	data.Gold -= cost
	item.Copies -= copies
	item.Level += 1
	Analytics.GoldSink(player, cost, data.Gold, "EquipmentUpgrade", Analytics.Fields(`Rarity - {item.Rarity}`))
	if item.Level >= Config.Equipment.MaxLevel and item.Copies > 0 then
		sellSpares(player, data, item.Copies * Equipment.CopyValue(item.Rarity))
		item.Copies = 0
	end
	DataService:PublishCurrency(player)
	if isEquipped(data, seed) then
		self:ApplyStats(player)
	end
	self:Publish(player)
	return true, nil, nil
end

-- Silahın kalıcı seviyesi: altın ve aynı silahın kopyası. Hata: (false, "UI.Notice.*", argüman)
function EquipmentService.UpgradeWeapon(
	self: typeof(EquipmentService),
	player: Player,
	id: string
): (boolean, string?, number?)
	local data = DataService:GetData(player)
	local config = Config.Weapons[id]
	if data == nil or not inLobby(data) or config == nil or config.IsEvolution then
		return false, nil, nil
	end
	if table.find(data.OwnedWeapons, id) == nil then
		return false, nil, nil
	end
	local progress = WeaponLevel.Get(data.Weapons, id)
	local cost = WeaponLevel.UpgradeCost(id, progress.Level)
	if cost == nil then
		return false, nil, nil
	end
	local copies = WeaponLevel.CopiesNeeded(id, progress.Level)
	if progress.Copies < copies then
		return false, "UI.Notice.NotEnoughCopies", copies
	end
	if data.Gold < cost then
		return false, "UI.Notice.NotEnoughGold", cost
	end
	data.Gold -= cost
	local level, left = progress.Level + 1, progress.Copies - copies
	Analytics.GoldSink(player, cost, data.Gold, "WeaponUpgrade", Analytics.Fields(`Weapon - {id}`))
	if level >= Config.Equipment.MaxLevel and left > 0 then
		sellSpares(player, data, left * WeaponLevel.CopyValue(id))
		left = 0
	end
	data.Weapons[id] = { Level = level, Copies = left }
	WeaponMastery.Set(player, data.Weapons)
	DataService:PublishCurrency(player)
	self:Publish(player)
	return true, nil, nil
end

-- Bir yedek kopyayı satar (kuşanılı item'da da olur).
function EquipmentService.SellCopy(self: typeof(EquipmentService), player: Player, seed: number): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) then
		return false
	end
	local item = findItem(data, seed)
	if item == nil or item.Copies < 1 then
		return false
	end
	local gold = Equipment.CopyValue(item.Rarity)
	item.Copies -= 1
	data.Gold += gold
	Analytics.GoldSource(player, gold, data.Gold, "ItemSold", Analytics.Fields("Source - Copy"))
	DataService:PublishCurrency(player)
	self:Publish(player)
	return true
end

-- Item'ın kendisini satar; yedek kopyası varken satılamaz (önce kopyalar).
function EquipmentService.Sell(self: typeof(EquipmentService), player: Player, seed: number): boolean
	local data = DataService:GetData(player)
	if data == nil or not inLobby(data) or isEquipped(data, seed) then
		return false
	end
	local item, index = findItem(data, seed)
	if item == nil or index == nil or item.Copies > 0 then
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
	elseif action == "UpgradeWeapon" then
		if type(arg) == "string" then
			local _, notice, value = EquipmentService:UpgradeWeapon(player, arg)
			if notice then
				Remotes.Notice:FireClient(player, notice, value)
			end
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
		elseif action == "SellCopy" then
			EquipmentService:SellCopy(player, arg)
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
	DataService:OnLoaded(function(player, data)
		WeaponMastery.Set(player, data.Weapons)
		EquipmentService:ApplyStats(player)
		EquipmentService:Publish(player)
	end)
end

return EquipmentService
