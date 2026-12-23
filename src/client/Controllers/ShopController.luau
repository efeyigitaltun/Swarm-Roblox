--!strict
-- Mağaza ekranı (lobide). Ürünler Config/Shop'tan çizilir; fiyat Roblox'tan (GetProductInfoAsync) okunur.
-- Ücretli rastgele ürünlerin oranları satın almadan önce gösterilir; oyuncu PaidRandomItemsRestricted
-- ise bu ürünler gizlenir (sunucu da kabul etmez). İstemci sadece ürün Key'i gönderir (ShopRequest);
-- satın alma penceresini sunucu açar.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   ShopGui > OpenButton, ShopFrame > TitleLabel, StatusLabel, ListFrame, CloseButton.
--   İsteğe bağlı: ShopFrame/ListFrame/EntryTemplate (GuiObject; NameLabel, DescLabel, BuyButton).
--   İsteğe bağlı: ShopFrame/TabsFrame > Tab_Chests, Tab_Tickets, Tab_Extras, Tab_Passes (GuiButton);
--   yoksa sekme yok, bütün ürünler tek listede ve başlık "Mağaza".
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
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
	Category: string,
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
local titleLabel: TextLabel
local tabButtons: { [string]: GuiButton } = {}
local currentTab: string? = nil -- nil = sekme yok (şablonda TabsFrame yoksa)
local tabPicked = false -- oyuncu sekme seçti mi (seçmediyse ilk dolu sekme gösterilir)

-- Görsel sabitler (yer tutucu; Kişi 3'ün şablonu kendi renklerini kullanır).
local PANEL_COLOR = Color3.fromRGB(40, 22, 22)
local CARD_COLOR = Color3.fromRGB(105, 38, 32)
local GOLD = Color3.fromRGB(235, 185, 70)
local GOLD_TEXT = Color3.fromRGB(255, 215, 110)
local DARK_TEXT = Color3.fromRGB(60, 35, 10)
local BLOCKED_COLOR = Color3.fromRGB(90, 80, 75)
local TAB_COLOR = Color3.fromRGB(70, 40, 35)
local TAB_ACTIVE = Color3.fromRGB(150, 95, 40)
local DESC_HEIGHT = 600 -- px; açıklamanın en uzun hâlinden büyük (kayan alan yazının boyu kadar)

-- Sekmeler: ürün ne veriyorsa o sekmede durur (sırayla).
local TABS: { string } = { "Chests", "Tickets", "Extras", "Passes" }
local TAB_KEYS: { [string]: string } = {
	Chests = "UI.Shop.Tab.Chests",
	Tickets = "UI.Shop.Tab.Tickets",
	Extras = "UI.Shop.Tab.Extras",
	Passes = "UI.Shop.Tab.Passes",
}

local function goldStroke(parent: Instance, thickness: number)
	make("UIStroke", {
		Thickness = thickness,
		Color = GOLD,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

-- Düzen (örnek ekran): üstte para göstergesi, altında sekmeler ve sağda X; ortada büyük altın başlık
-- (seçili sekme); altında ürün kartları ızgarası.
local function placeholder(screen: ScreenGui)
	LobbyMenu.button(screen, "Shop")
	local panel = make("Frame", {
		Name = "ShopFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(860, 560),
		BackgroundColor3 = PANEL_COLOR,
		BackgroundTransparency = 0.05,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	goldStroke(panel, 2)
	UiBuild.fitPanel(panel)
	-- Para göstergesi (diriltme taşı).
	local status = label("StatusLabel", panel, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(240, 30),
		BackgroundColor3 = Color3.fromRGB(25, 15, 15),
		BackgroundTransparency = 0,
		TextScaled = false,
		TextSize = 18,
		TextColor3 = GOLD_TEXT,
		Font = Enum.Font.GothamBold,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 15) }, status)
	-- Sekmeler.
	local tabs = make("Frame", {
		Name = "TabsFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -40, 0, 50),
		Size = UDim2.new(1, -100, 0, 40),
		BackgroundTransparency = 1,
	}, panel)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabs)
	for index, tab in TABS do
		local tabButton = button(`Tab_{tab}`, tabs, "", {
			Size = UDim2.fromOffset(160, 38),
			BackgroundColor3 = TAB_COLOR,
			LayoutOrder = index,
		})
		goldStroke(tabButton, 1)
	end
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 52),
		Size = UDim2.fromOffset(90, 36),
		BackgroundColor3 = Color3.fromRGB(150, 50, 50),
	})
	-- Başlık: seçili sekmenin adı, iki yanında altın çizgi.
	label("TitleLabel", panel, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.fromOffset(360, 40),
		TextColor3 = GOLD_TEXT,
		TextStrokeTransparency = 0.4,
		Font = Enum.Font.GothamBlack,
	})
	for _, side in { -1, 1 } do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * 270, 0, 120),
			Size = UDim2.fromOffset(150, 3),
			BackgroundColor3 = GOLD,
			BorderSizePixel = 0,
		}, panel)
	end
	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(16, 150),
		Size = UDim2.new(1, -32, 1, -166),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(260, 380),
		CellPadding = UDim2.fromOffset(12, 12),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
