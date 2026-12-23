--!strict
-- Figma tasarımlarını koddan kurma yardımcıları (Soul ekranı, lobi menüsü, parti paneli, envanter).
-- Her grup tasarım pikselinde (PC 1920x1080) bir kez kurulur; ekran değişince UIScale ile PC ya da telefon (844x390)
-- yerine taşınır. "Left" gruplar sol kenara, "Right" gruplar sağ kenara, "Center" gruplar ortaya tutunur. Yeri nil olan
-- grup o ekranda gizlenir. Görsel ID'leri Config/UiImages'ta; boş ID'li parça düz renkle çizilir.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local IMAGES = require(ReplicatedStorage.Shared.Config.UiImages)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make

local PC = Vector2.new(1920, 1080)
local PHONE = Vector2.new(844, 390)
local PHONE_MAX_HEIGHT = 500
local LINE = 1.22 -- Montserrat satır yüksekliği / yazı boyu
local STROKE = 0.13 -- yazı kenarı / yazı boyu
local INK = Color3.fromRGB(18, 10, 44)
local FALLBACK = Color3.fromRGB(58, 40, 120) -- görseli henüz yüklenmemiş parça
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HOVER_SCALE, PRESS_SCALE = 1.04, 0.96

export type Side = "Left" | "Center" | "Right"
export type Place = { X: number, Y: number, Scale: number }
type Group = { Frame: Frame, Scale: UIScale, Side: Side, Pc: Place?, Phone: Place? }
export type TextOptions = {
	Color: Color3?,
	Ink: Color3?,
	Align: ("Left" | "Right")?,
	Width: number?,
	Phone: number?, -- telefonda yazı boyu
	Plain: boolean?, -- kenarsız, ince
}
export type Layout = { IsPhone: boolean, Fit: number, Area: Vector2 }

local DesignKit = {}
DesignKit.INK, DesignKit.HEAVY, DesignKit.BOLD, DesignKit.LINE = INK, HEAVY, BOLD, LINE
DesignKit.YELLOW = Color3.fromRGB(255, 226, 122)
DesignKit.CREAM = Color3.fromRGB(255, 233, 160)
DesignKit.LILAC = Color3.fromRGB(201, 185, 255)

-- 241176 -> "241,176"
function DesignKit.number(value: number): string
	local digits = string.format("%d", math.max(value, 0))
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

function DesignKit.at(x: number, y: number, scale: number): Place
	return { X = x, Y = y, Scale = scale }
end

function DesignKit.frame(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	return make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
	}, parent)
end

function DesignKit.setImage(target: ImageLabel | ImageButton, key: string)
	local id = IMAGES[key] or ""
	target.Image = id
	target.BackgroundTransparency = if id == "" and not string.find(key, "_fx_") then 0.25 else 1
end

function DesignKit.image(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = make("ImageLabel", {
		Name = key,
		BackgroundColor3 = FALLBACK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h or w),
	}, parent) :: ImageLabel
	DesignKit.setImage(object, key)
	return object
end

function DesignKit.icon(parent: Instance, x: number, y: number, size: number): ImageLabel
	return make("ImageLabel", {
		Name = "IconImage",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		ScaleType = Enum.ScaleType.Fit,
	}, parent)
end

-- Her boyda kullanılabilen altın çerçeveli panel (köşeler bozulmaz, desen esner).
function DesignKit.panel(parent: Instance, x: number, y: number, w: number, h: number): ImageLabel
	local object = DesignKit.image(parent, "ui_inv_list_panel", x, y, w, h)
	object.ScaleType = Enum.ScaleType.Slice
	object.SliceCenter = Rect.new(48, 48, 592, 976) -- görsel Roblox'ta 640x1024
	object.SliceScale = 0.78
	object.Active = true -- arkadaki oyuna tıklanmasın
	return object
end

