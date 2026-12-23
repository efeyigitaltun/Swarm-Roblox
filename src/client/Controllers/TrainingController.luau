--!strict
-- Antrenman alanının ekranı (sunucu: TrainingService). Oyuncu alana ışınlanınca sunucu TrainingState
-- gönderir ve ekran açılır; nil gelince kapanır.
--
--   TrainingGui > TrainingFrame
--     her zaman görünen küçük şerit: ToggleButton (paneli açar / kapatır), DpsLabel, HealthLabel, SkillButton,
--       UltimateButton, HealthBarFrame > HealthFillFrame (can), ShieldFillFrame (kalkan, canın sağında)
--     BodyFrame (sadece panel açıkken): WeaponsTabButton, SoulsTabButton, WeaponLabel, TotalLabel, BestLabel,
--       ListFrame, LevelsFrame, HitButton, ResetButton, ExitButton
--     ListFrame'de "WeaponTemplate" (GuiButton; içinde isteğe bağlı IconImage NameLabel ve RarityLabel) varsa her silah
--     ve Soul için kopyalanır, LevelsFrame'de "LevelTemplate" (TextButton) varsa her seviye / Tier için.
--
-- Alana gelince panel kapalıdır: görüşü kapatmaz. İki sekme (silahlar, Soul'lar) aynı listeyi paylaşır.
-- Q ve ulti düğmelerini Util/SoulHud bağlar (tuşlar: Q, R).
--
-- Kuklanın üstünde de aynı sayılar yazar (DummyGui). Hasarı sunucu hesaplar; istemci sadece silah ve
-- seviye seçer (TrainingRequest), değerleri gösterir (TrainingStats).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local SoulHud = require(script.Parent.Parent.Util.SoulHud)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	TrainingFrame = "GuiObject",
	["TrainingFrame/ToggleButton"] = "GuiButton",
	["TrainingFrame/BodyFrame"] = "GuiObject",
	["TrainingFrame/WeaponLabel"] = "TextLabel",
	["TrainingFrame/DpsLabel"] = "TextLabel",
	["TrainingFrame/TotalLabel"] = "TextLabel",
	["TrainingFrame/BestLabel"] = "TextLabel",
	["TrainingFrame/WeaponsTabButton"] = "GuiButton",
	["TrainingFrame/SoulsTabButton"] = "GuiButton",
	["TrainingFrame/HitButton"] = "GuiButton",
	["TrainingFrame/HealthLabel"] = "TextLabel",
	["TrainingFrame/HealthBarFrame/HealthFillFrame"] = "GuiObject",
	["TrainingFrame/HealthBarFrame/ShieldFillFrame"] = "GuiObject",
	["TrainingFrame/SkillButton"] = "GuiObject",
	["TrainingFrame/UltimateButton"] = "GuiObject",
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
local HEALTH_COLOR = Color3.fromRGB(212, 20, 60) -- run HUD'ındaki can barıyla aynı
local SHIELD_COLOR = Color3.fromRGB(190, 130, 20) -- koyu altın: üstündeki beyaz yazı okunsun
local PANEL_WIDTH = 640
local HIT_COLOR = Color3.fromRGB(190, 60, 60) -- "kukla vuruyor" açıkken
local PHONE_SIDE = 150 -- telefonda solda joystick, sağda zıplama tuşu: panel bu kadar içeride kalır (piksel)
-- Alana gelince kamera kuklaya bakar; biraz yandan, karakter kuklayı kapatmasın.
local CAMERA_YAW = math.rad(15)
local CAMERA_PITCH = math.rad(-15)
local DUMMY_GUI_HEIGHT = 10 -- kukla göstergesinin zeminden yüksekliği (stud)

type State = {
	Weapon: string,
	Level: number,
	Soul: string?,
	SoulTier: number,
	DummyHits: boolean,
	Dummy: Vector3,
}
type Tab = "Weapons" | "Souls"

local TrainingController = {}

local gui: ScreenGui
local frame: GuiObject
local weaponLabel: TextLabel
local dpsLabel: TextLabel
local totalLabel: TextLabel
local bestLabel: TextLabel
local listFrame: GuiObject
local levelsFrame: GuiObject
local weaponsTab: GuiButton
local soulsTab: GuiButton
local hitButton: GuiButton
local healthLabel: TextLabel
local healthFill: GuiObject
local shieldFill: GuiObject
local weaponButtons: { [string]: GuiButton } = {}
local soulButtons: { [string]: GuiButton } = {}
local toggleButton: GuiButton
local bodyFrame: GuiObject
local tab: Tab = "Weapons"
local open = false
local levelButtons: { GuiButton } = {}
local dummyPart: Part
local dummyDps: TextLabel
local dummyTotal: TextLabel
local state: State? = nil
local dps, total, best = 0, 0, 0

-- Yer tutucu yetenek düğmesi: SoulHud'ın yazdığı bekleme yazısı ve perdesiyle.
local function abilityPlaceholder(name: string, parent: Instance, order: number)
	local holder = make("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = UiBuild.ACCENT,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
	}, parent) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, holder)
	make("ImageLabel", {
		Name = "IconImage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, holder)
	make("Frame", {
		Name = "CooldownOverlay",
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, holder)
	label("CooldownLabel", holder, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.65),
		TextStrokeTransparency = 0.4,
		ZIndex = 5,
	})
end

local function placeholder(screen: ScreenGui)
	-- BodyFrame gizlenince pencere kendiliğinden alttaki şeride küçülür.
	local panel = make("Frame", {
		Name = "TrainingFrame",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	make("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, panel)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, panel)
	local scale = make("UIScale", {}, panel) :: UIScale
	UiBuild.onViewport(function(isPhone, viewport)
		local width = if isPhone then viewport.X - PHONE_SIDE * 2 else viewport.X - 24
		scale.Scale = math.clamp(width / PANEL_WIDTH, 0.5, 1)
	end)
	local body = make("Frame", {
		Name = "BodyFrame",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(PANEL_WIDTH - 24, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
	}, panel) :: Frame
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
	local function row(name: string, order: number): Frame
		return make("Frame", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundTransparency = 1,
		}, body) :: Frame
	end

	local tabs = row("TabsRow", 1)
	button("WeaponsTabButton", tabs, "", { Size = UDim2.fromOffset(96, 34) })
	button("SoulsTabButton", tabs, "", { Position = UDim2.fromOffset(102, 0), Size = UDim2.fromOffset(96, 34) })
	label("WeaponLabel", tabs, { Position = UDim2.fromOffset(206, 5), Size = UDim2.fromOffset(180, 24) })
	label("TotalLabel", tabs, {
		Position = UDim2.fromOffset(392, 7),
		Size = UDim2.fromOffset(100, 20),
		Font = Enum.Font.Gotham,
	})
	label("BestLabel", tabs, {
		Position = UDim2.fromOffset(496, 7),
		Size = UDim2.fromOffset(120, 20),
		Font = Enum.Font.Gotham,
	})

	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 134),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
	}, body) :: ScrollingFrame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	-- Seçili silahın kalın çerçevesi kenarda kesilmesin.
	make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3) }, list)

	local bottom = row("BottomRow", 3)
	local levels = make("Frame", {
		Name = "LevelsFrame",
		Size = UDim2.fromOffset(230, 34),
		BackgroundTransparency = 1,
	}, bottom) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, levels)
	button("HitButton", bottom, "", { Position = UDim2.fromOffset(236, 0), Size = UDim2.fromOffset(136, 34) })
	button("ResetButton", bottom, "", { Position = UDim2.fromOffset(378, 0), Size = UDim2.fromOffset(92, 34) })
	button("ExitButton", bottom, "", {
		Position = UDim2.fromOffset(476, 0),
		Size = UDim2.fromOffset(140, 34),
		BackgroundColor3 = UiBuild.ACCENT,
	})

	-- Şerit pencerenin altında: panel açılıp kapanınca düğmeler yerinden oynamaz.
	local bar = make("Frame", {
		Name = "BarRow",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, panel) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)
	button("ToggleButton", bar, "", { LayoutOrder = 1, Size = UDim2.fromOffset(150, 38) })
	label("DpsLabel", bar, { LayoutOrder = 2, Size = UDim2.fromOffset(96, 26), TextColor3 = GOLD })
	local healthBar = make("Frame", {
		Name = "HealthBarFrame",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(180, 28),
		BackgroundColor3 = Color3.fromRGB(30, 30, 34),
		BorderSizePixel = 0,
	}, bar) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, healthBar)
	for name, color in { HealthFillFrame = HEALTH_COLOR, ShieldFillFrame = SHIELD_COLOR } do
		local fill = make("Frame", {
			Name = name,
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
		}, healthBar) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)
	end
	label("HealthLabel", healthBar, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 0, 20),
		TextStrokeTransparency = 0,
		ZIndex = 2,
	})
	abilityPlaceholder("SkillButton", bar, 4)
	abilityPlaceholder("UltimateButton", bar, 5)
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

