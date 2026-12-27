--!strict
-- Antrenman alanının ekranı (sunucu: TrainingService). Oyuncu alana ışınlanınca sunucu TrainingState
-- gönderir ve ekran açılır; nil gelince kapanır.
--
--   TrainingGui > TrainingFrame
--     her zaman görünen küçük şerit (BarFrame): ToggleButton (paneli açar / kapatır), DpsLabel, SkillButton,
--       UltimateButton, HealthBarFrame > HealthFillFrame (can), ShieldFillFrame (kalkan, canın sağında), HealthLabel
--     BodyFrame (sadece panel açıkken): WeaponsTabButton, SoulsTabButton, WeaponLabel, BigDpsLabel, TotalLabel,
--       BestLabel, ListFrame (silah ve Soul kartları), LevelsFrame, HitButton, ResetButton, ExitButton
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
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local HudView = require(script.Parent.Parent.Util.HudView)
local SoulHud = require(script.Parent.Parent.Util.SoulHud)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label = UiBuild.make, UiBuild.label
local kit = DesignKit.new(1.18)

local SPEC: UiBuild.Spec = {
	TrainingFrame = "GuiObject",
	["TrainingFrame/ToggleButton"] = "GuiButton",
	["TrainingFrame/BodyFrame"] = "GuiObject",
	["TrainingFrame/WeaponLabel"] = "TextLabel",
	["TrainingFrame/DpsLabel"] = "TextLabel",
	["TrainingFrame/TotalLabel"] = "TextLabel",
	["TrainingFrame/BestLabel"] = "TextLabel",
	["TrainingFrame/BigDpsLabel"] = "TextLabel",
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

local RARITY_ORDER: { [string]: number } = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }
local GOLD = DesignKit.YELLOW
-- Görsel sabitler (tasarım pikseli).
local LIST_WIDTH, ENTRY, ENTRY_GAP = 806, 94, 7
local LEVEL_W, LEVEL_STEP = 104, 112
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
local hitButton: TextButton
local healthLabel: TextLabel
local healthFill: GuiObject
local shieldFill: GuiObject
local weaponButtons: { [string]: GuiButton } = {}
local soulButtons: { [string]: GuiButton } = {}
local toggleButton: TextButton
local bodyFrame: GuiObject
local tab: Tab = "Weapons"
local open = false
local bigDpsLabel: TextLabel
local levelButtons: { TextButton } = {}
local dummyPart: Part
local dummyDps: TextLabel
local dummyTotal: TextLabel
local state: State? = nil
local dps, total, best = 0, 0, 0

local function setColor(button: Instance, color: string)
	DesignKit.setGloss(button :: GuiObject, color)
end

local function build(screen: ScreenGui)
	local text, at, plain = kit.text, DesignKit.at, DesignKit.frame
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local root = make("Frame", {
		Name = "TrainingFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, screen) :: Frame

	-- Açılan panel.
	local bodyGroup = kit.group(root, "BodyGroup", "Center", 1180, 340, at(370, 628, 1), at(165, 184, 0.435))
	local body = kit.slate(bodyGroup, "BodyFrame", 0, 0, 1180, 340, 30)
	body.BackgroundTransparency = 0.18
	body.Active = true
	for index, name in { "WeaponsTabButton", "SoulsTabButton" } do
		kit.gloss(body, name, "Grey", 28 + (index - 1) * 202, 22, 190, 56, 22)
	end
	text(body, "WeaponLabel", 636, 51, 27, { Width = 390, Color = GOLD })
	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(22, 86),
		Size = UDim2.fromOffset(LIST_WIDTH + 12, 114),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = GOLD,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
	}, body) :: ScrollingFrame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, ENTRY_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	-- Seçili kartın beyaz çerçevesi kenarda kesilmesin.
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 6),
	}, list)
	plain(body, "LevelsFrame", 28, 204, LIST_WIDTH, 48)
	kit.gloss(body, "HitButton", "Blue", 28, 264, 310, 56, 20)
	kit.gloss(body, "ResetButton", "Grey", 350, 264, 190, 56, 21)
	kit.gloss(body, "ExitButton", "Red", 552, 264, 270, 56, 21)
	local stats = kit.slate(body, "StatsFrame", 850, 26, 302, 290, 22)
	stats.BackgroundTransparency = 0.45
	text(stats, "DpsTitleLabel", 151, 36, 24, { Color = DesignKit.LILAC }).Text = "DPS"
	text(stats, "BigDpsLabel", 151, 100, 62, { Width = 274, Color = GOLD })
	text(stats, "TotalLabel", 151, 186, 21, { Width = 274 })
	text(stats, "BestLabel", 151, 236, 21, { Width = 274 })

	-- Şerit panelin altında: panel açılıp kapanınca düğmeler yerinden oynamaz.
	local barGroup = kit.group(root, "BarGroup", "Center", 820, 84, at(550, 982, 1), at(222, 340, 0.49))
	local bar = kit.slate(barGroup, "BarFrame", 0, 0, 820, 84, 26)
	bar.BackgroundTransparency = 0.18
	bar.Active = true
	kit.gloss(bar, "ToggleButton", "Purple", 12, 10, 220, 62, 22)
	text(bar, "DpsLabel", 318, 40, 25, { Width = 156, Color = GOLD })
	local health = kit.bar(bar, "HealthBarFrame", 404, 22, 230, 40, "Red", "HealthFillFrame")
	health.Label.Name = "HealthLabel"
	local shield = make("Frame", {
		Name = "ShieldFillFrame",
		BackgroundColor3 = Color3.fromRGB(190, 130, 20), -- koyu altın: üstündeki beyaz yazı okunsun
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
	}, health.Frame) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 13) }, shield)
	HudView.ability(kit, bar, "SkillButton", "Orange", 652, 8, 68, nil, "ui_run_skill")
	HudView.ability(kit, bar, "UltimateButton", "Red", 734, 8, 68, nil, "ui_run_ulti")
	kit.follow(screen)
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