end

-- Ürün kartı: üstte ad, ortada büyük ikon, altında açıklama, en altta altın fiyat düğmesi.
local function placeholderEntry(): GuiObject
	local card = make("Frame", {
		BackgroundColor3 = CARD_COLOR,
		BorderSizePixel = 0,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, card)
	goldStroke(card, 2)
	label("NameLabel", card, {
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, 30),
		TextColor3 = GOLD_TEXT,
		TextStrokeTransparency = 0.5,
		Font = Enum.Font.GothamBlack,
	})
	local iconBack = make("Frame", {
		Name = "IconBack",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(150, 150),
		BackgroundColor3 = Color3.fromRGB(140, 60, 40),
		BorderSizePixel = 0,
	}, card)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, iconBack)
	make("ImageLabel", {
		Name = "IconImage",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 34),
		Size = UDim2.fromOffset(170, 170),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
	}, card)
	label("DescLabel", card, {
		Position = UDim2.fromOffset(10, 206),
		Size = UDim2.new(1, -20, 1, -262),
		TextScaled = false,
		TextSize = 13,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
	})
	local buy = button("BuyButton", card, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -16, 0, 42),
		BackgroundColor3 = GOLD,
		TextColor3 = DARK_TEXT,
	})
	goldStroke(buy, 1)
	return card
end

