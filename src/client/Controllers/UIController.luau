--!strict
-- HUD (takım XP barı), kart seçim ekranı ve kısa bildirimler. Kişi 3'ün tasarımı
-- assets/UI/<ScreenGui adı> altındaysa o kullanılır, yoksa yer tutucu (Util/UiBuild). Sözleşme:
--   HudGui > XpBarFrame > XpFillFrame, LevelLabel, WaitingLabel, TeamWaitLabel, TimerLabel (run süresi)
--     isteğe bağlı: HealthBarFrame/HealthFillFrame + HealthLabel, WeaponSlotsFrame > WeaponSlot_1..
--     (WeaponIcon, SlotLevelLabel), SoulAbilitiesFrame > SkillButton, UltiButton (Util/SoulHud),
--     RoundLabel ("Raund 3", süre yazısının altında), RoundBannerLabel (yeni raundda ortada kısa yazı)
--   HudGui sadece run sunucusunda görünür (ReplicatedStorage "ServerRole" niteliği).
--   CardPickGui > CardPickFrame, TitleLabel, TimerLabel, Card1Button.. (NameLabel, KindLabel, DescLabel)
--     isteğe bağlı: RerollButton, SkipButton, BanishButton (pasif ağaçtan gelen run başına haklar; şablonda
--     yoksa CardPickFrame'in altına yer tutucu düğme konur, hakkı olmayana gizli)
--   NoticeGui > NoticeLabel (Remotes.Notice ile gelen "UI.Notice.*" metni birkaç saniye görünür)
--   GoldGui > GoldLabel (lobide profildeki altın, run'da bu run'da toplanan altın; sağ üst)
-- Sunucuya sadece istek gider: "kaçıncı kartı seçtim". Değer göndermez.
-- UI bir kez kurulur; sadece değer değişince güncellenir (her kare yeniden oluşturma yok).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulHud = require(script.Parent.Parent.Util.SoulHud)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

-- Görsel sabitler (Kişi 3 değiştirecek).
local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(90, 200, 90),
	Rare = Color3.fromRGB(80, 160, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 70, 90),
}
local PANEL = Color3.fromRGB(25, 25, 35)
local CARD = Color3.fromRGB(45, 45, 60)

local UIController = {
	Name = "UIController",
}

local runState: Instance
local xpFill: GuiObject
local levelLabel: TextLabel
local waitingLabel: TextLabel
local teamWaitLabel: TextLabel
local hudGui: ScreenGui
local pickGui: ScreenGui
local timerLabel: TextLabel
local pickWaitingLabel: TextLabel? = nil
local cardButtons: { GuiButton } = {}
local noticeGui: ScreenGui
local noticeLabel: TextLabel
local goldLabel: TextLabel
local noticeToken = 0
local offerOpen = false
local picked = false
local actionButtons: { [string]: GuiButton } = {}
local cardCharges: Types.CardCharges = { Rerolls = 0, Skips = 0, Banishes = 0 }
local currentOffer: { Types.CardOption }? = nil
local banishMode = false -- Sürgün'e basıldı: sıradaki kart tıklaması sürgün eder
local timerToken = 0
local ACTIONS = { "Reroll", "Skip", "Banish" }
local ACTION_CHARGE: { [string]: string } = { Reroll = "Rerolls", Skip = "Skips", Banish = "Banishes" }

local make, label = UiBuild.make, UiBuild.label

-- Sözleşmeler (docs/UI-sozlesmesi.md). Kişi 3'ün şablonu bunlara uymalı.
local HUD_SPEC: UiBuild.Spec = {
	XpBarFrame = "GuiObject",
	["XpBarFrame/XpFillFrame"] = "GuiObject", -- genişliği (Size.X.Scale) 0..1 XP oranı
	LevelLabel = "TextLabel",
	WaitingLabel = "TextLabel",
	TeamWaitLabel = "TextLabel",
	TimerLabel = "TextLabel", -- run süresi "MM:SS" (ReplicatedStorage "RunTime")
}
local CARD_SPEC: UiBuild.Spec = {
	CardPickFrame = "GuiObject",
	TitleLabel = "TextLabel",
	TimerLabel = "TextLabel",
}
for i = 1, Config.Progression.CardOptions do
	CARD_SPEC[`Card{i}Button`] = "GuiButton"
	CARD_SPEC[`Card{i}Button/NameLabel`] = "TextLabel"
	CARD_SPEC[`Card{i}Button/KindLabel`] = "TextLabel"
	CARD_SPEC[`Card{i}Button/DescLabel`] = "TextLabel"