local function sortedSouls(): { string }
	local ids = {}
	for id in Config.Souls do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string)
		local ra, rb = RARITY_ORDER[Config.Souls[a].Rarity] or 0, RARITY_ORDER[Config.Souls[b].Rarity] or 0
		return if ra ~= rb then ra < rb else a < b
	end)
	return ids
end

local function weaponPlaceholder(rarity: string): TextButton
	local entry = button("WeaponTemplate", listFrame, "", { Size = UDim2.fromOffset(96, 120) })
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
	label("RarityLabel", entry, {
		Position = UDim2.fromOffset(3, 62),
		Size = UDim2.new(1, -6, 0, 14),
	})
	local nameLabel = label("NameLabel", entry, {
		Position = UDim2.new(0, 3, 1, -42),
		Size = UDim2.new(1, -6, 0, 38),
		TextWrapped = true,
	})
	-- Uzun adlar (üç kelime) yazı küçülerek sığar.
	make("UITextSizeConstraint", { MaxTextSize = 16 }, nameLabel)
	return entry
end

local function request(weaponId: string, level: number)
	Remotes.TrainingRequest:FireServer("Weapon", weaponId, level)
end

local function requestSoul(soulId: string?, tier: number)
	Remotes.TrainingRequest:FireServer("Soul", soulId, tier)
