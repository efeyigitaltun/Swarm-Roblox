--!strict
-- Mağaza ekranı (lobide). Ürünler Config/Shop'tan çizilir; fiyat Roblox'tan (GetProductInfoAsync) okunur.
-- Ücretli rastgele ürünlerin oranları satın almadan önce gösterilir; oyuncu PaidRandomItemsRestricted
-- ise bu ürünler gizlenir (sunucu da kabul etmez). İstemci sadece ürün Key'i gönderir (ShopRequest);
-- satın alma penceresini sunucu açar.
-- Ekranı Util/ShopView kurar: ShopGui > ShopFrame > ScreenFrame > <ürün Key'i> (TitleLabel, SubLabel, BuyButton,
--   OddsButton), OddsFrame, CloseButton.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local ShopView = require(script.Parent.Parent.Util.ShopView)
local SoulDetail = require(script.Parent.Parent.Util.SoulDetail)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

type Entry = {
	Key: string,
	Card: ShopView.Card,
	Product: Types.ShopProduct?,
	Pass: Types.ShopGamePass?,
	Price: number?,
	Name: string,
}

local ShopController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local view: ShopView.View
local root: Frame
local entries: { Entry } = {}
local purchases: { [string]: number } = {}
local passes: { [string]: boolean } = {}
local requestedPasses: { [string]: boolean } = {} -- bu oturumda satın alma penceresi istenen pass'ler
local reviveStones = 0
local ownedSouls: { [string]: any } = {}
local pity: { [string]: number } = {}
local shownOdds: Entry? = nil -- oran penceresi açık olan ürün
local shownSoul: string? = nil
local returnTo: GuiObject? = nil -- oranlar Soul ekranından açıldıysa kapanınca dönülecek pencere

-- Kartların ekrandaki sırası (Util/ShopView satırları); listede olmayan ürün sona eklenir.
local ORDER = {
	"vip",
	"tickets_10",
	"chest_mythic",
	"tickets_1",
	"revive_stone",
	"soul_slots",
	"soul_slot_4",
	"soul_slot_5",
	"auto_roll",
}

local function percent(value: number): string
	return Text.Format("UI.Gacha.Percent", string.format("%g", math.floor(value * 100 + 0.5) / 100))
end

local function soulsOf(rarity: string): { string }
	local list = {}
	for id, soul in Config.Souls do
		if soul.Rarity == rarity then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

-- Ücretli rastgele ürünün oranları (CLAUDE.md kural 7): sandıkta eşya eşya, bilette ve otomatik
-- çağırmada nadirliğe ve Soul'a göre.
local function writeChestOdds(chestId: string)
	local chest = Config.Chests.Types[chestId]
	local items, bonus, weapons, counts = {}, {}, {}, {}
	for _, odds in Chests.ItemOdds(chestId) do
		local item = Config.Items[odds.Id]
		table.insert(items, {
			Name = Text.Get(item.DisplayNameKey),
			Icon = item.IconAssetId,
			Percent = percent(odds.Percent),
			Rarity = chest.Rarity,
		})
	end
	for _, odds in Chests.BonusOdds(chestId) do
		table.insert(
			bonus,
			{ Text = `{Text.Get(`Rarity.{odds.Rarity}`)} {percent(odds.Percent)}`, Rarity = odds.Rarity }
		)
	end
	for _, odds in Chests.WeaponOdds(chestId) do
		table.insert(weapons, {
			Text = Text.Format("UI.Shop.Odds.Weapon", Text.Get(`Rarity.{odds.Rarity}`), percent(odds.Percent)),
			Rarity = odds.Rarity,
		})
	end
	for index, chance in Chests.WeaponChances(chestId) do
		table.insert(counts, Text.Format("UI.Chest.WeaponCount", index, percent(chance)))
	end
	view.Odds.BonusTitle.Text = `{Text.Get("UI.Shop.Odds.BonusTitle")}  ·  {table.concat(counts, ", ")}`
	ShopView.showItems(view.Odds, items, bonus, weapons)
end