end
local NOTICE_SPEC: UiBuild.Spec = { NoticeLabel = "TextLabel" }
local GOLD_SPEC: UiBuild.Spec = { GoldLabel = "TextLabel" }
-- Sesi "bildirim" yerine "hata" olan bildirimler (istek kabul edilmedi).
local ERROR_NOTICES: { [string]: boolean } = {
	["UI.Notice.DifficultyLocked"] = true,
	["UI.Notice.PartyDifficultyLocked"] = true,
	["UI.Notice.NotEnoughTickets"] = true,
	["UI.Notice.NotEnoughGold"] = true,
	["UI.Notice.NotEnoughShards"] = true,
	["UI.Notice.SoulSlotsFull"] = true,
	["UI.Notice.InventoryFull"] = true,
	["UI.Notice.ShopUnavailable"] = true,
	["UI.Notice.ShopOwned"] = true,
	["UI.Notice.ShopRequires"] = true,
}
local NOTICE_TIME = 3 -- sn; bildirim yazısının ekranda kalma süresi (görsel)
local ROUND_BANNER_TIME = 2 -- sn; yeni raund yazısının ortada kalma süresi (görsel)

-- Yer tutucular --------------------------------------------------------------------------
local function placeholderHud(hud: ScreenGui)
	local bar = make("Frame", {
		Name = "XpBarFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(0.6, 0, 0, 22),
		BackgroundColor3 = PANEL,
		BorderSizePixel = 0,
	}, hud) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, bar)
	local fill = make("Frame", {
		Name = "XpFillFrame",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(80, 180, 255),
		BorderSizePixel = 0,
	}, bar)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)
	label("LevelLabel", bar, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	label("TimerLabel", hud, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 32),
		Size = UDim2.fromOffset(110, 28),
		Text = "00:00",
	})
	label("WaitingLabel", hud, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.new(0.5, 0, 0, 36),
		Visible = false,
	})
	label("TeamWaitLabel", hud, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.new(0.5, 0, 0, 36),
		Visible = false,
	})
end

