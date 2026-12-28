--!strict
-- Ayarlar ekranı (lobide ve run'da): müzik ve efekt sesi, hasar sayıları, sarsıntı, ışık efektleri. Liste ve
-- varsayılanlar Config/Settings, değerler Util/SettingsStore. Parçalar (docs/UI-sozlesmesi.md):
--   SettingsGui > MenuFrame > OpenButton (lobi), RunMenuFrame > OpenButton (run),
--   SettingsFrame > ScreenFrame > BoxFrame > <Ayar ID'si> (NameLabel, HintLabel, SliderFrame ya da ToggleButton), ResetButton
-- Işık efektleri ayarını da bu controller uygular (gölgeler, Bloom, güneş huzmeleri; sadece bu istemcide).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local SettingsStore = require(script.Parent.Parent.Util.SettingsStore)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

-- Görsel sabitler (tasarım pikseli).
local BOX_X, BOX_Y, BOX_W = 360, 170, 1200
local PAD, ROW_H, ROW_STEP = 28, 124, 138
local CONTROL_W = 470 -- satırın sağındaki çubuk ya da düğmenin alanı
local TRACK_H, KNOB = 40, 60
local RUN_ORDER = 4 -- run'da pencere HUD'un üstünde, kart ve sonuç ekranlarının (5, 6) altında

local SettingsController = {
	Name = "SettingsController",
}

local localPlayer = Players.LocalPlayer :: Player
local kit = DesignKit.new(1.3)
local gui: ScreenGui
local view: DesignKit.Screen
local lobbyButton: TextButton
local runButton: TextButton
local renders: { () -> () } = {}

local function inRun(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") == "Run"
end

-- Kaydırma çubuğu: satırın sağ yarısının tamamı dokunma alanıdır (telefonda ince çubuk zor tutulur).
local function buildSlider(row: Frame, id: string)
	local holder = DesignKit.frame(row, "SliderFrame", BOX_W - PAD * 2 - CONTROL_W - 24, 0, CONTROL_W, ROW_H)
	local bar = kit.meter(holder, "SliderBar", "Purple", KNOB / 2, (ROW_H - TRACK_H) / 2, CONTROL_W - 180, TRACK_H, 22)
	bar.Label.Visible = false
	local track = bar.Frame
	local knob = DesignKit.frame(track, "KnobFrame", 0, TRACK_H / 2, KNOB, KNOB)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BackgroundTransparency = 0
	knob.ZIndex = 4
	kit.border(knob, DesignKit.INK, 5, KNOB / 2)
	local value = kit.text(holder, "ValueLabel", CONTROL_W, ROW_H / 2, 32, { Align = "Right", Width = 104 })

	local function render()
		local percent = tonumber(SettingsStore.Get(id)) or 0
		DesignKit.setBar(bar, percent / 100)
		knob.Position = UDim2.fromScale(percent / 100, 0.5)
		value.Text = Text.Format("UI.Settings.Percent", percent)
	end
	table.insert(renders, render)

	local hit = DesignKit.hit(holder, "SliderButton")
	local dragging: InputObject? = nil
	local function drag(input: InputObject)
		local width = track.AbsoluteSize.X
		if width > 0 then
			local ratio = math.clamp((input.Position.X - track.AbsolutePosition.X) / width, 0, 1)
			local step = Config.Settings.VolumeStep
			SettingsStore.Set(id, math.round(ratio * 100 / step) * step)
		end
	end
	hit.InputBegan:Connect(function(input)
		-- Başka satırdan kayarak gelen parmak da InputBegan verir (durumu Change): sadece burada başlayan dokunuş tutar.
		if input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			drag(input)
		end
	end)
	-- Parmak ya da fare çubuğun dışına kaysa da sürükleme sürer.
	UserInputService.InputChanged:Connect(function(input)
		local held = dragging
		if held == nil then
			return
		end
		local mouse = held.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if mouse or input == held then
			drag(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local held = dragging
		if held and (input == held or input.UserInputType == held.UserInputType) then
			dragging = nil
		end
	end)
	SettingsStore.Observe(id, render)
end

local function buildToggle(row: Frame, id: string)
	local w, h = 210, 76
	local button =
		kit.gloss(row, "ToggleButton", "Green", BOX_W - PAD * 2 - w - 24, (ROW_H - h) / 2, w, h, 30, nil, false)
	local function render()
		local on = SettingsStore.IsOn(id)
		DesignKit.setGloss(button, if on then "Green" else "Grey")
		button.Text = Text.Get(if on then "UI.Settings.On" else "UI.Settings.Off")
	end
	table.insert(renders, render)
	button.Activated:Connect(function()
		SettingsStore.Set(id, not SettingsStore.IsOn(id))
	end)
	SettingsStore.Observe(id, render)
end

local function buildRow(box: Frame, index: number, item: Types.PlayerSettingItem)
	local row = kit.slate(box, item.Id, PAD, PAD + (index - 1) * ROW_STEP, BOX_W - PAD * 2, ROW_H, 24)
	row.BackgroundColor3 = DesignKit.WELL
	row.BackgroundTransparency = 0.25
	local width = BOX_W - PAD * 2 - (if item.Kind == "Volume" then CONTROL_W else 210) - 72
	local name = kit.text(row, "NameLabel", 28, 40, 32, { Align = "Left", Width = width, Phone = 38 })
	local hint = kit.text(row, "HintLabel", 28, 87, 21, {
		Align = "Left",
		Width = width,
		Clean = true,
		Color = DesignKit.LILAC,
		Phone = 31,
	})
	UiBuild.setText(name, `UI.Settings.{item.Id}.Name`)
	UiBuild.setText(hint, `UI.Settings.{item.Id}.Hint`)
	if item.Kind == "Volume" then
		buildSlider(row, item.Id)
	else
		buildToggle(row, item.Id)
	end
end

local function build(screen: ScreenGui)
	lobbyButton = LobbyMenu.button(screen, "Settings")
	runButton = LobbyMenu.runSettings(screen)
	view = kit.screen(screen, "SettingsFrame")
	UiBuild.setText(view.Title, "UI.Settings.Title")
	local items = Config.Settings.Items
	local height = PAD * 2 + (#items - 1) * ROW_STEP + ROW_H
	-- Run'da pencere HUD'un üstünde açılır: kutu neredeyse opak, arkadaki sayılar yazılara karışmasın.
	local box = kit.slate(view.Panel, "BoxFrame", BOX_X, BOX_Y, BOX_W, height, 36)
	box.BackgroundTransparency = 0.08
	for index, item in items do
		buildRow(box, index, item)
	end
	local reset = kit.gloss(
		view.Panel,
		"ResetButton",
		"Indigo",
		BOX_X + BOX_W - 330,
		BOX_Y + height + 24,
		330,
		72,
		26,
		nil,
		false
	)
	UiBuild.setText(reset, "UI.Settings.Reset")
	reset.Activated:Connect(SettingsStore.Reset)
	kit.follow(screen)
end

-- Süren boss sinematiğinin bitmesine kalan süre (sn). Sunucu niteliği sinematik bitince silmez; bitiş, içindeki
-- başlangıç ve süreden bulunur ("tür:boss:uid:x:y:z:başlangıç:süre:sıra", SwarmService).
local function cinematicLeft(): number
	local value = ReplicatedStorage:GetAttribute("BossCinematic")
	if type(value) ~= "string" then
		return 0
	end
	local startText, durationText = string.match(value, ":([%d%.]+):([%d%.]+):%d+$")
	local start, duration = tonumber(startText), tonumber(durationText)
	return if start and duration then math.max(start + duration - workspace:GetServerTimeNow(), 0) else 0
end

-- Run'da kart seçimi, düşme / sonuç ekranı ve boss sinematiği varken düğme görünmez, açık pencere kapanır.
local function update()
	local run = inRun()
	local cinematic = cinematicLeft()
	local busy = run
		and (
			localPlayer:GetAttribute("CardPickOpen") == true
			or localPlayer:GetAttribute("RunOverlay") ~= nil
			or cinematic > 0
		)
	if busy then
		view.Root.Visible = false
	end
	lobbyButton.Visible = not run
	runButton.Visible = run and not busy
	if cinematic > 0 then
		task.delay(cinematic + 0.1, update)
	end
end

-- Gölgeler ve ekran efektleri. Sunucu (SkyService) bunların gücünü yazar, açık/kapalı oluşuna dokunmaz.
local originalEffects: { [PostEffect]: boolean } = {}
local originalShadows = Lighting.GlobalShadows

local function applyEffect(object: Instance, on: boolean)
	if object:IsA("BloomEffect") or object:IsA("SunRaysEffect") then
		if originalEffects[object] == nil then
			originalEffects[object] = object.Enabled
		end
		object.Enabled = on and originalEffects[object]
	end
end

local function applyLight()
	local on = SettingsStore.IsOn("LightEffects")
	Lighting.GlobalShadows = on and originalShadows
	for _, object in Lighting:GetChildren() do
		applyEffect(object, on)
	end
end

-- Test için: ekranın görünen hali.
function SettingsController.GetState(_self: typeof(SettingsController)): { [string]: any }
	local values = {}
	for _, item in Config.Settings.Items do
		values[item.Id] = SettingsStore.Get(item.Id)
	end
	return {
		Open = view.Root.Visible,
		LobbyButton = lobbyButton.Visible,
		RunButton = runButton.Visible,
		Values = values,
	}
end

function SettingsController:Init()
	gui = UiBuild.screen("SettingsGui", {}, build)
	-- Lobide diğer pencereler gibi tek başına açılır. Run'da HUD'u gizlemez: onu run ekranları kendileri açıp kapatır.
	FullScreen.Bind(gui, view.Root, function()
		return not inRun()
	end)
	view.Root:GetPropertyChangedSignal("Visible"):Connect(function()
		gui.DisplayOrder = if view.Root.Visible and inRun() then RUN_ORDER else 0
	end)
	for _, button in { lobbyButton, runButton } do
		UiBuild.setText(button, "UI.Settings.Title")
		button.Activated:Connect(function()
			view.Root.Visible = true
		end)
	end
	view.Close.Activated:Connect(function()
		view.Root.Visible = false
	end)
	Text.OnChanged(function()
		for _, render in renders do
			render()
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		view.Root.Visible = false
		update()
	end)
	ReplicatedStorage:GetAttributeChangedSignal("BossCinematic"):Connect(update)
	localPlayer:GetAttributeChangedSignal("CardPickOpen"):Connect(update)
	localPlayer:GetAttributeChangedSignal("RunOverlay"):Connect(update)
	update()
	SettingsStore.Observe("LightEffects", applyLight)
	Lighting.ChildAdded:Connect(function(object)
		applyEffect(object, SettingsStore.IsOn("LightEffects"))
	end)
end

function SettingsController:Start() end

return SettingsController