local function writeSoulOdds()
	local odds, bannerId = view.Odds, Config.Gacha.DefaultBanner
	odds.Items.Visible, odds.Souls.Visible = false, true
	local chances = Gacha.Odds(bannerId)
	for _, tile in odds.Rarities do
		local souls = soulsOf(tile.Rarity)
		local chance = chances[tile.Rarity :: Types.Rarity] or 0
		local have = 0
		for id, soul in tile.Souls do
			soul.Tick.Visible = ownedSouls[id] ~= nil
			have += if ownedSouls[id] then 1 else 0
		end
		tile.Name.Text = Text.Get(`Rarity.{tile.Rarity}`)
		tile.Percent.Text = percent(chance)
		tile.Each.Text = Text.Format("UI.Shop.Odds.Each", percent(chance / math.max(#souls, 1)))
		tile.Owned.Text = Text.Format("UI.Shop.Odds.Owned", have, #souls)
	end
	for index, bar in odds.Pity do
		local rule = Config.Gacha.Banners[bannerId].Pity[index]
		if rule then
			ShopView.setPity(
				bar,
				Text.Format("UI.Shop.Odds.Pity", Text.Get(`Rarity.{rule.Rarity}`)),
				pity[Gacha.PityKey(bannerId, rule.Rarity)] or 0,
				rule.Every
			)
		end
	end
end

local function writeSoulDetail()
	local odds, soulId = view.Odds, shownSoul
	odds.Detail.Frame.Visible = soulId ~= nil
	odds.Heading.Visible = soulId == nil
	if soulId == nil then
		return
	end
	local soul = Config.Souls[soulId]
	DesignKit.setTile(odds.Detail, soul.Rarity)
	odds.DetailIcon.Image = soul.IconAssetId
	odds.DetailName.Text = Text.Get(soul.DisplayNameKey)
	odds.DetailBack.Text = Text.Get("UI.Shop.Odds.Back")
	local chance = (Gacha.Odds(Config.Gacha.DefaultBanner)[soul.Rarity] or 0) / #soulsOf(soul.Rarity)
	odds.DetailTags[1].Text = Text.Get(`Rarity.{soul.Rarity}`)
	odds.DetailTags[2].Text = Text.Format("UI.Shop.Odds.Chance", percent(chance))
	odds.DetailTags[3].Text = Text.Get(if ownedSouls[soulId] then "UI.Shop.Odds.Have" else "UI.Shop.Odds.Missing")
	SoulDetail.set(odds.DetailRows, soulId)
end

local function renderOdds()
	local entry = shownOdds
	view.Odds.Root.Visible = entry ~= nil
	if entry == nil then
		shownSoul = nil
		return
	end
	view.Odds.Title.Text = `{entry.Name}: {Text.Get("UI.Shop.OddsTitle")}`
	view.Odds.Icon.Image = entry.Card.Icon.Image
	local chestId = next((entry.Product and entry.Product.Grant.Chests) or {})
	if chestId then
		writeChestOdds(chestId)
	else
		writeSoulOdds()
	end
	writeSoulDetail()
end

local function fillSouls()
	for _, tile in view.Odds.Rarities do
		local list = {}
		for _, id in soulsOf(tile.Rarity) do
			table.insert(list, { Id = id, Icon = Config.Souls[id].IconAssetId })
		end
		ShopView.fillSouls(tile, list)
		for id, soul in tile.Souls do
			soul.Button.Activated:Connect(function()
				shownSoul = id
				writeSoulDetail()
			end)
		end
	end
end

-- Satın alınabilir mi, değilse düğmede ne yazar (sunucu aynı kuralları ayrıca kontrol eder).
local function blockedText(entry: Entry): string?
	local product, pass = entry.Product, entry.Pass
	if product then
		if product.ProductId == 0 then
			return Text.Get("UI.Shop.Soon")
		end
		if product.Limit and (purchases[product.Key] or 0) >= product.Limit then
			return Text.Get("UI.Shop.Owned")
		end
		if product.BlockedByPass and passes[product.BlockedByPass] then
			return Text.Get("UI.Shop.Owned")
		end
		if product.Requires and (purchases[product.Requires] or 0) == 0 then
			return Text.Get(if product.Requires == "soul_slot_4" then "UI.Shop.NeedFirst" else "UI.Shop.Locked")
		end
	elseif pass then
		if pass.GamePassId == 0 then
			return Text.Get("UI.Shop.Soon")
		end
		if passes[pass.Key] then
			return Text.Get("UI.Shop.Owned")
		end
		for _, other in Config.Shop.Products do
			if other.BlockedByPass == pass.Key and (purchases[other.Key] or 0) > 0 then
				return Text.Get("UI.Shop.Owned")
			end
		end
	end
	return nil
end

local function isPaidRandom(entry: Entry): boolean
	return (entry.Product ~= nil and entry.Product.PaidRandom == true)
		or (entry.Pass ~= nil and entry.Pass.AutoRoll == true)
end

-- Ürün adı ve açıklaması (dil değişince de yeniden yazılır).
local function writeEntry(entry: Entry)
	local source = entry.Product or entry.Pass
	if source then
		entry.Name = Text.Get(source.NameKey)
		ShopView.writeCard(entry.Card, entry.Key, entry.Name, Text.Get(source.DescKey))
	end
end

local function writeBuy(button: TextButton, entry: Entry)
	local blocked = blockedText(entry)
	local owned = blocked == Text.Get("UI.Shop.Owned")
	button.Text = blocked or if entry.Price then DesignKit.number(entry.Price) else Text.Get("UI.Shop.Buy")
	local glyph = button:FindFirstChild("IconImage", true) :: ImageLabel
	DesignKit.setImage(glyph, if owned then "ui_g_check" elseif blocked then "ui_g_lock" else "ui_soul_i_robux")
	glyph.BackgroundTransparency = 1
	glyph.Visible = blocked ~= Text.Get("UI.Shop.Soon")
	DesignKit.setGloss(button, if owned then "Blue" elseif blocked then "Grey" else "Green")
	button:SetAttribute("Blocked", blocked ~= nil)
end

local function render()
	view.Screen.Title.Text = Text.Get("UI.Shop.Title")
	view.Tickets.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("RollTickets")) or 0)
	view.Gold.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	-- Nitelik gelene kadar kısıtlı say (sunucu da öyle sayar).
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	local cards = {}
	for _, entry in entries do
		local card, random = entry.Card, isPaidRandom(entry)
		card.Tile.Frame.Visible = not (restricted and random)
		card.Odds.Visible = random
		card.Have.Visible = entry.Product ~= nil and entry.Product.Grant.ReviveStones ~= nil
		card.HaveLabel.Text = Text.Format("UI.Shop.Have", reviveStones)
		writeBuy(card.Buy, entry)
		table.insert(cards, card)
	end
	ShopView.arrange(cards)
	-- Soul ekranından bakan kısıtlı oyuncu da oranları görür (altınla çağırabilir), satın alamaz.
	view.Odds.Buy.Visible = not restricted
	if shownOdds and restricted and returnTo == nil then
		shownOdds = nil
	end
	if shownOdds then
		writeBuy(view.Odds.Buy, shownOdds)
	end
	renderOdds()
end

-- Fiyatı Roblox'tan okur (ürün oluşturulmadıysa okunmaz).
local function fetchPrice(entry: Entry)
	local id, infoType
	if entry.Product and entry.Product.ProductId ~= 0 then
		id, infoType = entry.Product.ProductId, Enum.InfoType.Product
	elseif entry.Pass and entry.Pass.GamePassId ~= 0 then
		id, infoType = entry.Pass.GamePassId, Enum.InfoType.GamePass
	else
		return
	end
	local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, infoType)
	if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
		entry.Price = info.PriceInRobux
		render()
	end
end

local function buy(entry: Entry)
	if blockedText(entry) == nil then
		if entry.Pass then
			requestedPasses[entry.Key] = true
		end
		Remotes.ShopRequest:FireServer(entry.Key)
	end
end

local function addEntry(key: string, product: Types.ShopProduct?, pass: Types.ShopGamePass?, assetId: string?)
	local card = ShopView.card(view, key)
	local entry: Entry = { Key = key, Card = card, Product = product, Pass = pass, Name = key }
	-- Ürünün kendi ikonu; yoksa sandık veren üründe sandığın ikonu.
	local chestId = next((product and product.Grant.Chests) or {})
	if assetId == nil and chestId then
		DesignKit.setImage(card.Icon, DesignKit.chestImage(chestId))
		card.Icon.BackgroundTransparency = 1
	else
		UiBuild.setIcon(card.Tile.Frame, assetId)
	end
	card.Buy.Activated:Connect(function()
		buy(entry)
	end)
	card.Odds.Activated:Connect(function()
		shownOdds, shownSoul = entry, nil
		render()
	end)
	table.insert(entries, entry)
end

local function buildEntries()
	for _, pass in Config.Shop.GamePasses do
		addEntry(pass.Key, nil, pass, pass.IconAssetId)
	end
	for _, product in Config.Shop.Products do
		addEntry(product.Key, product, nil, product.IconAssetId)
	end
	table.sort(entries, function(a, b)
		return (table.find(ORDER, a.Key) or math.huge) < (table.find(ORDER, b.Key) or math.huge)
	end)
	for _, entry in entries do
		writeEntry(entry)
		task.spawn(fetchPrice, entry)
	end
end

local function purchaseCount(): number
	local count = 0
	for _, bought in purchases do
		count += tonumber(bought) or 0
	end
	return count
end

local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)