-- Görünmez dokunma alanı: grubun tamamı düğme olur.
function DesignKit.hit(parent: Instance, name: string): TextButton
	return make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	}, parent)
end

-- Üzerine gelince hafif büyür, basınca küçülür. Düğmenin AnchorPoint'i ortada olmalı.
function DesignKit.hover(button: GuiButton)
	local scale = make("UIScale", { Name = "HoverScale" }, button) :: UIScale
	local function to(value: number)
		TweenService:Create(scale, HOVER, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		to(HOVER_SCALE)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			to(PRESS_SCALE)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			to(HOVER_SCALE)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			to(1)
		end
	end)
end

export type Kit = {
	group: (root: Instance, name: string, side: Side, w: number, h: number, pc: Place?, phone: Place?) -> Frame,
	text: (parent: Instance, name: string, x: number, y: number, size: number, options: TextOptions?) -> TextLabel,
	stroke: (label: TextLabel, size: number, color: Color3?) -> (),
	button: (
		parent: Instance,
		name: string,
		key: string,
		x: number,
		y: number,
		w: number,
		h: number,
		pad: number? -- görselin dışına taşan dokunma payı (telefonda küçük kalan düğmeler)
	) -> TextButton,
	mirror: (button: TextButton, label: TextLabel) -> (),
	layout: (screen: ScreenGui) -> Layout?,
	follow: (screen: ScreenGui, callback: ((Layout) -> ())?) -> (),
}