local function placeholderCardPick(gui: ScreenGui)
	local frame = make("Frame", {
		Name = "CardPickFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.7),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, gui) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	make("UISizeConstraint", { MaxSize = Vector2.new(760, 380) }, frame)
	label("TitleLabel", frame, {
		Position = UDim2.fromScale(0.05, 0.03),
		Size = UDim2.fromScale(0.7, 0.12),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("TimerLabel", frame, {
		Position = UDim2.fromScale(0.75, 0.03),
		Size = UDim2.fromScale(0.2, 0.12),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local cards = make("Frame", {
		Name = "CardsFrame",
		Position = UDim2.fromScale(0.03, 0.18),
		Size = UDim2.fromScale(0.94, 0.68),
		BackgroundTransparency = 1,
	}, frame)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.02, 0),
	}, cards)

	local width = 1 / Config.Progression.CardOptions - 0.02
	for i = 1, Config.Progression.CardOptions do
		local button = make("TextButton", {
			Name = `Card{i}Button`,
			Size = UDim2.fromScale(width, 1),
			BackgroundColor3 = CARD,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = true,
			LayoutOrder = i,
		}, cards) :: TextButton
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, button)
		make("UIStroke", { Name = "RarityStroke", Thickness = 3, Color = RARITY_COLORS.Common }, button)
		label("NameLabel", button, { Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.9, 0.2) })
		label("KindLabel", button, {
			Position = UDim2.fromScale(0.05, 0.3),
			Size = UDim2.fromScale(0.9, 0.13),
			Font = Enum.Font.Gotham,
		})
		-- Telefonda taşmasın: kutuya sığacak kadar küçülür, PC'de en fazla 16.
		local desc = label("DescLabel", button, {
			Position = UDim2.fromScale(0.05, 0.5),
			Size = UDim2.fromScale(0.9, 0.46),
			Font = Enum.Font.Gotham,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		make("UITextSizeConstraint", { MaxTextSize = 16 }, desc)
	end
end

local function placeholderNotice(gui: ScreenGui)
	label("NoticeLabel", gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.new(0.7, 0, 0, 30),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.25,
		Visible = false,
	})
end

-- Altın çubuğu (Figma "Lobi v7"): lobide sol altta, telefonda üstte; run'da sağda (sol alt HUD'un).
local goldLayout: (() -> ())? = nil

local function placeholderGold(gui: ScreenGui)
	local kit = DesignKit.new()
	local at = DesignKit.at
	local lobbyFrame = kit.group(gui, "LobbyGoldFrame", "Left", 304, 56, at(34, 992, 1), nil)
	local phoneFrame = kit.group(gui, "PhoneGoldFrame", "Right", 304, 56, nil, at(543, 12, 0.518))
	local runFrame = kit.group(gui, "RunGoldFrame", "Right", 304, 56, at(1590, 324, 1), at(680, 6, 0.518))
	local bar = make("Frame", { Name = "GoldBar", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	DesignKit.image(bar, "ui_lobby_goldbar", 14, 0, 290, 56)
	DesignKit.image(bar, "ui_i_gold", 0, 0, 56)
	kit.text(bar, "GoldLabel", 280, 27, 26, {
		Align = "Right",
		Width = 210,
		Color = DesignKit.YELLOW,
		Ink = Color3.fromRGB(63, 31, 2),
		Phone = 30,
	})
	bar.Parent = lobbyFrame
	local function place(layout: DesignKit.Layout)
		local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
		bar.Parent = if run then runFrame elseif layout.IsPhone then phoneFrame else lobbyFrame
		local stroke = bar:FindFirstChildWhichIsA("UIStroke", true) :: UIStroke
		stroke.Thickness = math.max(26 * 0.13 * layout.Fit * (if layout.IsPhone then 0.518 else 1), 1)
	end
	kit.follow(gui, place)
	goldLayout = function()
		local layout = kit.layout(gui)
		if layout then
			place(layout)
		end
	end
end

-- Bağlama --------------------------------------------------------------------------------
-- İsteğe bağlı can çubuğu (Kişi 3 şablonu): "HealthBarFrame/HealthFillFrame" genişliği ve
-- "HealthLabel" metni yerel karakterin Humanoid canından. Sadece gösterim; can sunucuda.
local function bindHealth(hud: ScreenGui)
	local fill = UiBuild.find(hud, "HealthBarFrame/HealthFillFrame")
	local text = UiBuild.find(hud, "HealthLabel")
	if not (fill and fill:IsA("GuiObject")) then
		return
	end
	local function track(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		local function update()
			local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			fill.Size = UDim2.new(ratio, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
			if text and text:IsA("TextLabel") then
				local shield = tonumber(Players.LocalPlayer:GetAttribute("SoulShield")) or 0
				text.Text = `{math.ceil(humanoid.Health)} / {math.ceil(humanoid.MaxHealth)}`
					.. (if shield > 0 then ` (+{math.ceil(shield)})` else "")
			end
		end
		humanoid.HealthChanged:Connect(update)
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
		local shieldChanged = Players.LocalPlayer:GetAttributeChangedSignal("SoulShield"):Connect(update)
		humanoid.Destroying:Once(function()
			shieldChanged:Disconnect()
		end)
		update()
	end
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(track)
	if player.Character then
		task.spawn(track, player.Character)
	end
end

-- İsteğe bağlı: seçimden sonra seçilmeyen kartların görselleri soluklaşır (FrameImage, IconImage).
local function fadeCards(chosen: number?)
	for i, button in cardButtons do
		local transparency = if chosen and i ~= chosen then 0.6 else 0
		for _, name in { "FrameImage", "IconImage" } do
			local image = button:FindFirstChild(name, true)
			if image and image:IsA("ImageLabel") then
				image.ImageTransparency = transparency
			end
		end
	end
end

-- Evrim silahının seviyesi aslının devamı olarak yazılır: evrimin 1. seviyesi evrim adımıdır, yani yuvada
-- aslının son seviyesi görünür (kunai 5 + 1 - 1 = 5).
local function shownLevel(weaponId: string, level: number): number
	if Config.Weapons[weaponId].IsEvolution then
		for _, base in Config.Weapons do
			if base.EvolvesInto == weaponId then
				return base.MaxLevel + level - 1
			end
		end
	end
	return level
end

-- Run süresi, silah yuvaları ve Soul yeteneği (sunucunun yazdığı nitelikler; sadece değişince).
local function weaponIcon(weaponId: string): string
	local icon = CardImages.WeaponIcons[weaponId]
	if icon and icon ~= "" then
		return icon
	end
	local config = Config.Weapons[weaponId]
	if config and config.IconAssetId ~= "rbxassetid://0" then
		return config.IconAssetId
	end
	return ""
end

-- Pasifin göstergesi henüz kullanılmıyor (kendiliğinden çalışır), gizlenir.
local function hideUnused(hud: ScreenGui)
	local abilities = UiBuild.find(hud, "SoulAbilitiesFrame")
	if abilities == nil then
		return
	end
	for _, object in abilities:GetDescendants() do
		local name = object.Name
		if object:IsA("GuiObject") and (name == "PassiveFrame") then
			object.Visible = false
		end
	end
end

local function bindRunHud(hud: ScreenGui)
	local player = Players.LocalPlayer
	local timer = UiBuild.get(hud, "TimerLabel") :: TextLabel
	local function updateTimer()
		local seconds = ReplicatedStorage:GetAttribute("RunTime") or 0
		timer.Text = string.format("%02d:%02d", seconds // 60, seconds % 60)
	end
	ReplicatedStorage:GetAttributeChangedSignal("RunTime"):Connect(updateTimer)
	updateTimer()

	-- Endless Night: dalga, ödül çarpanı, checkpoint'e kalan dalga. Şablonda EndlessLabel yoksa
	-- süre yazısının altına bir tane eklenir.
	local endlessPart = UiBuild.find(hud, "EndlessLabel")
	local endlessLabel: TextLabel
	if endlessPart and endlessPart:IsA("TextLabel") then
		endlessLabel = endlessPart
	else
		local anchor = timer.Parent :: GuiObject
		local holder = if anchor:IsA("GuiObject") and anchor.Name ~= hud.Name then anchor else timer
		endlessLabel = label("EndlessLabel", holder, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 4),
			Size = UDim2.fromScale(4, 0.6),
			TextColor3 = Color3.fromRGB(190, 150, 255),
			TextStrokeTransparency = 0.4,
		})
	end
	local function updateEndless()
		local wave = ReplicatedStorage:GetAttribute("EndlessWave")
		endlessLabel.Visible = typeof(wave) == "number"
		if typeof(wave) == "number" then
			endlessLabel.Text = Text.Format(
				"UI.Hud.Endless",
				wave,
				ReplicatedStorage:GetAttribute("EndlessMultiplier") or 1,
				ReplicatedStorage:GetAttribute("EndlessCheckpointIn") or 0
			)
		end
	end
	for _, attribute in { "EndlessWave", "EndlessMultiplier", "EndlessCheckpointIn" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateEndless)
	end
	Text.OnChanged(updateEndless)
	updateEndless()

	-- Raund: run süresi Config/Chests RoundLength'lik parçalardır (sandık puanı da raund başına).
	-- Süre yazısının altında "Raund 3" (Endless Night'ta yerine EndlessLabel); yeni raund başlayınca
	-- ekranın ortasında kısa bir an büyük yazı. Şablonda RoundLabel / RoundBannerLabel yoksa yer tutucu.
	local roundPart = UiBuild.find(hud, "RoundLabel")
	local roundLabel: TextLabel
	if roundPart and roundPart:IsA("TextLabel") then
		roundLabel = roundPart
	else
		roundLabel = label("RoundLabel", endlessLabel.Parent :: Instance, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = endlessLabel.Position,
			Size = endlessLabel.Size,
			TextColor3 = Color3.fromRGB(255, 228, 154),
			TextStrokeTransparency = 0.4,
		})
	end
	local bannerPart = UiBuild.find(hud, "RoundBannerLabel")
	local banner: TextLabel
	if bannerPart and bannerPart:IsA("TextLabel") then
		banner = bannerPart
	else
		banner = label("RoundBannerLabel", hud, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.28),
			Size = UDim2.new(0.6, 0, 0, 56),
			TextScaled = true,
			TextColor3 = Color3.fromRGB(255, 228, 154),
			TextStrokeTransparency = 0.2,
		})
	end
	banner.Visible = false
	local function roundNow(): number
		local seconds = tonumber(ReplicatedStorage:GetAttribute("RunTime")) or 0
		return if seconds > 0 then seconds // Config.Chests.RoundLength + 1 else 0
	end
	local shownRound = roundNow()
	local shownWave = ReplicatedStorage:GetAttribute("EndlessWave")
	local bannerToken = 0
	local function showBanner(text: string)
		bannerToken += 1
		local token = bannerToken
		banner.Text = text
		banner.Visible = true
		task.delay(ROUND_BANNER_TIME, function()
			if token == bannerToken then
				banner.Visible = false
			end
		end)
	end
	local function updateRound()
		local round = roundNow()
		local wave = ReplicatedStorage:GetAttribute("EndlessWave")
		local inEndless = typeof(wave) == "number"
		roundLabel.Visible = round > 0 and not inEndless
		if round > 0 then
			roundLabel.Text = Text.Format("UI.Hud.Round", round)
		end
		-- Aynı anı SoundController'daki raund sesi de kullanır.
		if inEndless and wave ~= shownWave then
			showBanner(Text.Format("UI.Hud.NightBanner", wave))
		elseif not inEndless and round > shownRound then
			showBanner(Text.Format("UI.Hud.Round", round))
		end
		if round == 0 then
			banner.Visible = false
		end
		shownRound, shownWave = round, wave
	end
	ReplicatedStorage:GetAttributeChangedSignal("RunTime"):Connect(updateRound)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWave"):Connect(updateRound)
	Text.OnChanged(function()
		shownWave = ReplicatedStorage:GetAttribute("EndlessWave")
		updateRound()
	end)
	updateRound()

	-- Endless Night x2 hız düğmesi: basınca oyuncunun oyu açılır/kapanır (sunucu sayar ve karar verir).
	-- Şablonda EndlessSpeedButton yoksa Endless yazısının altına bir tane eklenir.
	local speedPart = UiBuild.find(hud, "EndlessSpeedButton")
	local speedButton: GuiButton
	if speedPart and speedPart:IsA("GuiButton") then
		speedButton = speedPart
	else
		speedButton = UiBuild.button("EndlessSpeedButton", endlessLabel, "", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 4),
			Size = UDim2.fromScale(0.3, 1.2),
		})
	end
	local speedText = speedButton:FindFirstChild("SpeedLabel", true)
	local function updateSpeed()
		local active = typeof(ReplicatedStorage:GetAttribute("EndlessWave")) == "number"
		speedButton.Visible = active and player:GetAttribute("Escaped") ~= true
		if not active then
			return
		end
		local speed = ReplicatedStorage:GetAttribute("EndlessSpeed") or 1
		local text = if speed > 1
			then Text.Format("UI.Hud.EndlessFastActive", speed)
			else Text.Format(
				"UI.Hud.EndlessFastVote",
				Config.EndlessNight.FastSpeed,
				ReplicatedStorage:GetAttribute("EndlessSpeedVotes") or 0,
				ReplicatedStorage:GetAttribute("EndlessSpeedNeeded") or 1
			)
		local target = if speedText and speedText:IsA("TextLabel") then speedText else speedButton
		if target:IsA("TextLabel") or target:IsA("TextButton") then
			target.Text = text
		end
		speedButton:SetAttribute("Voted", player:GetAttribute("EndlessSpeedVote") == true)
		speedButton:SetAttribute("Fast", speed > 1)
		if speedPart == nil then
			speedButton.BackgroundColor3 = if player:GetAttribute("EndlessSpeedVote") == true
				then Color3.fromRGB(70, 160, 90)
				else UiBuild.BUTTON
		end
	end
	speedButton.Activated:Connect(function()
		Remotes.EndlessSpeedVote:FireServer(player:GetAttribute("EndlessSpeedVote") ~= true)
	end)
	for _, attribute in { "EndlessWave", "EndlessSpeed", "EndlessSpeedVotes", "EndlessSpeedNeeded" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateSpeed)
	end
	player:GetAttributeChangedSignal("EndlessSpeedVote"):Connect(updateSpeed)
	player:GetAttributeChangedSignal("Escaped"):Connect(updateSpeed)
	Text.OnChanged(updateSpeed)
	updateSpeed()

	-- Silah yuvaları: WeaponSlot_1.. sırayla; boş yuvada ikon ve seviye gizli.
	local slotsFrame = UiBuild.find(hud, "WeaponSlotsFrame")
	if slotsFrame then
		local slots = {}
		for i = 1, 12 do
			local slot = slotsFrame:FindFirstChild(`WeaponSlot_{i}`, true)
			if slot == nil then
				break
			end
			local icon = slot:FindFirstChild("WeaponIcon", true)
			local level = slot:FindFirstChild("SlotLevelLabel", true)
			table.insert(slots, {
				Icon = if icon and icon:IsA("ImageLabel") then icon else nil,
				Level = if level and level:IsA("TextLabel") then level else nil,
			})
		end
		local function updateWeapons()
			local list = string.split(player:GetAttribute("RunWeapons") or "", ",")
			for i, slot in slots do
				local id, level = string.match(list[i] or "", "^([%w_]+):(%d+)$")
				if slot.Icon then
					slot.Icon.Image = if id then weaponIcon(id) else ""
					slot.Icon.Visible = id ~= nil
				end
				if slot.Level then
					slot.Level.Text = if id and level
						then Text.Format("UI.Hud.WeaponLevel", shownLevel(id, tonumber(level) :: number))
						else ""
					slot.Level.Visible = id ~= nil
				end
			end
		end
		player:GetAttributeChangedSignal("RunWeapons"):Connect(updateWeapons)
		Text.OnChanged(updateWeapons)
		updateWeapons()
	end

	SoulHud.Bind(hud)