local function onState(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local before = purchaseCount()
	purchases = if type(payload.Purchases) == "table" then payload.Purchases else {}
	reviveStones = tonumber(payload.ReviveStones) or 0
	passes = {}
	local bought = false
	for _, key in if type(payload.Passes) == "table" then payload.Passes else {} do
		passes[key] = true
		-- Sahip olunan pass'ler girişten sonra da gelebilir: sadece bu oturumda istenen pass satın almadır.
		if requestedPasses[key] then
			requestedPasses[key] = nil
			bought = true
		end
	end
	if bought or (loaded and purchaseCount() > before) then
		Sfx.Play("PurchaseSuccess")
	end
	loaded = true
	render()
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		root.Visible = false
	end
end

-- Sahip olunan Soul'lar ve garanti sayaçları (oran penceresi).
local function onSouls(payload: any)
	if type(payload) ~= "table" then
		return
	end
	ownedSouls = if type(payload.Souls) == "table" then payload.Souls else {}
	pity = if type(payload.Pity) == "table" then payload.Pity else {}
	if shownOdds then
		renderOdds()
	end
end

local function bind()
	local openButton: TextButton
	gui = UiBuild.screen("ShopGui", {}, function(screen)
		openButton = LobbyMenu.button(screen, "Shop")
		view = ShopView.build(screen)
	end)
	root = view.Screen.Root
	UiBuild.setText(openButton, "UI.Shop.Open")
	FullScreen.Bind(gui, root)
	-- Ekran menü düğmesiyle her yerde, bölgeye girince de kendiliğinden açılır (Util/LobbyZones).
	LobbyZones.watch("zone_shop", root)
	openButton.Activated:Connect(function()
		root.Visible = not root.Visible
	end)
	view.Screen.Close.Activated:Connect(function()
		root.Visible = false
	end)
	local odds = view.Odds
	odds.Close.Activated:Connect(function()
		shownOdds = nil
		renderOdds()
		local back = returnTo
		if back then
			root.Visible = false
			back.Visible = true
		end
	end)
	odds.DetailBack.Activated:Connect(function()
		shownSoul = nil
		writeSoulDetail()
	end)
	odds.Buy.Activated:Connect(function()
		if shownOdds then
			buy(shownOdds)
		end
	end)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if root.Visible then
			return -- ShowSoulOdds pencereyi oranlarla açar; olay sonradan gelirse silmesin
		end
		shownOdds, returnTo = nil, nil
		renderOdds()
	end)
	fillSouls()
	buildEntries()