local function request(weaponId: string, level: number)
	Remotes.TrainingRequest:FireServer("Weapon", weaponId, level)
end

local function requestSoul(soulId: string?, tier: number)
	Remotes.TrainingRequest:FireServer("Soul", soulId, tier)
end

local function buildEntry(id: string, order: number, rarity: string, icon: string): GuiButton
	local entry = make("TextButton", {
		Name = id,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.fromOffset(ENTRY, ENTRY),
		Text = "",
	}, listFrame) :: TextButton
	kit.tile(entry, "TileFrame", rarity, 0, 0, ENTRY, ENTRY, 18).Dots.Visible = false
	DesignKit.icon(entry, 9, 5, 76).ZIndex = 2
	UiBuild.setIcon(entry, icon)
	kit.select(entry, ENTRY, ENTRY)
	return entry
end

-- Silah ve Soul düğmeleri bir kez kurulur (Init); sonra sadece görünürlük ve seçim vurgusu değişir.
local function buildList()
	for index, id in sortedWeapons() do
		local weapon = Config.Weapons[id]
		local icon = CardImages.WeaponIcons[id] or weapon.IconAssetId
		local entry = buildEntry(id, index, weapon.Rarity, icon)
		if icon == "" or icon == "rbxassetid://0" then -- ikonu henüz gelmemiş silah adıyla görünür
			local nameLabel = kit.text(entry, "NameLabel", ENTRY / 2, ENTRY / 2, 15, { Width = ENTRY - 14, Lines = 3 })
			nameLabel.Text = Text.Get(weapon.DisplayNameKey)
		end
		entry.Activated:Connect(function()
			-- Seviye korunur (evrimler tek seviyelidir).
			local level = if state then state.Level else 1
			request(id, math.min(level, weapon.MaxLevel))
		end)
		weaponButtons[id] = entry
	end
	for index, id in sortedSouls() do
		local soul = Config.Souls[id]
		local entry = buildEntry(id, index, soul.Rarity, soul.IconAssetId)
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
	local count = 1
	for _, weapon in Config.Weapons do
		count = math.max(count, weapon.MaxLevel)
	end
	for _, soul in Config.Souls do
		count = math.max(count, #soul.Tiers)
	end
	local step = math.min(LEVEL_STEP, LIST_WIDTH / count)
	local width = LEVEL_W * step / LEVEL_STEP
	for level = 1, count do
		local entry = kit.gloss(levelsFrame, `Level_{level}`, "Purple", (level - 1) * step, 0, width, 48, 19)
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
	bigDpsLabel.Text = DesignKit.number(dps)
	dpsLabel.Text = Text.Format("UI.Training.Dps", DesignKit.number(dps))
	totalLabel.Text = Text.Format("UI.Training.Total", DesignKit.number(total))
	bestLabel.Text = Text.Format("UI.Training.Best", DesignKit.number(best))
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
	local frameObject = entry:FindFirstChild("SelectFrame")
	if frameObject and frameObject:IsA("Frame") then
		frameObject.Visible = selected
	end
end

local function setTab(button: GuiButton, on: boolean)
	setColor(button, if on then "Blue" else "Grey")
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
	setColor(toggleButton, if open then "Grey" else "Purple")
	toggleButton.Text = Text.Get(if open then "UI.Training.Close" else "UI.Training.Open")
	setTab(weaponsTab, tab == "Weapons")
	setTab(soulsTab, tab == "Souls")
	setColor(hitButton, if current.DummyHits then "Red" else "Blue")
	hitButton.Text = Text.Get(if current.DummyHits then "UI.Training.HitsOn" else "UI.Training.HitsOff")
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
		setColor(entry, if index == level then "Gold" else "Purple")
		entry.Text = Text.Format(levelKey, index)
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
	gui = UiBuild.screen("TrainingGui", SPEC, build)
	frame = UiBuild.get(gui, "TrainingFrame")
	weaponLabel = UiBuild.get(gui, "TrainingFrame/WeaponLabel")
	dpsLabel = UiBuild.get(gui, "TrainingFrame/DpsLabel")
	totalLabel = UiBuild.get(gui, "TrainingFrame/TotalLabel")
	bestLabel = UiBuild.get(gui, "TrainingFrame/BestLabel")
	bigDpsLabel = UiBuild.get(gui, "TrainingFrame/BigDpsLabel")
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
	SoulHud.BindButton(UiBuild.get(gui, "TrainingFrame/SkillButton"), "Skill")
	SoulHud.BindButton(UiBuild.get(gui, "TrainingFrame/UltimateButton"), "Ultimate")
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