end

local function setButtonText(button: GuiButton, text: string)
	if button:IsA("TextButton") then
		button.Text = text
	else
		local textLabel = button:FindFirstChildWhichIsA("TextLabel", true)
		if textLabel then
			textLabel.Text = text
		end
	end
end

-- Kart ekranı hakları: kalan hakkı olan düğme görünür ("Yenile (2)").
local function updateActions()
	for _, action in ACTIONS do
		local button = actionButtons[action]
		local left = (cardCharges :: any)[ACTION_CHARGE[action]] or 0
		if button then
			button.Visible = offerOpen and not picked and left > 0
			local text = if action == "Banish" and banishMode
				then Text.Get("UI.CardPick.BanishPick")
				else Text.Format(`UI.CardPick.{action}`, left)
			setButtonText(button, text)
		end
	end
end

local function bindCardActions()
	local frame = UiBuild.get(pickGui, "CardPickFrame") :: GuiObject
	for i, action in ACTIONS do
		local found = UiBuild.find(pickGui, `{action}Button`)
		local button: GuiButton
		if found and found:IsA("GuiButton") then
			button = found
		else
			button = UiBuild.button(`{action}Button`, frame, "", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5 + (i - 2) * 0.25, 0.97),
				Size = UDim2.fromScale(0.22, 0.09),
				Visible = false,
			})
		end
		actionButtons[action] = button
		button.Activated:Connect(function()
			local left = (cardCharges :: any)[ACTION_CHARGE[action]] or 0
			if not offerOpen or picked or left <= 0 then
				return
			end
			if action == "Banish" then
				banishMode = not banishMode
			elseif action == "Skip" then
				picked = true
				banishMode = false
				fadeCards(0)
				Remotes.CardAction:FireServer("Skip")
			else
				banishMode = false
				Sfx.Play("CardReroll")
				Remotes.CardAction:FireServer("Reroll")
			end
			updateActions()
		end)
	end
