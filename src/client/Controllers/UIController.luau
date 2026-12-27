--!strict
-- HUD (takım XP barı), kart seçim ekranı ve kısa bildirimler. Parçaları Util/HudView kurar (assets/UI/<ScreenGui adı>
-- altında bir şablon varsa o kullanılır). Sözleşme:
--   HudGui > XpBarFrame > XpFillFrame, LevelLabel, WaitingLabel, TeamWaitLabel, TimerLabel (run süresi)
--     HealthBarFrame/HealthFillFrame + HealthLabel, WeaponSlotsFrame > WeaponSlot_1.. (TileFrame, LockImage;
--     HudView.setSlot yazar), SoulAbilitiesFrame > PassiveFrame, SkillButton, UltiButton (Util/SoulHud),
--     RoundLabel ("Raund 3", süre yazısının altında; Endless Night'ta yerine EndlessLabel), CheckpointLabel,
--     EndlessSpeedButton, RoundBannerLabel (yeni raundda ortada kısa yazı)
--   HudGui sadece run sunucusunda görünür (ReplicatedStorage "ServerRole" niteliği). Kart seçerken sadece silah
--     yuvaları kalır; oyuncu düşünce alt kısım, sonuç ekranında hepsi gizlenir (oyuncunun "RunOverlay" niteliği).
--   CardPickGui (Util/CardStage kurar ve oynatır) > CardPickFrame, TitleLabel, SubtitleLabel, TimerLabel,
--     PickWaitingLabel, Card1Button.. (IconImage, NameLabel, KindLabel, DescLabel), RerollButton, SkipButton,
--     BanishButton (pasif ağaçtan gelen run başına haklar; hakkı olmayana gizli)
--   NoticeGui > NoticeFrame > NoticeLabel (Remotes.Notice ile gelen "UI.Notice.*" metni birkaç saniye görünür)
--   GoldGui > GoldLabel (lobide profildeki altın, run'da bu run'da toplanan altın)
-- Sunucuya sadece istek gider: "kaçıncı kartı seçtim". Değer göndermez.
-- UI bir kez kurulur; sadece değer değişince güncellenir (her kare yeniden oluşturma yok).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local UiImages = require(ReplicatedStorage.Shared.Config.UiImages)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulHud = require(script.Parent.Parent.Util.SoulHud)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local CardStage = require(script.Parent.Parent.Util.CardStage)
local EvolveScene = require(script.Parent.Parent.Util.EvolveScene)
local HudView = require(script.Parent.Parent.Util.HudView)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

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
local pickWaitingLabel: TextLabel
local weaponSlots: { [number]: GuiObject } = {} -- HUD'daki silah yuvaları
local noticeGui: ScreenGui
local noticeFrame: GuiObject
local noticeLabel: TextLabel
local goldGui: ScreenGui
local goldLabel: TextLabel
local runGoldLabel: TextLabel
local noticeToken = 0
local offerOpen = false
local picked = false
local cardCharges: Types.CardCharges = { Rerolls = 0, Skips = 0, Banishes = 0 }
local currentOffer: { Types.CardOption }? = nil
local banishMode = false -- Sürgün'e basıldı: sıradaki kart tıklaması sürgün eder
local timerToken = 0
local ACTIONS = { "Reroll", "Skip", "Banish" }
local ACTION_CHARGE: { [string]: string } = { Reroll = "Rerolls", Skip = "Skips", Banish = "Banishes" }

local make, frame = UiBuild.make, DesignKit.frame

-- Sözleşmeler (docs/UI-sozlesmesi.md). Kişi 3'ün şablonu bunlara uymalı.
local HUD_SPEC: UiBuild.Spec = {
	XpBarFrame = "GuiObject",
	["XpBarFrame/XpFillFrame"] = "GuiObject", -- genişliği (Size.X.Scale) 0..1 XP oranı
	LevelLabel = "TextLabel",
	WaitingLabel = "TextLabel",
	TeamWaitLabel = "TextLabel",
	TimerLabel = "TextLabel", -- run süresi "MM:SS" (ReplicatedStorage "RunTime")
	RoundLabel = "TextLabel",
	EndlessLabel = "TextLabel",
	CheckpointLabel = "TextLabel",
	EndlessSpeedButton = "TextButton",
	RoundBannerLabel = "TextLabel",
	["HealthBarFrame/HealthFillFrame"] = "GuiObject",
	HealthLabel = "TextLabel",
	TimerFrame = "GuiObject",
	VitalsFrame = "GuiObject",
	["WeaponSlotsFrame/WeaponSlot_1"] = "GuiObject",
	["SoulAbilitiesFrame/SkillButton"] = "GuiObject",
	["SoulAbilitiesFrame/UltiButton"] = "GuiObject",
}
local CARD_SPEC: UiBuild.Spec = {
	CardPickFrame = "GuiObject",
	TitleLabel = "TextLabel",
	SubtitleLabel = "TextLabel",
	TimerLabel = "TextLabel",
	PickWaitingLabel = "TextLabel",
	RerollButton = "GuiButton",
	SkipButton = "GuiButton",
	BanishButton = "GuiButton",
}
for i = 1, Config.Progression.CardOptions do
	CARD_SPEC[`Card{i}Button`] = "GuiButton"
	CARD_SPEC[`Card{i}Button/BackImage`] = "ImageLabel"
	CARD_SPEC[`Card{i}Button/NameLabel`] = "TextLabel"
	CARD_SPEC[`Card{i}Button/KindLabel`] = "TextLabel"
	CARD_SPEC[`Card{i}Button/DescLabel`] = "TextLabel"
end
local NOTICE_SPEC: UiBuild.Spec = { NoticeFrame = "GuiObject", ["NoticeFrame/NoticeLabel"] = "TextLabel" }
local GOLD_SPEC: UiBuild.Spec = { GoldLabel = "TextLabel", RunGoldLabel = "TextLabel" }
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
local LOW_HEALTH = 0.3 -- canın bu oranın altında kalp ikonu atar (görsel)
local HEARTBEAT = TweenInfo.new(0.32, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out) -- büyükten yerine oturma
local ROUND_BANNER_TIME = 2 -- sn; yeni raund yazısının ortada kalma süresi (görsel)

-- Altın çubuğu (Figma "Lobi v7"): lobide sol altta, telefonda üstte; run'da sağda (sol alt HUD'un).
local goldLayout: (() -> ())? = nil