-- Bir ekranın grupları ve yazıları. Her ScreenGui kendi kit'ini kullanır.
function DesignKit.new(): Kit
	local groups: { Group } = {}
	local texts: { { Label: TextLabel, Size: number, Phone: number } } = {}
	local strokes: { { Stroke: UIStroke, Size: number, Group: Group? } } = {}
	local fit = 1

	local function groupOf(object: Instance): Group?
		for _, group in groups do
			if object:IsDescendantOf(group.Frame) then
				return group
			end
		end
		return nil
	end

	-- UIScale yazı kenarını küçültmez: kalınlık grubun ölçeğine göre yazılır.
	local function thickness(size: number, group: Group?): number
		return math.max(size * STROKE * (if group then group.Scale.Scale else fit), 1)
	end

	local kit = {}

	function kit.stroke(label: TextLabel, size: number, color: Color3?)
		local owner = groupOf(label)
		local stroke = make("UIStroke", {
			Color = color or INK,
			LineJoinMode = Enum.LineJoinMode.Round,
			Thickness = thickness(size, owner),
		}, label) :: UIStroke
		table.insert(strokes, { Stroke = stroke, Size = size, Group = owner })
	end

	-- x: hizaya göre sol, orta ya da sağ; y: satırın ortası. Yazı satıra ve Width'e sığacak kadar küçülür.
	function kit.text(
		parent: Instance,
		name: string,
		x: number,
		y: number,
		size: number,
		options: TextOptions?
	): TextLabel
		local o: TextOptions = options or {}
		local align = o.Align
		local object = make("TextLabel", {
			Name = name,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(if align == "Left" then 0 elseif align == "Right" then 1 else 0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(o.Width or 400, size * LINE),
			TextXAlignment = if align == "Left"
				then Enum.TextXAlignment.Left
				elseif align == "Right" then Enum.TextXAlignment.Right
				else Enum.TextXAlignment.Center,
			FontFace = if o.Plain then BOLD else HEAVY,
			TextColor3 = o.Color or Color3.new(1, 1, 1),
			TextScaled = true,
			Text = "",
			ZIndex = 3,
		}, parent) :: TextLabel
		table.insert(texts, { Label = object, Size = size, Phone = o.Phone or size })
		if not o.Plain then
			kit.stroke(object, size, o.Ink)
		end
		return object
	end

	-- Düğmenin kendi yazısı görünmez; tasarımdaki kenarlı yazı onu izler (kod düğmenin Text'ini yazar).
	function kit.mirror(button: TextButton, label: TextLabel)
		button.TextTransparency = 1
		label.Text = button.Text
		button:GetPropertyChangedSignal("Text"):Connect(function()
			label.Text = button.Text
		end)
	end

	function kit.button(
		parent: Instance,
		name: string,
		key: string,
		x: number,
		y: number,
		w: number,
		h: number,
		pad: number?
	): TextButton
		local extra = pad or 0
		local object = make("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x + w / 2, y + h / 2),
			Size = UDim2.fromOffset(w + extra * 2, h + extra * 2),
			Text = "",
			TextTransparency = 1,
		}, parent) :: TextButton
		if extra > 0 then
			-- İçerik görselin sol üst köşesinden ölçülmeye devam etsin.
			make("UIPadding", {
				PaddingTop = UDim.new(0, extra),
				PaddingBottom = UDim.new(0, extra),
				PaddingLeft = UDim.new(0, extra),
				PaddingRight = UDim.new(0, extra),
			}, object)
		end
		DesignKit.image(object, key, 0, 0, w, h).Name = "Card"
		DesignKit.hover(object)
		return object
	end

	function kit.group(root: Instance, name: string, side: Side, w: number, h: number, pc: Place?, phone: Place?): Frame
		local object = DesignKit.frame(root, name, 0, 0, w, h)
		local scale = make("UIScale", {}, object) :: UIScale
		table.insert(groups, { Frame = object, Scale = scale, Side = side, Pc = pc, Phone = phone })
		return object
	end

	-- Ekran boyutu değişince çağrılır. nil: ekranın boyu henüz belli değil.
	function kit.layout(screen: ScreenGui): Layout?
		-- Üst çubuk payı olan ekranda tasarımın y'si gerçek ekranın tepesinden sayılır.
		local inset = if screen.IgnoreGuiInset then 0 else GuiService:GetGuiInset().Y
		local area = screen.AbsoluteSize + Vector2.new(0, inset)
		if screen.AbsoluteSize.X <= 0 or screen.AbsoluteSize.Y <= 0 then
			return nil
		end
		local isPhone = area.Y <= PHONE_MAX_HEIGHT
		local base = if isPhone then PHONE else PC
		fit = math.min(area.X / base.X, area.Y / base.Y)
		local top = (area.Y - base.Y * fit) / 2 - inset
		for _, item in groups do
			local place = if isPhone then item.Phone else item.Pc
			item.Frame.Visible = place ~= nil
			if place == nil then
				continue
			end
			local x = if item.Side == "Left"
				then place.X * fit
				elseif item.Side == "Right" then area.X - (base.X - place.X) * fit
				else area.X / 2 + (place.X - base.X / 2) * fit
			-- Telefonda sol üstte Roblox'un kendi düğmeleri var: sekmeler onların sağından başlar.
			if isPhone and item.Frame.Name == "TabsFrame" then
				x = math.max(x, GuiService.TopbarInset.Min.X + 6)
			end
			item.Scale.Scale = place.Scale * fit
			item.Frame.Position = UDim2.fromOffset(math.round(x), math.round(top + place.Y * fit))
		end
		for _, item in texts do
			local size = if isPhone then item.Phone else item.Size
			item.Label.Size = UDim2.new(item.Label.Size.X, UDim.new(0, size * LINE))
		end
		for _, item in strokes do
			item.Stroke.Thickness = thickness(item.Size, item.Group)
		end
		return { IsPhone = isPhone, Fit = fit, Area = area }
	end

	-- Ekran boyutu değiştikçe (ve ekran PlayerGui'ye konunca) yerleştirir.
	function kit.follow(screen: ScreenGui, callback: ((Layout) -> ())?)
		local function update()
			local result = kit.layout(screen)
			if result and callback then
				callback(result)
			end
		end
		screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
		screen.AncestryChanged:Connect(function()
			task.defer(update)
		end)
		update()
	end

	return kit
end

return DesignKit