end

local function bind()
	hudGui = UiBuild.screen("HudGui", HUD_SPEC, placeholderHud)
	hideUnused(hudGui)
	UiBuild.bindLayout(hudGui)
	bindHealth(hudGui)
	bindRunHud(hudGui)
	xpFill = UiBuild.get(hudGui, "XpBarFrame/XpFillFrame")
	levelLabel = UiBuild.get(hudGui, "LevelLabel")
	waitingLabel = UiBuild.get(hudGui, "WaitingLabel")
	teamWaitLabel = UiBuild.get(hudGui, "TeamWaitLabel")
	-- WaitingLabel / PickWaitingLabel metni updateWaiting'te yazılır (kimin beklendiği değişken).

	pickGui = UiBuild.screen("CardPickGui", CARD_SPEC, placeholderCardPick, { Enabled = false })
	timerLabel = UiBuild.get(pickGui, "TimerLabel")
	UiBuild.setTexts(pickGui, { TitleLabel = "UI.CardPick.Title" })
	local pickWaiting = UiBuild.find(pickGui, "PickWaitingLabel")
	pickWaitingLabel = if pickWaiting and pickWaiting:IsA("TextLabel") then pickWaiting else nil
	for i = 1, Config.Progression.CardOptions do
		local button = UiBuild.get(pickGui, `Card{i}Button`) :: GuiButton
		button.Activated:Connect(function()
			if not offerOpen or picked then
				return
			end
			if banishMode then
				-- Sadece yeni silah ve pasif kart sürgün edilebilir (sunucu da kontrol eder).
				local option = currentOffer and currentOffer[i]
				if option and (option.Kind == "NewWeapon" or option.Kind == "Passive") then
					banishMode = false
					Sfx.Play("CardBanish")
					Remotes.CardAction:FireServer("Banish", i)
				end
				return
			end
			picked = true
			fadeCards(i)
			Sfx.Play("CardPick")
			Remotes.CardPick:FireServer(i)
		end)
		cardButtons[i] = button
	end
	bindCardActions()

	noticeGui = UiBuild.screen("NoticeGui", NOTICE_SPEC, placeholderNotice, { DisplayOrder = 10 })
	noticeLabel = UiBuild.get(noticeGui, "NoticeLabel")

	local goldGui = UiBuild.screen("GoldGui", GOLD_SPEC, placeholderGold)
	goldLabel = UiBuild.get(goldGui, "GoldLabel")