end

-- Soul çağırmanın tam oran listesini açar (Soul ekranındaki Ayrıntılar). from: kapanınca dönülecek pencere.
function ShopController.ShowSoulOdds(_self: typeof(ShopController), from: GuiObject)
	for _, entry in entries do
		if entry.Product and entry.Product.Grant.Tickets then
			from.Visible = false
			root.Visible = true
			returnTo = from
			shownOdds, shownSoul = entry, nil
			render()
			return
		end
	end
end

-- Test için: ekranın görünen hali ("key=düğme yazısı", gizliler "key=gizli").
function ShopController.GetState(_self: typeof(ShopController)): { [string]: any }
	local rows = {}
	for _, entry in entries do
		table.insert(rows, `{entry.Key}={if entry.Card.Tile.Frame.Visible then entry.Card.Buy.Text else "gizli"}`)
	end
	return {
		Enabled = gui.Enabled,
		ReviveStones = reviveStones,
		Rows = table.concat(rows, " | "),
	}
end

function ShopController:Init()
	bind()
	render()
	Remotes.ShopState.OnClientEvent:Connect(onState)
	Remotes.SoulState.OnClientEvent:Connect(onSouls)
	Text.OnChanged(function()
		for _, entry in entries do
			writeEntry(entry)
		end
		render()
	end)
	for _, attribute in { "PaidRandomItemsRestricted", "RollTickets", "Gold" } do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(render)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function ShopController:Start() end

return ShopController
