--!strict
-- Mağaza (iş planı F3-7): Developer Product'lar ve Game Pass'ler (Config/Shop).
--   * İstemci sadece ürün Key'i ister (ShopRequest); sunucu kuralları kontrol edip satın alma penceresini
--     kendisi açar: ID'si 0 olan, Limit'i dolan, önkoşulu eksik, pass'le çakışan ya da (PolicyService
--     kısıtlıysa) ücretli rastgele ürün istenemez.
--   * ProcessReceipt idempotent: PurchaseId profile (ProcessedPurchases) ürünle aynı anda yazılır ve
--     PurchaseGranted ancak bu kayıt DataStore'a yazıldıktan sonra döner (ProfileStore LastSavedData).
--     Sunucu kayıttan önce çökerse Roblox makbuzu tekrar gönderir; kayıttan sonra çökerse ürün zaten
--     kayıttadır ve tekrar verilmez.
--   * Game Pass'ler profile yazılmaz (sahiplik Roblox'ta). Etkileri oyuncu niteliğiyle okunur:
--     "PassGoldBonus" (MatchService run altını), "PassSoulSlots" (SoulService), "PassAutoRoll" (istemci).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ComplianceService = require(ServerScriptService.Server.Services.ComplianceService)
local DataService = require(ServerScriptService.Server.Services.DataService)
local EquipmentService = require(ServerScriptService.Server.Services.EquipmentService)
local PassiveTreeService = require(ServerScriptService.Server.Services.PassiveTreeService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SoulService = require(ServerScriptService.Server.Services.SoulService)

local DATA_WAIT = 30 -- makbuz geldiğinde profilin yüklenmesi için beklenecek en uzun süre (sn)

local ShopService = {
	Name = "ShopService",
}

local ownedPasses: { [Player]: { [string]: boolean } } = {}
-- Ürün verilince çağrılır (ör. MatchService: run'da ölüyken alınan diriltme taşını hemen kullanır).
-- Döngüsel require olmasın diye o servis kendini buraya bağlar.
local grantedCallbacks: { (Player, Types.ShopProduct) -> () } = {}

local function productByKey(key: string): Types.ShopProduct?
	for _, product in Config.Shop.Products do
		if product.Key == key then
			return product
		end
	end
	return nil
end

local function productById(id: number): Types.ShopProduct?
	if id == 0 then
		return nil
	end
	for _, product in Config.Shop.Products do
		if product.ProductId == id then
			return product
		end
	end
	return nil
end

local function passByKey(key: string): Types.ShopGamePass?
	for _, pass in Config.Shop.GamePasses do
		if pass.Key == key then
			return pass
		end
	end
	return nil
end

-- Pass etkilerini niteliklere yazar.
local function applyPasses(player: Player)
	local owned = ownedPasses[player] or {}
	local goldBonus, soulSlots, autoRoll = 0, 0, false
	for _, pass in Config.Shop.GamePasses do
		if owned[pass.Key] then
			goldBonus += pass.GoldBonus or 0
			soulSlots += pass.SoulSlots or 0
			autoRoll = autoRoll or pass.AutoRoll == true
		end
	end
	player:SetAttribute("PassGoldBonus", goldBonus)
	player:SetAttribute("PassSoulSlots", soulSlots)
	player:SetAttribute("PassAutoRoll", autoRoll)
	-- Soul slotu değişmiş olabilir: ilgili ekranları tazeler.
	SoulService:Publish(player)
	PassiveTreeService:Publish(player)
end

function ShopService.Publish(_self: typeof(ShopService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local passes = {}
	for key in ownedPasses[player] or {} do
		table.insert(passes, key)
	end
	Remotes.ShopState:FireClient(player, {
		Purchases = data.Purchases,
		ReviveStones = data.ReviveStones,
		Passes = passes,
	})
end

function ShopService.OnGranted(_self: typeof(ShopService), callback: (Player, Types.ShopProduct) -> ())
	table.insert(grantedCallbacks, callback)
end

function ShopService.HasPass(_self: typeof(ShopService), player: Player, key: string): boolean
	local owned = ownedPasses[player]
	return owned ~= nil and owned[key] == true
end

-- Ürünün verdiklerini profile yazar (sadece makbuzdan çağrılır).
local function grant(data: any, product: Types.ShopProduct)
	local reward = product.Grant
	data.RollTickets += reward.Tickets or 0
	data.ReviveStones += reward.ReviveStones or 0
	data.UnlockedSlots.Soul += reward.SoulSlots or 0
	for chestId, count in reward.Chests or {} do
		data.Chests[chestId] = (data.Chests[chestId] or 0) + count
	end
	data.Purchases[product.Key] = (data.Purchases[product.Key] or 0) + 1
end

-- Ürün şu an istenebilir mi? Hata: "UI.Notice.*" anahtarı.
function ShopService.CanBuy(self: typeof(ShopService), player: Player, product: Types.ShopProduct): string?
	local data = DataService:GetData(player)
	if data == nil or product.ProductId == 0 then
		return "UI.Notice.ShopUnavailable"
	end
	if product.PaidRandom and ComplianceService:ArePaidRandomItemsRestricted(player) then
		return "UI.Notice.ShopUnavailable"
	end
	if product.Limit and (data.Purchases[product.Key] or 0) >= product.Limit then
		return "UI.Notice.ShopOwned"
	end
	if product.Requires and (data.Purchases[product.Requires] or 0) == 0 then
		return "UI.Notice.ShopRequires"
	end
	if product.BlockedByPass and self:HasPass(player, product.BlockedByPass) then
		return "UI.Notice.ShopOwned"
	end
	return nil
end

function ShopService.CanBuyPass(self: typeof(ShopService), player: Player, pass: Types.ShopGamePass): string?
	local data = DataService:GetData(player)
	if data == nil or pass.GamePassId == 0 then
		return "UI.Notice.ShopUnavailable"
	end
	if self:HasPass(player, pass.Key) then
		return "UI.Notice.ShopOwned"
	end
	if pass.AutoRoll and ComplianceService:ArePaidRandomItemsRestricted(player) then
		return "UI.Notice.ShopUnavailable"
	end
	for _, product in Config.Shop.Products do
		if product.BlockedByPass == pass.Key and (data.Purchases[product.Key] or 0) > 0 then
			return "UI.Notice.ShopOwned"
		end
	end
	return nil
end

-- Ürünün satın alma penceresini açar (kurallar uygunsa; değilse oyuncuya bildirim). Açıldıysa true.
function ShopService.PromptProduct(self: typeof(ShopService), player: Player, key: string): boolean
	local product = productByKey(key)
	if product == nil then
		return false
	end
	local notice = self:CanBuy(player, product)
	if notice then
		Remotes.Notice:FireClient(player, notice)
		return false
	end
	MarketplaceService:PromptProductPurchase(player, product.ProductId)
	return true
end

local function request(player: Player, key: unknown)
	if type(key) ~= "string" then
		return
	end
	if productByKey(key) then
		ShopService:PromptProduct(player, key)
		return
	end
	local pass = passByKey(key)
	if pass then
		local notice = ShopService:CanBuyPass(player, pass)
		if notice then
			Remotes.Notice:FireClient(player, notice)
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.GamePassId)
	end
end

-- MarketplaceService.ProcessReceipt. Testte doğrudan çağrılabilir.
function ShopService.ProcessReceipt(
	_self: typeof(ShopService),
	receipt: { [string]: any }
): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService:WaitForData(player, DATA_WAIT)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if not data.ProcessedPurchases[purchaseId] then
		local product = productById(receipt.ProductId)
		if product == nil then
			warn(`[Shop] Bilinmeyen ürün {receipt.ProductId} (oyuncu {player.UserId}); Config/Shop'a ekleyin`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Ürün ve makbuz kimliği aynı anda yazılır: biri kaydedilip diğeri kaydedilmemiş olamaz.
		grant(data, product)
		data.ProcessedPurchases[purchaseId] = true
		local reward = product.Grant
		Analytics.Source(player, "RollTickets", reward.Tickets or 0, data.RollTickets, "IAP", product.Key)
		Analytics.Source(player, "ReviveStones", reward.ReviveStones or 0, data.ReviveStones, "IAP", product.Key)
		print(`[Shop] {player.Name}: {product.Key} verildi (makbuz {purchaseId})`)
		Analytics.Custom(
			player,
			"ShopPurchase",
			tonumber(receipt.CurrencySpent) or 0,
			Analytics.Fields(`Product - {product.Key}`)
		)
		DataService:PublishCurrency(player)
		ShopService:Publish(player)
		if product.Grant.SoulSlots then
			SoulService:Publish(player)
			PassiveTreeService:Publish(player)
		end
		if product.Grant.Chests then
			EquipmentService:Publish(player)
		end
		for _, callback in grantedCallbacks do
			task.spawn(callback, player, product)
		end
	end
	-- Ancak kayıt DataStore'a yazılınca onaylanır; olmazsa Roblox makbuzu sonra tekrar gönderir.
	local saved = DataService:SaveConfirmed(player, function(lastSaved)
		local processed = lastSaved and lastSaved.ProcessedPurchases
		return type(processed) == "table" and processed[purchaseId] == true
	end)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function loadPasses(player: Player)
	local owned: { [string]: boolean } = {}
	for _, pass in Config.Shop.GamePasses do
		if pass.GamePassId ~= 0 then
			local ok, has =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.GamePassId)
			if ok and has then
				owned[pass.Key] = true
			elseif not ok then
				warn(`[Shop] {player.Name}: {pass.Key} sahipliği okunamadı: {has}`)
			end
		end
	end
	if player.Parent ~= Players then
		return
	end
	ownedPasses[player] = owned
	applyPasses(player)
	ShopService:Publish(player)
end

-- Test için: pass sahipliğini elle verir/alır (gerçek sahiplik Roblox'tadır).
function ShopService.SetPassOwned(_self: typeof(ShopService), player: Player, key: string, owned: boolean)
	local passes = ownedPasses[player] or {}
	ownedPasses[player] = passes
	passes[key] = if owned then true else nil
	applyPasses(player)
	ShopService:Publish(player)
end

function ShopService:Init() end

function ShopService:Start()
	MarketplaceService.ProcessReceipt = function(receipt)
		return ShopService:ProcessReceipt(receipt)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, pass in Config.Shop.GamePasses do
			if pass.GamePassId == passId and pass.GamePassId ~= 0 then
				ShopService:SetPassOwned(player, pass.Key, true)
				Analytics.Custom(player, "ShopPurchase", 0, Analytics.Fields(`Product - {pass.Key}`))
			end
		end
	end)
	SecurityService:Guard(Remotes.ShopRequest, "ShopRequest", request)
	DataService:OnLoaded(function(player)
		ShopService:Publish(player)
		loadPasses(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		ownedPasses[player] = nil
	end)
end

return ShopService