end

-- Altın: sunucunun yazdığı oyuncu nitelikleri (sadece gösterim).
local function updateGold()
	local player = Players.LocalPlayer
	if ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
		goldLabel.Text = DesignKit.number(tonumber(player:GetAttribute("RunGold")) or 0)
	else
		goldLabel.Text = DesignKit.number(tonumber(player:GetAttribute("Gold")) or 0)
	end
end

local function updateRole()
	local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	hudGui.Enabled = run
	-- Lobide sağ üst menünün yeri: oyuncu listesi sadece run'da görünür.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, run)
	if goldLayout then
		goldLayout()
	end
	local waiting = ReplicatedStorage:GetAttribute("RunWaiting") == true
	teamWaitLabel.Visible = waiting
	if waiting then
		teamWaitLabel.Text = Text.Format(
			"UI.Run.WaitingPlayers",
			#Players:GetPlayers(),
			ReplicatedStorage:GetAttribute("RunExpected") or 1
		)
	end
end

-- Güncelleme ---------------------------------------------------------------------------------
local function updateXp()
	local xp = runState:GetAttribute("Xp") or 0
	local need = math.max(runState:GetAttribute("XpToNext") or 1, 1)
	xpFill.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
	levelLabel.Text = Text.Format("UI.Hud.Level", runState:GetAttribute("Level") or 1)
end

-- Kart seçiminde beklenen oyuncular: sunucu RunState "PickWaiting" niteliğine adlarını yazar
-- (virgülle ayrılmış görünen adlar). Boşsa genel "Diğer oyuncular bekleniyor" yazısı.
local function waitingText(): string
	local names = runState:GetAttribute("PickWaiting")
	if type(names) == "string" and names ~= "" then
		return Text.Format("UI.CardPick.WaitingFor", names)
	end
	return Text.Get("UI.CardPick.Waiting")
end

