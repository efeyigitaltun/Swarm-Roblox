--!strict
-- Soul açıklama kartı: ad, nadirlik, pasif, Q ve ulti. Metinler Localization (`<DescriptionKey>.Passive / .Skill /
-- .Ultimate`), bekleme süreleri Config'ten. Tek kart vardır, her ekran onu kullanır.
--   * PC: fare üzerine gelince açılır, çekilince kapanır.
--   * Telefon: "i" düğmesine (InfoButton) dokununca açık kalır, başka yere dokununca kapanır. Yetenek düğmelerinde
--     basılı tutunca açılır, bırakınca kapanır.
-- Sözleşme (docs/UI-sozlesmesi.md): SoulInfoGui > InfoFrame > NameLabel, RarityLabel, PassiveTitleLabel,
-- PassiveTextLabel, SkillTitleLabel, SkillTextLabel, UltimateTitleLabel, UltimateTextLabel
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	InfoFrame = "GuiObject",
	["InfoFrame/NameLabel"] = "TextLabel",
	["InfoFrame/RarityLabel"] = "TextLabel",
	["InfoFrame/PassiveTitleLabel"] = "TextLabel",
	["InfoFrame/PassiveTextLabel"] = "TextLabel",
	["InfoFrame/SkillTitleLabel"] = "TextLabel",
	["InfoFrame/SkillTextLabel"] = "TextLabel",
	["InfoFrame/UltimateTitleLabel"] = "TextLabel",
	["InfoFrame/UltimateTextLabel"] = "TextLabel",
}

local PC_WIDTH = 340
local PHONE_WIDTH = 440 -- kısa ekrana sığsın diye geniş ve alçak
local MARGIN = 8 -- kart ile satır ve ekran kenarı arası (piksel)
local WATCH_INTERVAL = 0.1 -- sn; kart açıkken bağlı olduğu parça hâlâ görünüyor mu
local TAP_GRACE = 0.1 -- sn; uzun basma bitince gelen dokunma yeteneği atmasın
local TITLE_COLOR = Color3.fromRGB(255, 215, 90)
local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local HEAVY, MEDIUM = Font.new(FAMILY, Enum.FontWeight.Heavy), Font.new(FAMILY, Enum.FontWeight.SemiBold)

type GetSoul = () -> string?

local SoulInfo = {}

local gui: ScreenGui? = nil
local card: GuiObject
local anchor: GuiObject? = nil -- kartın açıldığı parça
local anchorSoul: GetSoul? = nil
local shownSoul: string? = nil
local watching = false -- izleme döngüsü çalışıyor mu (en fazla bir tane)
local pinned = false -- dokunarak açıldı: başka yere dokunana kadar kalır
local dismissed: GuiObject? = nil -- bu dokunuşla kapanan kartın parçası ("i"ye yeniden basınca açılmasın)

local function placeholder(screen: ScreenGui)
	local panel = make("Frame", {
		Name = "InfoFrame",
		Size = UDim2.fromOffset(PC_WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = DesignKit.SLATE,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, panel)
	make("UIStroke", { Name = "RarityStroke", Thickness = 3 }, panel)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 18),
		PaddingRight = UDim.new(0, 18),
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 16),
	}, panel)
	local function line(name: string, order: number, props: { [string]: any }, font: Font?)
		local base: { [string]: any } = {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextScaled = false,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}
		for key, value in props do
			base[key] = value
		end
		label(name, panel, base).FontFace = font or HEAVY
	end
	line("NameLabel", 1, { TextSize = 23 })
	line("RarityLabel", 2, { TextSize = 14 })
	for index, part in { "Passive", "Skill", "Ultimate" } do
		line(`{part}TitleLabel`, index * 2 + 1, { TextSize = 15, TextColor3 = TITLE_COLOR })
		line(`{part}TextLabel`, index * 2 + 2, { TextSize = 15, TextColor3 = Color3.fromRGB(226, 216, 255) }, MEDIUM)
	end
	UiBuild.onViewport(function(isPhone)
		panel.Size = UDim2.fromOffset(if isPhone then PHONE_WIDTH else PC_WIDTH, 0)
	end)