-- Ücretli chest'in oranları (CLAUDE.md kural 7): garanti item'lar eşit şanslı, yüzde bir kez yazılır; sonra
-- fazladan çıkan item'ların nadirlik yüzdeleri (her biri ayrı çekilir).
local function oddsText(product: Types.ShopProduct): string?
	local chestId = next(product.Grant.Chests or {})
	if not product.PaidRandom or chestId == nil then
		return nil
	end
	local function percentText(percent: number): string
		return Text.Format("UI.Gacha.Percent", string.format("%.4g", percent))
	end
	local names = {}
	local percent = ""
	for _, odds in Chests.ItemOdds(chestId) do
		percent = percentText(odds.Percent)
		table.insert(names, Text.Get(Config.Items[odds.Id].DisplayNameKey))
	end
	local bonus = {}
	for _, odds in Chests.BonusOdds(chestId) do
		table.insert(bonus, `{Text.Get("Rarity." .. odds.Rarity)} {percentText(odds.Percent)}`)
	end
	local rarity = Text.Get("Rarity." .. Config.Chests.Types[chestId].Rarity)
	return Text.Format("UI.Shop.Odds", rarity, percent, table.concat(names, ", "), table.concat(bonus, ", "))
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
	local function allowed(entry: Entry): boolean
		local paidRandom = (entry.Product and entry.Product.PaidRandom) or (entry.Pass and entry.Pass.AutoRoll)
		return not (restricted and paidRandom)
	end
	-- Boş kalan sekme gizlenir; seçili sekme boşaldıysa ilk dolu sekmeye geçilir.
	if next(tabButtons) then
		local filled: { [string]: boolean } = {}
		for _, entry in entries do
			if allowed(entry) then
				filled[entry.Category] = true
			end
		end
		if not tabPicked or currentTab == nil or not filled[currentTab] then
			currentTab = nil
			for _, tab in TABS do
				if filled[tab] then
					currentTab = tab
					break
				end
			end
		end
		for tab, tabButton in tabButtons do
			tabButton.Visible = filled[tab] == true
			tabButton.BackgroundColor3 = if tab == currentTab then TAB_ACTIVE else TAB_COLOR
		end
	end
	titleLabel.Text = Text.Get(if currentTab then TAB_KEYS[currentTab] else "UI.Shop.Title")
	for _, entry in entries do
		entry.Frame.Visible = allowed(entry) and (currentTab == nil or entry.Category == currentTab)
		local blocked = blockedText(entry)
		entry.Buy.Text = blocked
			or if entry.Price then Text.Format("UI.Shop.Price", entry.Price) else Text.Get("UI.Shop.Buy")
		entry.Buy.AutoButtonColor = blocked == nil
		if entryTemplate == nil then
			entry.Buy.BackgroundColor3 = if blocked then BLOCKED_COLOR else GOLD
		end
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
	-- Sandık oranları karta sığmaz: açıklama kendi içinde kayar.
	local scroll = make("ScrollingFrame", {
		Name = "DescScroll",
		AnchorPoint = descLabel.AnchorPoint,
		Position = descLabel.Position,
		Size = descLabel.Size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
	}, descLabel.Parent :: Instance) :: ScrollingFrame
	descLabel.AnchorPoint = Vector2.zero
	descLabel.Position = UDim2.new()
	descLabel.Size = UDim2.new(1, -6, 0, DESC_HEIGHT)
	descLabel.TextYAlignment = Enum.TextYAlignment.Top
	descLabel.Parent = scroll
	local function fitCanvas()
		scroll.CanvasSize = UDim2.fromOffset(0, descLabel.TextBounds.Y + 4)
	end
	descLabel:GetPropertyChangedSignal("TextBounds"):Connect(fitCanvas)
	fitCanvas()
	local buy = UiBuild.get(row, "BuyButton") :: TextButton
	row.Parent = listFrame
	local entry: Entry =
		{ Key = key, Frame = row, Buy = buy, NameLabel = nameLabel, DescLabel = descLabel, Category = "Extras" }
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
		entry.Category = if product.Grant.Chests then "Chests" elseif product.Grant.Tickets then "Tickets" else "Extras"
		-- Ürünün kendi ikonu; yoksa sandık veren üründe sandığın ikonu.
		local chestId = next(product.Grant.Chests or {})
		UiBuild.setIcon(
			entry.Frame,
			product.IconAssetId or (if chestId then Config.Chests.Types[chestId].IconAssetId else nil)
		)
	end
	for index, pass in Config.Shop.GamePasses do
		local entry = addEntry(pass.Key, 100 + index)
		entry.Pass = pass
		entry.Category = "Passes"
		UiBuild.setIcon(entry.Frame, pass.IconAssetId)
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
	titleLabel = UiBuild.get(gui, "ShopFrame/TitleLabel")
	-- Sekmeler (isteğe bağlı).
	local tabsFrame = frame:FindFirstChild("TabsFrame")
	if tabsFrame then
		for _, tab in TABS do
			local tabButton = tabsFrame:FindFirstChild(`Tab_{tab}`)
			if tabButton and tabButton:IsA("GuiButton") then
				tabButtons[tab] = tabButton
				UiBuild.setText(tabButton, TAB_KEYS[tab])
				tabButton.Activated:Connect(function()
					currentTab = tab
					tabPicked = true
					render()
				end)
			end
		end
	end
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
		ChestDesc = chest and (UiBuild.get(chest, "DescScroll/DescLabel") :: TextLabel).Text,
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