local function buildGold(gui: ScreenGui)
	local kit = DesignKit.new()
	local at = DesignKit.at
	local lobbyFrame = kit.group(gui, "LobbyGoldFrame", "Left", 304, 56, at(34, 992, 1), nil)
	local phoneFrame = kit.group(gui, "PhoneGoldFrame", "Right", 304, 56, nil, at(543, 12, 0.518))
	-- Run'da çubuk yok: sağ üstte ikon ve toplanan altın.
	local runFrame = frame(
		kit.group(gui, "RunGoldGroup", "Right", 304, 60, at(1642, 18, 0.75), at(713, 6, 0.4)),
		"RunGoldFrame",
		0,
		0,
		304,
		60
	)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, runFrame)
	DesignKit.image(runFrame, "ui_i_gold", 0, 0, 50)
	kit.text(runFrame, "RunGoldLabel", 0, 0, 36, { Flow = true, Color = DesignKit.YELLOW }).LayoutOrder = 2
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
		runFrame.Visible, bar.Visible = run, not run
		bar.Parent = if layout.IsPhone then phoneFrame else lobbyFrame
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

-- Parça büyükten yerine oturur (seviye, raund yazısı).
local function pop(object: Instance, from: number)
	local scale = object:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = from
		TweenService:Create(scale, POP, { Scale = 1 }):Play()
	end
end

