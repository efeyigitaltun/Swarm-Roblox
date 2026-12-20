--!strict
-- Mağaza ekranı (lobide). Ürünler Config/Shop'tan çizilir; fiyat Roblox'tan (GetProductInfoAsync) okunur.
-- Ücretli rastgele ürünlerin oranları satın almadan önce gösterilir; oyuncu PaidRandomItemsRestricted
-- ise bu ürünler gizlenir (sunucu da kabul etmez). İstemci sadece ürün Key'i gönderir (ShopRequest);
-- satın alma penceresini sunucu açar.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   ShopGui > OpenButton, ShopFrame > TitleLabel, StatusLabel, ListFrame, CloseButton.
--   İsteğe bağlı: ShopFrame/ListFrame/EntryTemplate (GuiObject; NameLabel, DescLabel, BuyButton).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	ShopFrame = "GuiObject",
	["ShopFrame/TitleLabel"] = "TextLabel",
	["ShopFrame/StatusLabel"] = "TextLabel",
	["ShopFrame/ListFrame"] = "GuiObject",
	["ShopFrame/CloseButton"] = "GuiButton",
}
local ENTRY_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	DescLabel = "TextLabel",
	BuyButton = "TextButton",
}

type Entry = {
	Key: string,
	Frame: GuiObject,
	Buy: TextButton,
	Product: Types.ShopProduct?,
	Pass: Types.ShopGamePass?,
	Price: number?,
	NameLabel: TextLabel,
	DescLabel: TextLabel,
}

