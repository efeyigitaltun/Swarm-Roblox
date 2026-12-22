--!strict
-- Antrenman alanının ekranı (sunucu: TrainingService). Oyuncu alana ışınlanınca sunucu TrainingState
-- gönderir ve ekran açılır; nil gelince kapanır.
--
--   TrainingGui > TrainingFrame > WeaponLabel, DpsLabel, TotalLabel, BestLabel, ListFrame, LevelsFrame,
--                                 ResetButton, ExitButton
--     ListFrame'de "WeaponTemplate" (GuiButton; içinde isteğe bağlı IconImage ve NameLabel) varsa her silah
--     için kopyalanır, LevelsFrame'de "LevelTemplate" (TextButton) varsa her seviye için.
--
-- Kuklanın üstünde de aynı sayılar yazar (DummyGui). Hasarı sunucu hesaplar; istemci sadece silah ve
-- seviye seçer (TrainingRequest), değerleri gösterir (TrainingStats).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	TrainingFrame = "GuiObject",
	["TrainingFrame/WeaponLabel"] = "TextLabel",
	["TrainingFrame/DpsLabel"] = "TextLabel",
	["TrainingFrame/TotalLabel"] = "TextLabel",
	["TrainingFrame/BestLabel"] = "TextLabel",
	["TrainingFrame/ListFrame"] = "GuiObject",
	["TrainingFrame/LevelsFrame"] = "GuiObject",
	["TrainingFrame/ResetButton"] = "GuiButton",
	["TrainingFrame/ExitButton"] = "GuiButton",
}

-- Görsel sabitler (Kişi 3 değiştirecek).
local RARITY_ORDER: { [string]: number } = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }
local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(90, 200, 90),
	Rare = Color3.fromRGB(80, 160, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 70, 90),
}
local GOLD = Color3.fromRGB(255, 215, 90)
local PANEL_SIZE = Vector2.new(640, 212)
local PHONE_SIDE = 150 -- telefonda solda joystick, sağda zıplama tuşu: panel bu kadar içeride kalır (piksel)
local DUMMY_GUI_HEIGHT = 10 -- kukla göstergesinin zeminden yüksekliği (stud)

type State = { Weapon: string, Level: number, Dummy: Vector3 }

local TrainingController = {}

local gui: ScreenGui
local frame: GuiObject
local weaponLabel: TextLabel
local dpsLabel: TextLabel
local totalLabel: TextLabel
local bestLabel: TextLabel
local listFrame: GuiObject
local levelsFrame: GuiObject
local weaponButtons: { [string]: GuiButton } = {}
local levelButtons: { GuiButton } = {}
local dummyPart: Part
local dummyDps: TextLabel
local dummyTotal: TextLabel
local state: State? = nil
local dps, total, best = 0, 0, 0

local function placeholder(screen: ScreenGui)
	local panel = make("Frame", {
		Name = "TrainingFrame",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	local scale = make("UIScale", {}, panel) :: UIScale
	UiBuild.onViewport(function(isPhone, viewport)
		local width = if isPhone then viewport.X - PHONE_SIDE * 2 else viewport.X - 24
		scale.Scale = math.clamp(width / PANEL_SIZE.X, 0.5, 1)
	end)
	label("WeaponLabel", panel, {
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(230, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("DpsLabel", panel, {
		Position = UDim2.fromOffset(250, 8),
		Size = UDim2.fromOffset(110, 26),
		TextColor3 = GOLD,
	})
	label("TotalLabel", panel, {
		Position = UDim2.fromOffset(364, 10),
		Size = UDim2.fromOffset(110, 22),
		Font = Enum.Font.Gotham,
	})
	label("BestLabel", panel, {
		Position = UDim2.fromOffset(478, 10),
		Size = UDim2.fromOffset(150, 22),
		Font = Enum.Font.Gotham,
	})
	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(12, 42),
		Size = UDim2.new(1, -24, 0, 118),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
	}, panel) :: ScrollingFrame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	-- Seçili silahın kalın çerçevesi kenarda kesilmesin.
	make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3) }, list)
	local levels = make("Frame", {
		Name = "LevelsFrame",
		Position = UDim2.fromOffset(12, 168),
		Size = UDim2.fromOffset(330, 34),
		BackgroundTransparency = 1,
	}, panel) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, levels)
	button("ResetButton", panel, "", {
		Position = UDim2.fromOffset(354, 168),
		Size = UDim2.fromOffset(110, 34),
	})
	button("ExitButton", panel, "", {
		Position = UDim2.fromOffset(472, 168),
		Size = UDim2.fromOffset(156, 34),
		BackgroundColor3 = UiBuild.ACCENT,
	})