local function updateWaiting()
	local text = waitingText()
	waitingLabel.Text = text
	if pickWaitingLabel then
		pickWaitingLabel.Text = text
	end
	waitingLabel.Visible = runState:GetAttribute("Paused") == true and (not offerOpen or picked)
	if pickWaitingLabel then
		pickWaitingLabel.Visible = offerOpen and picked
	end
end

-- Kartın ortasındaki ikon; yoksa nil. Evrim kartında option.Id eski silahtır, kart ise evrimi gösterir.
local function cardIcon(option: Types.CardOption): string?
	if option.Kind == "Passive" then
		return CardImages.PassiveIcons[option.Id]
	end
	if option.Kind == "Evolve" then
		return CardImages.WeaponIcons[Config.Weapons[option.Id].EvolvesInto or option.Id]
	end
	return CardImages.WeaponIcons[option.Id]
end

-- Kartın nadirliği: pasifte sunucunun çektiği, silahta Config'teki (evrimde evrimleşmiş silahınki).
local function cardRarity(option: Types.CardOption): Types.Rarity
	if option.Kind == "Passive" then
		return option.Rarity or "Common"
	end
	local weapon = Config.Weapons[option.Id]
	if option.Kind == "Evolve" and weapon.EvolvesInto then
		return Config.Weapons[weapon.EvolvesInto].Rarity or "Common"
	end
	return weapon.Rarity or "Common"
end

local function describe(option: Types.CardOption): (string, string, string)
	if option.Kind == "Passive" then
		local config = Config.Passives[option.Id]
		local rarity = option.Rarity or "Common"
		return Text.Get(config.DisplayNameKey),
			`{Text.Format("Card.Passive", option.Level)} · {Text.Get("Rarity." .. rarity)}`,
			Text.Get(config.DescriptionKey)
	end
	local weapon = Config.Weapons[option.Id]
	if option.Kind == "Evolve" and weapon.EvolvesInto then
		local evolved = Config.Weapons[weapon.EvolvesInto]
		return Text.Get(evolved.DisplayNameKey),
			`{Text.Get("Card.Evolve")} · {Text.Get("Rarity." .. evolved.Rarity)}`,
			Text.Get(evolved.DescriptionKey)
	end
	local kind = if option.Kind == "NewWeapon"
		then Text.Get("Card.NewWeapon")
		else Text.Format("Card.UpgradeWeapon", shownLevel(option.Id, option.Level))
	return Text.Get(weapon.DisplayNameKey),
		`{kind} · {Text.Get("Rarity." .. weapon.Rarity)}`,
		Text.Get(weapon.DescriptionKey)
end

-- Kart yazıları (dil değişince de yeniden yazılır).
local function writeCards(offer: { Types.CardOption })
	for i, button in cardButtons do
		local option = offer[i]
		if option then
			local name, kind, desc = describe(option);
			(UiBuild.get(button, "NameLabel") :: TextLabel).Text = name;
			(UiBuild.get(button, "KindLabel") :: TextLabel).Text = kind;
			(UiBuild.get(button, "DescLabel") :: TextLabel).Text = desc
		end
	end
end