end

local function setPart(name: string, title: string?, text: string)
	local titleLabel: TextLabel = UiBuild.get(card, `{name}TitleLabel`)
	local textLabel: TextLabel = UiBuild.get(card, `{name}TextLabel`)
	titleLabel.Visible = title ~= nil
	textLabel.Visible = title ~= nil
	titleLabel.Text = title or ""
	textLabel.Text = text
end

local function ultimateTitle(ability: Types.SoulAbility): string
	return if ability.OncePerRun
		then Text.Get("UI.Soul.Info.UltimateOnce")
		else Text.Format("UI.Soul.Info.Ultimate", ability.Cooldown)
end

local function draw(soulId: string)
	local soul = Config.Souls[soulId]
	shownSoul = soulId
	local color = DesignKit.TILE_COLORS[soul.Rarity].Top
	local nameLabel: TextLabel = UiBuild.get(card, "NameLabel")
	nameLabel.Text = Text.Get(soul.DisplayNameKey)
	local rarityLabel: TextLabel = UiBuild.get(card, "RarityLabel")
	rarityLabel.Text = Text.Get(`Rarity.{soul.Rarity}`)
	rarityLabel.TextColor3 = color
	local stroke = card:FindFirstChild("RarityStroke")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Color = color
	end
	local skill, ultimate = soul.Skill, soul.Ultimate
	local passive = Text.Get(`{soul.DescriptionKey}.Passive`)
	-- Seviye bonusu her seviyede aynıdır: 2. seviyeninki gösterilir.
	if soul.Tiers[2] then
		passive ..= "\n" .. Text.Format("UI.Soul.Info.PerLevel", #soul.Tiers, StatText.Format(soul.Tiers[2]))
	end
	setPart("Passive", Text.Get("UI.Soul.Info.Passive"), passive)
	setPart(
		"Skill",
		if skill then Text.Format("UI.Soul.Info.Skill", skill.Cooldown) else nil,
		if skill then Text.Get(`{soul.DescriptionKey}.Skill`) else ""
	)
	setPart(
		"Ultimate",
		if ultimate then ultimateTitle(ultimate) else nil,
		if ultimate then Text.Get(`{soul.DescriptionKey}.Ultimate`) else ""
	)
end

-- Kartı parçanın yanına koyar: küçük parçada (düğme, silah kutusu) önce üstü denenir ki yandakileri örtmesin, geniş
-- satırda önce sağı ve solu. Hiçbiri sığmazsa kart ekranın içinde kalır.
local function place()
	local target, screen = anchor, gui
	if target == nil or screen == nil then
		return
	end
	local area, size = screen.AbsoluteSize, card.AbsoluteSize
	local corner = target.AbsolutePosition - screen.AbsolutePosition
	local far = corner + target.AbsoluteSize
	local x, y = corner.X, corner.Y
	local fitsAbove = corner.Y - MARGIN * 2 - size.Y >= 0
	local fitsRight = far.X + MARGIN * 2 + size.X <= area.X
	local fitsLeft = corner.X - MARGIN * 2 - size.X >= 0
	if fitsAbove and (target.AbsoluteSize.X < size.X or not (fitsRight or fitsLeft)) then
		y = corner.Y - MARGIN - size.Y
	elseif fitsRight then
		x = far.X + MARGIN
	elseif fitsLeft then
		x = corner.X - MARGIN - size.X
	elseif far.Y + MARGIN * 2 + size.Y <= area.Y then
		y = far.Y + MARGIN
	end
	x = math.max(math.min(x, area.X - MARGIN - size.X), MARGIN)
	y = math.max(math.min(y, area.Y - MARGIN - size.Y), MARGIN)
	card.AnchorPoint = Vector2.zero
	card.Position = UDim2.fromOffset(x, y)
end

local function hide()
	anchor, anchorSoul, shownSoul, pinned = nil, nil, nil, false
	card.Visible = false
end

-- Parça ekranda mı: üstündekilerin hepsi açık ve parçanın ortası listenin görünen alanında.
local function isVisible(object: GuiObject): boolean
	local center = object.AbsolutePosition + object.AbsoluteSize / 2
	local current: Instance? = object
	while current do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		elseif current:IsA("ScrollingFrame") then
			local low = current.AbsolutePosition
			local high = low + current.AbsoluteSize
			if center.X < low.X or center.X > high.X or center.Y < low.Y or center.Y > high.Y then
				return false
			end
		elseif current:IsA("ScreenGui") then
			return current.Enabled
		end
		current = current.Parent
	end
	return false
end

local function show(target: GuiObject, getSoul: GetSoul, pin: boolean)
	local soulId = getSoul()
	if soulId == nil or Config.Souls[soulId] == nil then
		return
	end
	anchor, anchorSoul, pinned = target, getSoul, pin
	draw(soulId)
	card.Active = pin -- açık kalan karta dokunmak alttaki düğmeye basmasın
	card.Visible = true
	place()
	if watching then
		return
	end
	watching = true
	-- Panel kapanınca, liste kayınca ya da satıra başka Soul gelince kart da uyar.
	task.spawn(function()
		while anchor do
			local current = if anchorSoul then anchorSoul() else nil
			if current == nil or Config.Souls[current] == nil or not isVisible(anchor) then
				hide()
				break
			end
			if current ~= shownSoul then
				draw(current)
			end
			place()
			task.wait(WATCH_INTERVAL)
		end
		watching = false
	end)
end

local function setup()
	if gui then
		return
	end
	local screen = UiBuild.screen("SoulInfoGui", SPEC, placeholder, { DisplayOrder = 20 })
	gui = screen
	card = UiBuild.get(screen, "InfoFrame")
	card.Visible = false
	-- Yükseklik metne göre bir kare sonra belli olur.
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	UserInputService.InputBegan:Connect(function(input)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		dismissed = nil
		if pinned then
			dismissed = anchor
			hide()
		end
	end)
	Text.OnChanged(function()
		if shownSoul then
			draw(shownSoul)
		end
	end)
end

local function bindHover(target: GuiObject, getSoul: GetSoul)
	target.MouseEnter:Connect(function()
		-- Dokunma da MouseEnter gönderir; telefonda kart "i" ya da uzun basma ile açılır.
		if not pinned and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
			show(target, getSoul, false)
		end
	end)
	target.MouseLeave:Connect(function()
		if anchor == target and not pinned then
			hide()
		end
	end)
end

-- Liste satırı: üzerine gelince ve "i" düğmesiyle açılır. Satırda InfoButton yoksa props ile yer tutucu çizilir.
function SoulInfo.BindRow(row: GuiObject, getSoul: GetSoul, props: { [string]: any }): GuiButton
	setup()
	bindHover(row, getSoul)
	local found = row:FindFirstChild("InfoButton", true)
	local info: GuiButton
	if found and found:IsA("GuiButton") then
		info = found
	else
		info = button("InfoButton", row, "i", {
			BackgroundColor3 = Color3.new(1, 1, 1),
			TextColor3 = DesignKit.INK,
			ZIndex = 5,
		})
		info.FontFace = HEAVY
		local corner = info:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
		for key, value in props do
			(info :: any)[key] = value
		end
	end
	info.Activated:Connect(function()
		if dismissed == row then
			dismissed = nil
		else
			show(row, getSoul, true)
		end
	end)
	return info
end

-- Yetenek düğmesi: üzerine gelince ve basılı tutunca açılır. Dönen fonksiyon true iken dokunma yeteneği atmamalı.
function SoulInfo.BindAbility(target: GuiObject, getSoul: GetSoul): () -> boolean
	setup()
	bindHover(target, getSoul)
	local holding = false
	local releasedAt = 0
	target.TouchLongPress:Connect(function(_positions, inputState)
		if inputState == Enum.UserInputState.Begin then
			holding = true
			show(target, getSoul, false)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			holding = false
			releasedAt = os.clock()
			if anchor == target then
				hide()
			end
		end
	end)
	return function()
		return holding or os.clock() - releasedAt < TAP_GRACE
	end
end

return SoulInfo