end

-- "1234567" -> "1,234,567"
local function group(value: number): string
	local text = string.format("%d", value)
	local grouped = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	return if string.sub(grouped, 1, 1) == "," then string.sub(grouped, 2) else grouped
end

-- Nadirliğe göre; her silahın hemen ardından kendi evrimi.
local function sortedWeapons(): { string }
	local bases: { Types.WeaponConfig } = {}
	for _, weapon in Config.Weapons do
		if not weapon.IsEvolution then
			table.insert(bases, weapon)
		end
	end
	table.sort(bases, function(a: Types.WeaponConfig, b: Types.WeaponConfig)
		local ra, rb = RARITY_ORDER[a.Rarity] or 0, RARITY_ORDER[b.Rarity] or 0
		if ra ~= rb then
			return ra < rb
		end
		return a.Id < b.Id
	end)
	local ids = {}
	for _, weapon in bases do
		table.insert(ids, weapon.Id)
		if weapon.EvolvesInto then
			table.insert(ids, weapon.EvolvesInto)
		end
	end
	return ids
end

local function weaponPlaceholder(rarity: string): TextButton
	local entry = button("WeaponTemplate", listFrame, "", { Size = UDim2.fromOffset(96, 104) })
	make("UIStroke", {
		Name = "RarityStroke",
		Color = RARITY_COLORS[rarity] or RARITY_COLORS.Common,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, entry)
	make("ImageLabel", {
		Name = "IconImage",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(56, 56),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
	}, entry)
	label("NameLabel", entry, {
		Position = UDim2.new(0, 3, 1, -40),
		Size = UDim2.new(1, -6, 0, 38),
		TextScaled = false,
		TextSize = 16,
		TextWrapped = true,
	})
	return entry
end

local function request(weaponId: string, level: number)
	Remotes.TrainingRequest:FireServer("Weapon", weaponId, level)
end

-- Silah düğmeleri bir kez kurulur (Init); sonra sadece seçim vurgusu değişir.
local function buildWeapons()
	local template = listFrame:FindFirstChild("WeaponTemplate")
	if template and template:IsA("GuiButton") then
		template.Visible = false
	end
	for index, id in sortedWeapons() do
		local weapon = Config.Weapons[id]
		local entry: GuiButton
		if template and template:IsA("GuiButton") then
			entry = template:Clone()
			entry.Visible = true
			entry.Parent = listFrame
		else
			entry = weaponPlaceholder(weapon.Rarity)
		end
		entry.Name = id
		entry.LayoutOrder = index
		UiBuild.setIcon(entry, CardImages.WeaponIcons[id] or weapon.IconAssetId)
		local nameLabel = entry:FindFirstChild("NameLabel", true)
		if nameLabel then
			UiBuild.setText(nameLabel, weapon.DisplayNameKey)
		end
		entry.Activated:Connect(function()
			-- Seviye korunur (evrimler tek seviyelidir).
			local level = if state then state.Level else 1
			request(id, math.min(level, weapon.MaxLevel))
		end)
		weaponButtons[id] = entry
	end
end

local function buildLevels()
	local template = levelsFrame:FindFirstChild("LevelTemplate")
	if template and template:IsA("GuiButton") then
		template.Visible = false
	end
	local count = 1
	for _, weapon in Config.Weapons do
		count = math.max(count, weapon.MaxLevel)
	end
	for level = 1, count do
		local entry: GuiButton
		if template and template:IsA("GuiButton") then
			entry = template:Clone()
			entry.Parent = levelsFrame
		else
			entry = button("LevelTemplate", levelsFrame, "", { Size = UDim2.new(1 / count, -6, 1, 0) })
		end
		entry.Name = `Level_{level}`
		entry.LayoutOrder = level
		entry.Activated:Connect(function()
			if state then
				request(state.Weapon, level)
			end
		end)
		levelButtons[level] = entry
	end
end

local function renderStats()
	dpsLabel.Text = Text.Format("UI.Training.Dps", group(dps))
	totalLabel.Text = Text.Format("UI.Training.Total", group(total))
	bestLabel.Text = Text.Format("UI.Training.Best", group(best))
	dummyDps.Text = dpsLabel.Text
	dummyTotal.Text = totalLabel.Text
end

local function render()
	local current = state
	local shown = current ~= nil and ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	frame.Visible = shown
	local dummyGui = dummyPart:FindFirstChildOfClass("BillboardGui")
	if dummyGui then
		dummyGui.Enabled = shown
	end
	if current == nil then
		return
	end
	dummyPart.Position = current.Dummy + Vector3.new(0, DUMMY_GUI_HEIGHT, 0)
	local weapon = Config.Weapons[current.Weapon]
	local name = Text.Get(weapon.DisplayNameKey)
	weaponLabel.Text = if weapon.IsEvolution
		then Text.Format("UI.Training.TitleEvolution", name)
		else Text.Format("UI.Training.Title", name, current.Level)
	for id, entry in weaponButtons do
		local selected = id == current.Weapon
		entry.BackgroundColor3 = if selected then UiBuild.ACCENT else UiBuild.BUTTON
		local stroke = entry:FindFirstChild("RarityStroke")
		if stroke and stroke:IsA("UIStroke") then
			stroke.Thickness = if selected then 3 else 1
		end
	end
	for level, entry in levelButtons do
		entry.Visible = level <= weapon.MaxLevel and weapon.MaxLevel > 1
		entry.BackgroundColor3 = if level == current.Level then UiBuild.ACCENT else UiBuild.BUTTON
		if entry:IsA("TextButton") then
			entry.Text = Text.Format("UI.Training.Level", level)
		end
	end
	renderStats()
end

-- Kuklanın üstündeki gösterge: her oyuncu kendi sayılarını görür, bu yüzden istemcide durur.
local function buildDummyGui()
	dummyPart = make("Part", {
		Name = "TrainingDummyGui",
		Size = Vector3.one * 0.1,
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, workspace) :: Part
	local billboard = make("BillboardGui", {
		Name = "DummyGui",
		Size = UDim2.fromScale(12, 4),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 150,
		ResetOnSpawn = false,
		Enabled = false,
	}, dummyPart) :: BillboardGui
	dummyDps = label("DummyDpsLabel", billboard, {
		Size = UDim2.fromScale(1, 0.62),
		TextColor3 = GOLD,
		TextStrokeTransparency = 0.2,
	})
	dummyTotal = label("DummyTotalLabel", billboard, {
		Position = UDim2.fromScale(0, 0.64),
		Size = UDim2.fromScale(1, 0.34),
		TextStrokeTransparency = 0.3,
	})
end

function TrainingController:Init()
	gui = UiBuild.screen("TrainingGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "TrainingFrame")
	weaponLabel = UiBuild.get(gui, "TrainingFrame/WeaponLabel")
	dpsLabel = UiBuild.get(gui, "TrainingFrame/DpsLabel")
	totalLabel = UiBuild.get(gui, "TrainingFrame/TotalLabel")
	bestLabel = UiBuild.get(gui, "TrainingFrame/BestLabel")
	listFrame = UiBuild.get(gui, "TrainingFrame/ListFrame")
	levelsFrame = UiBuild.get(gui, "TrainingFrame/LevelsFrame")
	UiBuild.setTexts(gui, {
		["TrainingFrame/ResetButton"] = "UI.Training.Reset",
		["TrainingFrame/ExitButton"] = "UI.Training.Exit",
	})
	buildWeapons()
	buildLevels()
	buildDummyGui()

	local resetButton: GuiButton = UiBuild.get(gui, "TrainingFrame/ResetButton")
	resetButton.Activated:Connect(function()
		Remotes.TrainingRequest:FireServer("Reset")
	end)
	local exitButton: GuiButton = UiBuild.get(gui, "TrainingFrame/ExitButton")
	exitButton.Activated:Connect(function()
		Remotes.TrainingRequest:FireServer("Exit")
	end)
	Remotes.TrainingState.OnClientEvent:Connect(function(received: State?)
		state = received
		dps, total, best = 0, 0, 0
		render()
	end)
	Remotes.TrainingStats.OnClientEvent:Connect(function(newDps: number, newTotal: number, newBest: number)
		if state then
			dps, total, best = newDps, newTotal, newBest
			renderStats()
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(render)
	Text.OnChanged(render)
	render()
end

-- Test için: ekranın görünen hali.
function TrainingController.GetState(_self: typeof(TrainingController)): { [string]: any }
	return { Visible = frame.Visible, Weapon = weaponLabel.Text, Dps = dps, Total = total, Best = best }
end

function TrainingController:Start() end

return TrainingController