local function showOffer(offer: { Types.CardOption }?, charges: Types.CardCharges?)
	currentOffer = offer
	banishMode = false
	if offer == nil or #offer == 0 then
		offerOpen = false
		pickGui.Enabled = false
		updateWaiting()
		updateActions()
		return
	end
	cardCharges = charges or { Rerolls = 0, Skips = 0, Banishes = 0 }
	offerOpen, picked = true, false
	fadeCards(nil)
	for i, button in cardButtons do
		local option = offer[i]
		button.Visible = option ~= nil
		if option then
			local rarity = cardRarity(option)
			-- İsteğe bağlı: nadirlik rengi. Şablonda "RarityStroke" (UIStroke) varsa boyanır,
			-- ayrıca kartın "Rarity" niteliği yazılır (tasarım kendi rengini seçebilir).
			local stroke = button:FindFirstChild("RarityStroke", true)
			if stroke and stroke:IsA("UIStroke") then
				stroke.Color = RARITY_COLORS[rarity]
			end
			button:SetAttribute("Rarity", rarity)
			-- İsteğe bağlı görseller (Kişi 3 şablonu): "FrameImage" nadirliğe göre kart çerçevesi,
			-- "IconImage" silahın ya da pasifin ikonu (Config/CardImages). Yoksa ya da ID boşsa dokunulmaz.
			local frameImage = button:FindFirstChild("FrameImage", true)
			if frameImage and frameImage:IsA("ImageLabel") then
				-- Çerçevesi olmayan (ya da ID'si boş) nadirlik, gri Common çerçevesine düşer ve nadirliğin
				-- rengine boyanır (ör. Uncommon yeşil). Kendi çerçevesi olan boyanmaz.
				local own = CardImages.Frames[rarity]
				local hasOwn = own ~= nil and own ~= ""
				local id = if hasOwn then own else CardImages.Frames.Common
				if id and id ~= "" then
					frameImage.Image = id
					frameImage.ImageColor3 = if hasOwn then Color3.new(1, 1, 1) else RARITY_COLORS[rarity]
				end
			end
			local iconImage = button:FindFirstChild("IconImage", true)
			if iconImage and iconImage:IsA("ImageLabel") then
				local id = cardIcon(option)
				iconImage.Image = id or ""
				iconImage.Visible = id ~= nil and id ~= ""
			end
		end
	end
	writeCards(offer)
	pickGui.Enabled = true
	updateWaiting()
	updateActions()

	-- Geri sayım: saniyede bir güncelle (her kare değil). Yenilenen teklif eski döngüyü bitirir.
	timerToken += 1
	local token = timerToken
	task.spawn(function()
		while pickGui.Enabled and token == timerToken do
			local remaining = (runState:GetAttribute("PickDeadline") or 0) - workspace:GetServerTimeNow()
			timerLabel.Text = Text.Format("UI.CardPick.Timer", math.max(math.ceil(remaining), 0))
			task.wait(0.25)
		end
	end)
end

-- Sunucudan gelen kısa bildirim (ör. kilitli portal). Sadece Strings anahtarı ve argümanlar gelir.
local function showNotice(key: any, ...: any)
	if type(key) ~= "string" or string.sub(key, 1, 10) ~= "UI.Notice." then
		return
	end
	-- Metin argümanları da anahtar olabilir ("Rarity.Rare" -> "Nadir"); anahtar değilse kendisi kalır.
	if key == "UI.Notice.EndlessStart" then
		Sfx.Play("Victory") -- ana boss yenildi; run Endless Night ile sürüyor
	else
		Sfx.Play(if ERROR_NOTICES[key] then "Error" else "Notification")
	end
	noticeLabel.Text = Text.FormatKeyed(key, ...)
	noticeLabel.Visible = true
	noticeToken += 1
	local token = noticeToken
	task.delay(NOTICE_TIME, function()
		if token == noticeToken then
			noticeLabel.Visible = false
		end
	end)
end

-- Test için: HUD ve bildirimin görünen hali.
function UIController.GetState(_self: typeof(UIController)): { [string]: any }
	return {
		HudEnabled = hudGui.Enabled,
		Level = levelLabel.Text,
		Timer = (UiBuild.get(hudGui, "TimerLabel") :: TextLabel).Text,
		Weapons = Players.LocalPlayer:GetAttribute("RunWeapons"),
		SoulSkillCooldown = Players.LocalPlayer:GetAttribute("SoulSkillCooldown"),
		SoulUltimateCooldown = Players.LocalPlayer:GetAttribute("SoulUltimateCooldown"),
		XpFill = xpFill.Size.X.Scale,
		PickEnabled = pickGui.Enabled,
		NoticeVisible = noticeLabel.Visible,
		Gold = goldLabel.Text,
		Notice = noticeLabel.Text,
	}
end

function UIController:Init()
	runState = ReplicatedStorage:WaitForChild("RunState")
	bind()
	Remotes.Notice.OnClientEvent:Connect(showNotice)

	for _, attribute in { "Xp", "XpToNext", "Level" } do
		runState:GetAttributeChangedSignal(attribute):Connect(updateXp)
	end
	runState:GetAttributeChangedSignal("Paused"):Connect(updateWaiting)
	runState:GetAttributeChangedSignal("PickWaiting"):Connect(updateWaiting)
	Remotes.CardOffer.OnClientEvent:Connect(function(offer: any, _timeout: any, charges: any)
		if offer ~= nil and type(offer) ~= "table" then
			return
		end
		local left: Types.CardCharges? = nil
		if type(charges) == "table" then
			left = {
				Rerolls = tonumber(charges.Rerolls) or 0,
				Skips = tonumber(charges.Skips) or 0,
				Banishes = tonumber(charges.Banishes) or 0,
			}
		end
		showOffer(offer, left)
	end)
	for _, attribute in { "ServerRole", "RunWaiting", "RunExpected" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateRole)
	end
	Players.PlayerAdded:Connect(updateRole)
	Players.PlayerRemoving:Connect(updateRole)
	for _, attribute in { "Gold", "RunGold" } do
		Players.LocalPlayer:GetAttributeChangedSignal(attribute):Connect(updateGold)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateGold)
	Text.OnChanged(function()
		updateXp()
		updateGold()
		updateRole()
		updateWaiting()
		updateActions()
		local offer = currentOffer
		if offer and pickGui.Enabled then
			writeCards(offer)
		end
	end)
	updateXp()
	updateRole()
	updateGold()
end

function UIController:Start()
	-- Seçimden sonra (picked) bekleme yazısı gözüksün.
	for _, button in cardButtons do
		button.Activated:Connect(updateWaiting)
	end
end

return UIController