local ShopController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local frame: GuiObject
local listFrame: GuiObject
local statusLabel: TextLabel
local entryTemplate: GuiObject? = nil
local entries: { Entry } = {}
local purchases: { [string]: number } = {}
local passes: { [string]: boolean } = {}
local requestedPasses: { [string]: boolean } = {} -- bu oturumda satın alma penceresi istenen pass'ler
local reviveStones = 0

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {
		BackgroundColor3 = Color3.fromRGB(150, 110, 30),
	})
	UiBuild.menuSlot(menuButton, 5)
	local panel = make("Frame", {
		Name = "ShopFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 520),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 30) })
	label("StatusLabel", panel, {
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 20),
		TextScaled = false,
		TextSize = 15,
		Font = Enum.Font.GothamMedium,
	})
	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(12, 70),
		Size = UDim2.new(1, -24, 1, -126),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function placeholderEntry(): GuiObject
	local row = make("Frame", {
		Size = UDim2.new(1, -10, 0, 72),
		BackgroundColor3 = Color3.fromRGB(45, 45, 58),
		BorderSizePixel = 0,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	label("NameLabel", row, {
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(1, -150, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("DescLabel", row, {
		Position = UDim2.fromOffset(10, 28),
		Size = UDim2.new(1, -150, 0, 40),
		TextScaled = false,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
	})
	button("BuyButton", row, "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(120, 36),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	UiBuild.iconSlot(row, 60, { "NameLabel", "DescLabel" })
	return row
end

-- Ücretli rastgele ürünün oranları (toplam %100; CLAUDE.md kural 7).
local function oddsText(product: Types.ShopProduct): string?
	if not product.PaidRandom or product.Grant.Chests == nil then
		return nil
	end
	local parts = {}
	for _, odds in Chests.ItemOdds() do
		local item = Config.Items[odds.Id]
		table.insert(parts, `{Text.Get(item.DisplayNameKey)} %{string.format("%.1f", odds.Percent)}`)
	end
	return Text.Format("UI.Shop.Odds", table.concat(parts, ", "))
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
			return Text.Get("UI.Shop.Locked")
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

-- Ürün adı ve açıklaması (dil değişince de yeniden yazılır).
local function writeEntry(entry: Entry)
	if entry.Product then
		local product = entry.Product
		local lines = { Text.Get(product.DescKey) }
		local odds = oddsText(product)
		if odds then
			table.insert(lines, odds)
		end
		entry.NameLabel.Text = Text.Get(product.NameKey)
		entry.DescLabel.Text = table.concat(lines, " ")
	elseif entry.Pass then
		local pass = entry.Pass
		entry.NameLabel.Text = Text.Get(pass.NameKey)
		entry.DescLabel.Text = `{Text.Get(pass.DescKey)} {Text.Get("UI.Shop.Pass")}`
	end
end

local function render()
	statusLabel.Text = Text.Format("UI.Shop.Status", reviveStones)
	-- Nitelik gelene kadar kısıtlı say (sunucu da öyle sayar).
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	for _, entry in entries do
		local paidRandom = (entry.Product and entry.Product.PaidRandom) or (entry.Pass and entry.Pass.AutoRoll)
		entry.Frame.Visible = not (restricted and paidRandom)
		local blocked = blockedText(entry)
		entry.Buy.Text = blocked
			or if entry.Price then Text.Format("UI.Shop.Price", entry.Price) else Text.Get("UI.Shop.Buy")
		entry.Buy.AutoButtonColor = blocked == nil
		entry.Buy:SetAttribute("Blocked", blocked ~= nil)
	end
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

local function addEntry(key: string, order: number): Entry
	local template = entryTemplate
	local row = if template then template:Clone() else placeholderEntry()
	row.Name = key
	row.Visible = true
	row.LayoutOrder = order
	local nameLabel = UiBuild.get(row, "NameLabel") :: TextLabel
	local descLabel = UiBuild.get(row, "DescLabel") :: TextLabel
	local buy = UiBuild.get(row, "BuyButton") :: TextButton
	row.Parent = listFrame
	local entry: Entry = { Key = key, Frame = row, Buy = buy, NameLabel = nameLabel, DescLabel = descLabel }
	buy.Activated:Connect(function()
		if blockedText(entry) == nil then
			if entry.Pass then
				requestedPasses[key] = true
			end
			Remotes.ShopRequest:FireServer(key)
		end
	end)
	table.insert(entries, entry)
	return entry
end

local function buildEntries()
	for index, product in Config.Shop.Products do
		local entry = addEntry(product.Key, index)
		entry.Product = product
		-- Sandık veren üründe sandığın ikonu.
		local chestId = next(product.Grant.Chests or {})
		UiBuild.setIcon(entry.Frame, if chestId then Config.Chests.Types[chestId].IconAssetId else nil)
	end
	for index, pass in Config.Shop.GamePasses do
		local entry = addEntry(pass.Key, 100 + index)
		entry.Pass = pass
	end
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
		frame.Visible = false
	end
end

local function bind()
	gui = UiBuild.screen("ShopGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "ShopFrame")
	listFrame = UiBuild.get(gui, "ShopFrame/ListFrame")
	statusLabel = UiBuild.get(gui, "ShopFrame/StatusLabel")
	local template = listFrame:FindFirstChild("EntryTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ENTRY_SPEC)
		if #missing == 0 then
			template.Visible = false
			entryTemplate = template
		else
			warn(`[UI] ShopGui EntryTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu satır kullanılıyor.`)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Shop.Open",
		["ShopFrame/TitleLabel"] = "UI.Shop.Title",
		["ShopFrame/CloseButton"] = "UI.Gacha.Close",
	})
	local openButton = UiBuild.get(gui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(gui, "ShopFrame/CloseButton") :: GuiButton
	-- Menü düğmesi oyuncuyu lobideki bölgeye ışınlar; ekran bölgeye girince açılır (Util/LobbyZones).
	LobbyZones.bind("zone_shop", frame, openButton)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	buildEntries()
end

-- Test için: ekranın görünen hali ("key=düğme yazısı", gizliler "key=gizli").
function ShopController.GetState(_self: typeof(ShopController)): { [string]: any }
	local rows = {}
	for _, entry in entries do
		table.insert(rows, `{entry.Key}={if entry.Frame.Visible then entry.Buy.Text else "gizli"}`)
	end
	local chest = listFrame:FindFirstChild("chest_mythic")
	return {
		Enabled = gui.Enabled,
		Status = statusLabel.Text,
		Rows = table.concat(rows, " | "),
		ChestDesc = chest and (UiBuild.get(chest, "DescLabel") :: TextLabel).Text,
	}
end

function ShopController:Init()
	bind()
	render()
	Remotes.ShopState.OnClientEvent:Connect(onState)
	Text.OnChanged(function()
		for _, entry in entries do
			writeEntry(entry)
		end
		render()
	end)
	localPlayer:GetAttributeChangedSignal("PaidRandomItemsRestricted"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function ShopController:Start() end

return ShopController