-- Bağlama --------------------------------------------------------------------------------
-- Can çubuğu: "HealthBarFrame/HealthFillFrame" genişliği ve
-- "HealthLabel" metni yerel karakterin Humanoid canından. Sadece gösterim; can sunucuda.
local function bindHealth(hud: ScreenGui)
	local fill = UiBuild.get(hud, "HealthBarFrame/HealthFillFrame") :: GuiObject
	local text = UiBuild.get(hud, "HealthLabel") :: TextLabel
	-- Can azalınca kalp atar.
	local heart = UiBuild.find(hud, "HealthBarFrame/HeartImage")
	local heartScale = heart and heart:FindFirstChildOfClass("UIScale")
	local beat = if heartScale then TweenService:Create(heartScale, HEARTBEAT, { Scale = 1.35 }) else nil
	local beating = false
	local function setBeat(on: boolean)
		if beat and heartScale and on ~= beating then
			beating = on
			if on then
				beat:Play()
			else
				beat:Cancel()
				heartScale.Scale = 1
			end
		end
	end
	-- Çubuk sadece son karakteri izler. Ölen karakterin Humanoid'i istemcide Destroying göndermeyebilir;
	-- dinleyicisi açık kalırsa kalkan her değiştiğinde çubuğa onun 0 canını yazar.
	local connections: { RBXScriptConnection } = {}
	local tracked: Model? = nil
	local function track(character: Model)
		tracked = character
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if tracked ~= character or not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		local function update()
			local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
			fill.Size = UDim2.new(ratio, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
			setBeat(ratio > 0 and ratio <= LOW_HEALTH)
			local shield = tonumber(Players.LocalPlayer:GetAttribute("SoulShield")) or 0
			text.Text = `{math.ceil(humanoid.Health)} / {math.ceil(humanoid.MaxHealth)}`
				.. (if shield > 0 then ` (+{math.ceil(shield)})` else "")
		end
		table.insert(connections, humanoid.HealthChanged:Connect(update))
		table.insert(connections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update))
		table.insert(connections, Players.LocalPlayer:GetAttributeChangedSignal("SoulShield"):Connect(update))
		update()
	end
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(track)
	if player.Character then
		task.spawn(track, player.Character)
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
	return UiImages.ui_inv_i_weapon -- ikonu henüz gelmemiş silah: yuva boş görünmesin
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

	-- Endless Night: dalga ve ödül çarpanı raund yazısının yerinde, altında checkpoint'e kalan dalga.
	local endlessLabel = UiBuild.get(hud, "EndlessLabel") :: TextLabel
	local checkpointLabel = UiBuild.get(hud, "CheckpointLabel") :: TextLabel
	local function updateEndless()
		local wave = ReplicatedStorage:GetAttribute("EndlessWave")
		local night, details = endlessLabel.Parent :: GuiObject, checkpointLabel.Parent :: GuiObject
		night.Visible = typeof(wave) == "number"
		details.Visible = night.Visible
		if typeof(wave) == "number" then
			endlessLabel.Text =
				Text.Format("UI.Hud.Endless", wave, ReplicatedStorage:GetAttribute("EndlessMultiplier") or 1)
			local left = tonumber(ReplicatedStorage:GetAttribute("EndlessCheckpointIn")) or 0
			checkpointLabel.Text = Text.Format("UI.Hud.Checkpoint", left)
			HudView.setSteps(details, left)
		end
	end
	for _, attribute in { "EndlessWave", "EndlessMultiplier", "EndlessCheckpointIn" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateEndless)
	end
	Text.OnChanged(updateEndless)
	updateEndless()

	-- Raund: run süresi Config/Chests RoundLength'lik parçalardır (sandık puanı da raund başına).
	-- Süre yazısının altında "Raund 3" (Endless Night'ta yerine EndlessLabel); yeni raund başlayınca
	-- ekranın ortasında kısa bir an büyük yazı.
	local roundLabel = UiBuild.get(hud, "RoundLabel") :: TextLabel
	local banner = UiBuild.get(hud, "RoundBannerLabel") :: TextLabel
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
		pop(banner, 1.7)
		task.delay(ROUND_BANNER_TIME, function()
			if token == bannerToken then
				banner.Visible = false
			end
		end)
	end
	local roundFrame = roundLabel.Parent :: GuiObject
	local function updateRound()
		local round = roundNow()
		local wave = ReplicatedStorage:GetAttribute("EndlessWave")
		local inEndless = typeof(wave) == "number"
		roundFrame.Visible = round > 0 and not inEndless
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
	local speedButton = UiBuild.get(hud, "EndlessSpeedButton") :: TextButton
	local function updateSpeed()
		local active = typeof(ReplicatedStorage:GetAttribute("EndlessWave")) == "number"
		speedButton.Visible = active and player:GetAttribute("Escaped") ~= true
		if not active then
			return
		end
		local speed = ReplicatedStorage:GetAttribute("EndlessSpeed") or 1
		speedButton.Text = if speed > 1
			then Text.Format("UI.Hud.EndlessFastActive", speed)
			else Text.Format(
				"UI.Hud.EndlessFastVote",
				Config.EndlessNight.FastSpeed,
				ReplicatedStorage:GetAttribute("EndlessSpeedVotes") or 0,
				ReplicatedStorage:GetAttribute("EndlessSpeedNeeded") or 1
			)
		-- Oyunu veren oyuncuda düğme yeşil.
		DesignKit.setGloss(speedButton, if player:GetAttribute("EndlessSpeedVote") == true then "Green" else "Purple")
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

	-- Silah yuvaları: WeaponSlot_1.. sırayla. Oyuncunun açmadığı yuvada kilit durur (kendi "WeaponSlots" niteliği,
	-- PassiveTreeController yazar).
	for _, slot in (UiBuild.get(hud, "WeaponSlotsFrame") :: Instance):GetChildren() do
		local index = tonumber(string.match(slot.Name, "^WeaponSlot_(%d+)$"))
		if index then
			weaponSlots[index] = slot :: GuiObject
		end
	end
	local shown: { [number]: string } = {}
	local function updateWeapons()
		local list = string.split(player:GetAttribute("RunWeapons") or "", ",")
		local open = tonumber(player:GetAttribute("WeaponSlots")) or #weaponSlots
		for i, slot in weaponSlots do
			local id, level = string.match(list[i] or "", "^([%w_]+):(%d+)$")
			local weapon = id and Config.Weapons[id]
			HudView.setSlot(
				slot,
				if weapon then weaponIcon(weapon.Id) else nil,
				if weapon then weapon.Rarity or "Common" else "Grey",
				if weapon and level then shownLevel(weapon.Id, tonumber(level) :: number) else 0,
				weapon ~= nil and weapon.IsEvolution == true,
				i > open
			)
			-- Yeni silah ya da seviye: yuva kısaca büyür.
			local entry = if weapon then list[i] else ""
			if entry ~= "" and entry ~= (shown[i] or "") then
				pop(slot, 1.25)
			end
			shown[i] = entry
		end
	end
	player:GetAttributeChangedSignal("RunWeapons"):Connect(updateWeapons)
	player:GetAttributeChangedSignal("WeaponSlots"):Connect(updateWeapons)
	updateWeapons()

	SoulHud.Bind(hud)
end

-- Başlıklar: özel kart açılınca "Efsanevi kart!" / "Evrim hazır!"; Sürgün'e basılınca ne yapılacağı.
local function updateTitles()
	local highlighted = "UI.CardPick.LegendaryTitle"
	for _, option in currentOffer or {} do
		if option.Kind == "Evolve" then
			highlighted = "UI.CardPick.EvolveTitle"
		end
	end
	CardStage.SetTitles(
		Text.Get("UI.CardPick.Title"),
		Text.Get(highlighted),
		Text.Get(if banishMode then "UI.CardPick.BanishPick" else "UI.CardPick.Subtitle")
	)
end

-- Kart ekranı hakları: kalan hakkı olan düğme, üstünde sayısıyla görünür.
local function updateActions()
	updateTitles()
	local open = offerOpen and not picked
	local counts = { Reroll = cardCharges.Rerolls, Skip = cardCharges.Skips, Banish = cardCharges.Banishes }
	CardStage.SetActions(if open then counts else nil, banishMode)
end

local updateWaiting: () -> ()
local playEvolve: (option: Types.CardOption) -> ()

local function bindCardActions()
	for _, action in ACTIONS do
		local button = UiBuild.get(pickGui, `{action}Button`) :: GuiButton
		button.Activated:Connect(function()
			local left = (cardCharges :: any)[ACTION_CHARGE[action]] or 0
			if not offerOpen or picked or left <= 0 then
				return
			end
			CardStage.Skip()
			if action == "Banish" then
				banishMode = not banishMode
			elseif action == "Skip" then
				picked = true
				banishMode = false
				CardStage.Pick(0)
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
	hudGui = UiBuild.screen("HudGui", HUD_SPEC, HudView.hud)
	bindHealth(hudGui)
	bindRunHud(hudGui)
	xpFill = UiBuild.get(hudGui, "XpBarFrame/XpFillFrame")
	levelLabel = UiBuild.get(hudGui, "LevelLabel")
	waitingLabel = UiBuild.get(hudGui, "WaitingLabel")
	teamWaitLabel = UiBuild.get(hudGui, "TeamWaitLabel")
	-- WaitingLabel / PickWaitingLabel metni updateWaiting'te yazılır (kimin beklendiği değişken).

	-- RunGui (5) üstünde: boss barı kart başlıklarını kapatmasın.
	pickGui = UiBuild.screen("CardPickGui", CARD_SPEC, CardStage.Build, { Enabled = false, DisplayOrder = 6 })
	timerLabel = UiBuild.get(pickGui, "TimerLabel")
	UiBuild.setTexts(pickGui, {
		RerollButton = "UI.CardPick.Reroll",
		SkipButton = "UI.CardPick.Skip",
		BanishButton = "UI.CardPick.Banish",
	})
	EvolveScene.Init()
	pickWaitingLabel = UiBuild.get(pickGui, "PickWaitingLabel")
	for i = 1, Config.Progression.CardOptions do
		local button = UiBuild.get(pickGui, `Card{i}Button`) :: GuiButton
		button.Activated:Connect(function()
			if not offerOpen or picked or CardStage.Skip() then
				return -- kartlar açılırken ilk tıklama sadece açılışı bitirir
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
			CardStage.Pick(i)
			Sfx.Play("CardPick")
			local option = currentOffer and currentOffer[i]
			if option and option.Kind == "Evolve" then
				playEvolve(option)
			end
			Remotes.CardPick:FireServer(i)
			updateWaiting()
			updateActions()
		end)
	end
	bindCardActions()

	noticeGui = UiBuild.screen("NoticeGui", NOTICE_SPEC, HudView.notice, { DisplayOrder = 10 })
	noticeFrame = UiBuild.get(noticeGui, "NoticeFrame")
	noticeLabel = UiBuild.get(noticeGui, "NoticeFrame/NoticeLabel")

	goldGui = UiBuild.screen("GoldGui", GOLD_SPEC, buildGold)
	goldLabel = UiBuild.get(goldGui, "GoldLabel")
	runGoldLabel = UiBuild.get(goldGui, "RunGoldLabel")
end

-- Altın: sunucunun yazdığı oyuncu nitelikleri (sadece gösterim).
local function updateGold()
	local player = Players.LocalPlayer
	runGoldLabel.Text = `+{DesignKit.number(tonumber(player:GetAttribute("RunGold")) or 0)}`
	goldLabel.Text = DesignKit.number(tonumber(player:GetAttribute("Gold")) or 0)
end

-- Kart seçerken sadece silah yuvaları kalır (boss çubuğunu RunController gizler); düşen oyuncuda alt kısım,
-- sonuç ekranında hepsi gizlenir.
local function updateHud()
	local player = Players.LocalPlayer
	local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	local overlay = player:GetAttribute("RunOverlay")
	hudGui.Enabled = run and overlay ~= "Result"
	goldGui.Enabled = not (run and overlay == "Result")
	local alive = overlay ~= "Down"
	local shown: { [string]: boolean } = {
		TimerFrame = not offerOpen,
		SpeedFrame = not offerOpen,
		BannerFrame = not offerOpen and alive,
		VitalsFrame = not offerOpen and alive,
		SoulAbilitiesFrame = not offerOpen and alive,
		WeaponSlotsFrame = alive,
	}
	for name, visible in shown do
		local part = hudGui:FindFirstChild(name, true)
		if part and part:IsA("GuiObject") then
			part.Visible = visible
		end
	end
	player:SetAttribute("CardPickOpen", offerOpen)
end

local function updateRole()
	updateHud()
	-- Oyuncu listesinin yerinde lobide menü, run'da altın durur.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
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
	local level = tostring(runState:GetAttribute("Level") or 1)
	if levelLabel.Text ~= level then
		levelLabel.Text = level
		pop(levelLabel.Parent :: Instance, 1.3)
	end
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

updateWaiting = function()
	local text = waitingText()
	waitingLabel.Text = text
	pickWaitingLabel.Text = text
	waitingLabel.Visible = runState:GetAttribute("Paused") == true and (not offerOpen or picked)
	pickWaitingLabel.Visible = offerOpen and picked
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

-- Seçilen evrimin sahnesi. Yeni silah, eskisinin HUD'daki yuvasına uçar.
playEvolve = function(option)
	local old = Config.Weapons[option.Id]
	local new = Config.Weapons[old.EvolvesInto or option.Id]
	local slot: GuiObject? = nil
	for index, entry in string.split(Players.LocalPlayer:GetAttribute("RunWeapons") or "", ",") do
		if string.match(entry, "^[%w_]+") == old.Id then
			slot = weaponSlots[index]
		end
	end
	EvolveScene.Play(
		{ Icon = weaponIcon(old.Id), Name = Text.Get(old.DisplayNameKey) },
		{ Icon = weaponIcon(new.Id), Name = Text.Get(new.DisplayNameKey) },
		Text.Get("UI.CardPick.EvolveScene"),
		slot,
		function()
			Remotes.CardAction:FireServer("SceneDone")
		end
	)
end

local function describe(option: Types.CardOption): CardStage.CardView
	local rarity = cardRarity(option)
	local view: CardStage.CardView = {
		Rarity = rarity,
		Evolve = option.Kind == "Evolve",
		Icon = cardIcon(option) or "",
		Name = "",
		Kind = "",
		Desc = "",
	}
	local rarityName = Text.Get("Rarity." .. rarity)
	if option.Kind == "Passive" then
		local config = Config.Passives[option.Id]
		view.Name, view.Desc = Text.Get(config.DisplayNameKey), Text.Get(config.DescriptionKey)
		view.Kind = `{Text.Format("Card.Passive", option.Level)} · {rarityName}`
		view.Badge = if option.Level == 1 then Text.Get("Card.New") else nil
		return view
	end
	local weapon = Config.Weapons[option.Id]
	local shown = Config.Weapons[if view.Evolve then weapon.EvolvesInto or option.Id else option.Id]
	view.Name, view.Desc = Text.Get(shown.DisplayNameKey), Text.Get(shown.DescriptionKey)
	if view.Evolve then
		view.OldIcon = weaponIcon(option.Id)
		view.Kind = Text.Format("Card.EvolveFrom", Text.Get(weapon.DisplayNameKey))
		view.Badge = Text.Get("Card.Evolve")
		return view
	end
	view.Pips = shownLevel(option.Id, option.Level)
	view.Kind = `{Text.Format("Card.UpgradeWeapon", view.Pips)} · {rarityName}`
	view.Badge = if option.Kind == "NewWeapon" then Text.Get("Card.New") else nil
	return view
end

local function describeAll(offer: { Types.CardOption }): { CardStage.CardView }
	local views = {}
	for index, option in offer do
		views[index] = describe(option)
	end
	return views
end

local function showOffer(offer: { Types.CardOption }?, charges: Types.CardCharges?)
	currentOffer = offer
	banishMode = false
	timerToken += 1
	if offer == nil or #offer == 0 then
		offerOpen = false
		CardStage.Close()
		updateHud()
		updateWaiting()
		return
	end
	cardCharges = charges or { Rerolls = 0, Skips = 0, Banishes = 0 }
	offerOpen, picked = true, false
	updateHud()
	updateActions()
	updateWaiting()
	CardStage.Show(describeAll(offer))

	-- Geri sayım: saniyede birkaç kez güncelle (her kare değil). Yenilenen teklif eski döngüyü bitirir.
	local token = timerToken
	task.spawn(function()
		while token == timerToken do
			local remaining = math.max((runState:GetAttribute("PickDeadline") or 0) - workspace:GetServerTimeNow(), 0)
			timerLabel.Text = Text.Format("UI.CardPick.Timer", math.ceil(remaining))
			CardStage.SetTimer(remaining / Config.Progression.PickTimeout)
			task.wait(0.1)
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
	noticeFrame.Visible = true
	noticeToken += 1
	local token = noticeToken
	task.delay(NOTICE_TIME, function()
		if token == noticeToken then
			noticeFrame.Visible = false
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
		PickEnabled = offerOpen,
		NoticeVisible = noticeFrame.Visible,
		Gold = goldLabel.Text,
		RunGold = runGoldLabel.Text,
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
	Players.LocalPlayer:GetAttributeChangedSignal("RunOverlay"):Connect(updateHud)
	Text.OnChanged(function()
		updateXp()
		updateGold()
		updateRole()
		updateWaiting()
		updateActions()
		local offer = currentOffer
		if offer and offerOpen then
			CardStage.Write(describeAll(offer))
		end
	end)
	updateXp()
	updateRole()
	updateGold()
end

function UIController:Start() end

return UIController