end

local function buildEntry(id: string, order: number, rarity: string, nameKey: string, icon: string): GuiButton
	local template = listFrame:FindFirstChild("WeaponTemplate")
	local entry: GuiButton
	if template and template:IsA("GuiButton") then
		template.Visible = false
		entry = template:Clone()
		entry.Parent = listFrame
	else
		entry = weaponPlaceholder(rarity)
	end
	entry.Name = id
	entry.LayoutOrder = order
	UiBuild.setIcon(entry, icon)
	local nameLabel = entry:FindFirstChild("NameLabel", true)
	if nameLabel then
		UiBuild.setText(nameLabel, nameKey)
	end
	local rarityLabel = entry:FindFirstChild("RarityLabel", true)
	if rarityLabel and rarityLabel:IsA("TextLabel") then
		rarityLabel.TextColor3 = RARITY_COLORS[rarity] or RARITY_COLORS.Common
		UiBuild.setText(rarityLabel, `Rarity.{rarity}`)
	end
	return entry
end

-- Silah ve Soul düğmeleri bir kez kurulur (Init); sonra sadece görünürlük ve seçim vurgusu değişir.
local function buildList()
	for index, id in sortedWeapons() do
		local weapon = Config.Weapons[id]
		local icon = CardImages.WeaponIcons[id] or weapon.IconAssetId
		local entry = buildEntry(id, index, weapon.Rarity, weapon.DisplayNameKey, icon)
		entry.Activated:Connect(function()
			-- Seviye korunur (evrimler tek seviyelidir).
			local level = if state then state.Level else 1
			request(id, math.min(level, weapon.MaxLevel))
		end)
		weaponButtons[id] = entry
	end
	for index, id in sortedSouls() do
		local soul = Config.Souls[id]
		local entry = buildEntry(id, index, soul.Rarity, soul.DisplayNameKey, soul.IconAssetId)
		entry.Activated:Connect(function()
			if state and state.Soul == id then
				requestSoul(nil, 1) -- seçili Soul'a yeniden basınca Soul'suz denenir
			else
				requestSoul(id, 1)
			end
		end)
		SoulInfo.BindRow(entry, function()
			return id
		end, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -3, 0, 3),
			Size = UDim2.fromOffset(36, 36),
		})
		soulButtons[id] = entry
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
	for _, soul in Config.Souls do
		count = math.max(count, #soul.Tiers)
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
			if state == nil then
				return
			elseif tab == "Weapons" then
				request(state.Weapon, level)
			elseif state.Soul then
				requestSoul(state.Soul, level)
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

-- Can ve kalkan: sadece gösterim, değer sunucuda. Can ya da kalkan değişince çalışır.
local function renderHealth()
	local player = Players.LocalPlayer
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if state == nil or humanoid == nil then
		return
	end
	local shield = tonumber(player:GetAttribute("SoulShield")) or 0
	healthLabel.Text = Text.Format("UI.Training.Health", math.ceil(humanoid.Health), math.ceil(humanoid.MaxHealth))
		.. (if shield > 0 then ` (+{math.ceil(shield)})` else "")
	-- Kalkan canın sağına eklenir; ikisi birlikte en yüksek canı geçerse bar ikisine göre ölçeklenir.
	local whole = math.max(humanoid.MaxHealth, humanoid.Health + shield, 1)
	local healthRatio = math.max(humanoid.Health, 0) / whole
	healthFill.Size = UDim2.new(healthRatio, 0, healthFill.Size.Y.Scale, healthFill.Size.Y.Offset)
	shieldFill.Size = UDim2.new(shield / whole, 0, shieldFill.Size.Y.Scale, shieldFill.Size.Y.Offset)
	shieldFill.Position = UDim2.new(healthRatio, 0, shieldFill.Position.Y.Scale, shieldFill.Position.Y.Offset)
end

local function watchHealth(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.HealthChanged:Connect(renderHealth)
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(renderHealth)
		renderHealth()
	end
end

local function highlight(entry: GuiButton, selected: boolean)
	entry.BackgroundColor3 = if selected then UiBuild.ACCENT else UiBuild.BUTTON
	local stroke = entry:FindFirstChild("RarityStroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Thickness = if selected then 3 else 1
	end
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
	local soul = current.Soul and Config.Souls[current.Soul]
	local maxLevel, level, levelKey = weapon.MaxLevel, current.Level, "UI.Training.Level"
	if tab == "Souls" then
		maxLevel, level, levelKey = if soul then #soul.Tiers else 1, current.SoulTier, "UI.Training.Tier"
		weaponLabel.Text = if soul
			then Text.Format("UI.Training.SoulTitle", Text.Get(soul.DisplayNameKey), current.SoulTier)
			else Text.Get("UI.Training.NoSoul")
	else
		local name = Text.Get(weapon.DisplayNameKey)
		weaponLabel.Text = if weapon.IsEvolution
			then Text.Format("UI.Training.TitleEvolution", name)
			else Text.Format("UI.Training.Title", name, current.Level)
	end
	bodyFrame.Visible = open
	toggleButton.BackgroundColor3 = if open then UiBuild.BUTTON else UiBuild.ACCENT
	if toggleButton:IsA("TextButton") then
		toggleButton.Text = Text.Get(if open then "UI.Training.Close" else "UI.Training.Open")
	end
	weaponsTab.BackgroundColor3 = if tab == "Weapons" then UiBuild.ACCENT else UiBuild.BUTTON
	soulsTab.BackgroundColor3 = if tab == "Souls" then UiBuild.ACCENT else UiBuild.BUTTON
	hitButton.BackgroundColor3 = if current.DummyHits then HIT_COLOR else UiBuild.BUTTON
	if hitButton:IsA("TextButton") then
		hitButton.Text = Text.Get(if current.DummyHits then "UI.Training.HitsOn" else "UI.Training.HitsOff")
	end
	for id, entry in weaponButtons do
		entry.Visible = tab == "Weapons"
		highlight(entry, id == current.Weapon)
	end
	for id, entry in soulButtons do
		entry.Visible = tab == "Souls"
		highlight(entry, id == current.Soul)
	end
	for index, entry in levelButtons do
		entry.Visible = index <= maxLevel and maxLevel > 1
		entry.BackgroundColor3 = if index == level then UiBuild.ACCENT else UiBuild.BUTTON
		if entry:IsA("TextButton") then
			entry.Text = Text.Format(levelKey, index)
		end
	end
	renderHealth()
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

-- Kamera script'i bakış yönünü kameranın kendisinden okur; yön bir kez yazılır, sonrası oyuncunundur.
-- Telefondaki takip kamerası yönü eski konumuna göre hesaplayıp geri alır; bu yüzden yön birkaç kare
-- Scriptable iken yazılır, sonra kamera script'ine geri verilir.
local CAMERA_HOLD_FRAMES = 2
local function faceDummy()
	local camera = workspace.CurrentCamera
	local offset = Config.Training.DummyOffset - Config.Training.SpawnOffset
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if camera == nil or flat.Magnitude < 1e-3 or camera.CameraType ~= Enum.CameraType.Custom then
		return -- kamerayı başka bir ekran (sinematik) kullanıyor
	end
	local focus = camera.Focus.Position
	local distance = (camera.CFrame.Position - focus).Magnitude
	local rotation = CFrame.lookAlong(Vector3.zero, flat)
		* CFrame.Angles(0, CAMERA_YAW, 0)
		* CFrame.Angles(CAMERA_PITCH, 0, 0)
	local target = CFrame.new(focus) * rotation * CFrame.new(0, 0, distance)
	camera.CameraType = Enum.CameraType.Scriptable
	for _ = 1, CAMERA_HOLD_FRAMES do
		camera.CFrame = target
		RunService.RenderStepped:Wait()
	end
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
	end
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
	toggleButton = UiBuild.get(gui, "TrainingFrame/ToggleButton")
	bodyFrame = UiBuild.get(gui, "TrainingFrame/BodyFrame")
	weaponsTab = UiBuild.get(gui, "TrainingFrame/WeaponsTabButton")
	soulsTab = UiBuild.get(gui, "TrainingFrame/SoulsTabButton")
	hitButton = UiBuild.get(gui, "TrainingFrame/HitButton")
	healthLabel = UiBuild.get(gui, "TrainingFrame/HealthLabel")
	healthFill = UiBuild.get(gui, "TrainingFrame/HealthBarFrame/HealthFillFrame")
	shieldFill = UiBuild.get(gui, "TrainingFrame/HealthBarFrame/ShieldFillFrame")
	UiBuild.setTexts(gui, {
		["TrainingFrame/WeaponsTabButton"] = "UI.Training.WeaponsTab",
		["TrainingFrame/SoulsTabButton"] = "UI.Training.SoulsTab",
		["TrainingFrame/ResetButton"] = "UI.Training.Reset",
		["TrainingFrame/ExitButton"] = "UI.Training.Exit",
	})
	buildList()
	buildLevels()
	buildDummyGui()

	for name, tabButton in { Weapons = weaponsTab, Souls = soulsTab } :: { [Tab]: GuiButton } do
		tabButton.Activated:Connect(function()
			tab = name
			render()
		end)
	end
	toggleButton.Activated:Connect(function()
		open = not open
		render()
	end)
	hitButton.Activated:Connect(function()
		if state then
			Remotes.TrainingRequest:FireServer("DummyHits", not state.DummyHits)
		end
	end)
	local skillButton: GuiObject = UiBuild.get(gui, "TrainingFrame/SkillButton")
	SoulHud.BindButton(skillButton, "Skill", skillButton)
	SoulHud.BindButton(UiBuild.get(gui, "TrainingFrame/UltimateButton"), "Ultimate", skillButton)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("SoulShield"):Connect(renderHealth)
	player.CharacterAdded:Connect(watchHealth)
	if player.Character then
		task.spawn(watchHealth, player.Character)
	end

	local resetButton: GuiButton = UiBuild.get(gui, "TrainingFrame/ResetButton")
	resetButton.Activated:Connect(function()
		Remotes.TrainingRequest:FireServer("Reset")
	end)
	local exitButton: GuiButton = UiBuild.get(gui, "TrainingFrame/ExitButton")
	exitButton.Activated:Connect(function()
		Remotes.TrainingRequest:FireServer("Exit")
	end)
	Remotes.TrainingState.OnClientEvent:Connect(function(received: State?)
		local arrived = state == nil and received ~= nil
		state = received
		dps, total, best = 0, 0, 0
		if arrived then
			tab, open = "Weapons", false
			task.spawn(faceDummy)
		end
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
	return {
		Visible = frame.Visible,
		Open = bodyFrame.Visible,
		Title = weaponLabel.Text,
		Tab = tab,
		Health = healthLabel.Text,
		Dps = dps,
		Total = total,
		Best = best,
	}
end

function TrainingController:Start() end

return TrainingController
