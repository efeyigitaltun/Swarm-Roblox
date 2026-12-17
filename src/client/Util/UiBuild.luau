--!strict
-- UI kurma ve bağlama yardımcıları. Sadece kurulumda çağrılır; her karede UI yaratılmaz.
--
-- Bağlama (F2-9): her ekranın bir adı (ScreenGui adı, ör. "HudGui") ve bir sözleşmesi (Spec) vardır:
-- kodun okuduğu/yazdığı parçaların adı -> sınıfı. Kişi 3'ün tasarımı `assets/UI/<ScreenGui adı>`
-- (ReplicatedStorage.Assets.UI) altında durur. Ekran kurulurken:
--   * şablon varsa ve sözleşmedeki her parça içindeyse şablonun kopyası kullanılır;
--   * yoksa (ya da bir parça eksikse, konsola "[UI] ..." uyarısı düşer) kodla kurulan yer tutucu.
-- Kod parçaları sadece adla bulur; yerleşim, boyut, renk, görsel tamamen tasarımcınındır.
-- Sözleşme listesi ve kurallar: docs/UI-sozlesmesi.md
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)

-- Parça yolu -> sınıf (IsA ile). Yol "/" ile ayrılır: "Member1Frame/NameLabel" = Member1Frame'in
-- altındaki NameLabel. Her adım altındaki tüm derinlikte aranır, ara çerçeveler serbesttir.
export type Spec = { [string]: string }

local UiBuild = {}

UiBuild.PANEL = Color3.fromRGB(25, 25, 35)
UiBuild.BUTTON = Color3.fromRGB(60, 60, 85)
UiBuild.ACCENT = Color3.fromRGB(110, 80, 230)

-- Yer tutucu ekranlar bu yükseklik (piksel) için tasarlandı; daha kısa ekranda (telefon) küçülür.
local DESIGN_HEIGHT = 720
local MIN_SCALE = 0.5

-- "100 gold, 1 Rare chest"
function UiBuild.rewardText(reward: Types.DailyReward): string
	local parts = {}
	if reward.Gold then
		table.insert(parts, Text.Format("UI.Daily.Reward.Gold", reward.Gold))
	end
	if reward.RollTickets then
		table.insert(parts, Text.Format("UI.Daily.Reward.Tickets", reward.RollTickets))
	end
	for chestId, count in reward.Chests or {} do
		local chest = Config.Chests.Types[chestId]
		local rarity = if chest then Text.Get(`Rarity.{chest.Rarity}`) else chestId
		table.insert(parts, Text.Format("UI.Daily.Reward.Chest", count, rarity))
	end
	return table.concat(parts, ", ")
end

function UiBuild.make<T>(className: string, props: { [string]: any }, parent: Instance?): T
	local instance = Instance.new(className :: any)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return (instance :: any) :: T
end

function UiBuild.label(name: string, parent: Instance, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		Name = name,
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
	}
	for key, value in props do
		base[key] = value
	end
	return UiBuild.make("TextLabel", base, parent)
end

function UiBuild.button(name: string, parent: Instance, text: string, props: { [string]: any }): TextButton
	local base: { [string]: any } = {
		Name = name,
		BackgroundColor3 = UiBuild.BUTTON,
		BorderSizePixel = 0,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		Text = text,
		AutoButtonColor = true,
	}
	for key, value in props do
		base[key] = value
	end
	local button = UiBuild.make("TextButton", base, parent) :: TextButton
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 6) }, button)
	return button
end

-- İkonlar (Soul, ekipman, sandık; Config'teki IconAssetId). Henüz yüklenmemiş ikon "rbxassetid://0"dır
-- ve gizli kalır. Şablonda "IconImage" adlı bir ImageLabel varsa ikon oraya konur.
local NO_ICON = "rbxassetid://0"

-- Yer tutucu satıra solda gizli bir ikon yeri ekler. İkon görününce labels yazıları sağa kayar.
function UiBuild.iconSlot(row: GuiObject, size: number, labels: { string })
	UiBuild.make("ImageLabel", {
		Name = "IconImage",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
	}, row)
	for _, name in labels do
		UiBuild.make("UIPadding", { Name = "IconPadding" }, row:FindFirstChild(name))
	end
	row:SetAttribute("IconInset", size)
end

function UiBuild.setIcon(root: Instance, assetId: string?)
	local icon = root:FindFirstChild("IconImage", true)
	if not (icon and icon:IsA("ImageLabel")) then
		return
	end
	local shown = assetId ~= nil and assetId ~= "" and assetId ~= NO_ICON
	icon.Image = if shown then assetId :: string else ""
	icon.Visible = shown
	local inset = root:GetAttribute("IconInset")
	if type(inset) == "number" then
		for _, child in root:GetChildren() do
			local padding = child:FindFirstChild("IconPadding")
			if padding and padding:IsA("UIPadding") then
				padding.PaddingLeft = UDim.new(0, if shown then inset else 0)
			end
		end
	end
end

-- Yola göre parçayı bulur (yoksa nil).
function UiBuild.find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for _, name in string.split(path, "/") do
		current = (current :: Instance):FindFirstChild(name, true)
		if current == nil then
			return nil
		end
	end
	return current
end

-- Sözleşmeye göre bulunan parça (screen doğruladığı için vardır).
function UiBuild.get<T>(root: Instance, path: string): T
	return (UiBuild.find(root, path) :: any) :: T
end

-- Sözleşmede olup root'ta bulunmayan ya da yanlış sınıftaki parçalar.
function UiBuild.missing(root: Instance, spec: Spec): { string }
	local list = {}
	for path, className in spec do
		local found = UiBuild.find(root, path)
		if found == nil or not found:IsA(className) then
			table.insert(list, `{path} ({className})`)
		end
	end
	table.sort(list)
	return list
end

-- Ekranı kurup PlayerGui'ye koyar. İkinci dönüş: Kişi 3'ün şablonu mu kullanıldı.
function UiBuild.screen(
	name: string,
	spec: Spec,
	placeholder: (gui: ScreenGui) -> (),
	props: { [string]: any }?
): (ScreenGui, boolean)
	local playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("UI")
	local template = folder and folder:FindFirstChild(name)
	local gui: ScreenGui? = nil
	if template and template:IsA("ScreenGui") then
		local missing = UiBuild.missing(template, spec)
		if #missing == 0 then
			gui = template:Clone()
		else
			warn(
				`[UI] {name}: şablonda eksik ya da yanlış sınıfta: {table.concat(missing, ", ")}. Yer tutucu kullanılıyor.`
			)
		end
	elseif template then
		warn(`[UI] assets/UI/{name} bir ScreenGui olmalı ({template.ClassName}). Yer tutucu kullanılıyor.`)
	end
	local fromTemplate = gui ~= nil
	if gui then
		UiBuild.capsFonts(gui)
	end
	if gui == nil then
		local built = Instance.new("ScreenGui")
		built.Name = name
		placeholder(built)
		local missing = UiBuild.missing(built, spec)
		assert(#missing == 0, `[UI] {name} yer tutucusu sözleşmeye uymuyor: {table.concat(missing, ", ")}`)
		gui = built
	end
	local screen = gui :: ScreenGui
	screen.ResetOnSpawn = false
	for key, value in props or {} do
		(screen :: any)[key] = value
	end
	screen.Parent = playerGui
	return screen, fromTemplate
end

-- Sadece büyük harf çizen yazı tipleri (ör. Bangers) küçük "i"yi noktalı büyük harf (İ) olarak çizer:
-- "Training" -> "TRAİNİNG". Bu yazı tipindeki metinler önceden dile göre büyük harfe çevrilir
-- (Text.Upper: İngilizcede "i" -> "I", Türkçede "i" -> "İ"). Sadece metin değişince çalışır.
local CAPS_FONTS = { "Bangers" }

local function isCapsFont(object: TextLabel | TextButton): boolean
	local family = object.FontFace.Family
	for _, name in CAPS_FONTS do
		if string.find(family, name, 1, true) then
			return true
		end
	end
	return false
end

function UiBuild.capsFonts(root: Instance)
	for _, object in root:GetDescendants() do
		if (object:IsA("TextLabel") or object:IsA("TextButton")) and isCapsFont(object) then
			local target = object :: TextLabel
			local function upper()
				local text = Text.Upper(target.Text)
				if text ~= target.Text then
					target.Text = text
				end
			end
			target:GetPropertyChangedSignal("Text"):Connect(upper)
			upper()
		end
	end
end

-- Sabit metinler: yol -> Strings anahtarı. Metin her zaman Strings'ten gelir (şablondaki yazı
-- sadece tasarım içindir). Parça yoksa ya da metin taşımıyorsa (ImageButton) atlanır.
-- Anahtar parçada "TextKey" niteliği olarak da durur; dil değişince bu metinler kendiliğinden
-- yeniden yazılır (değişken metinleri controller'lar Text.OnChanged ile yeniden çizer).
-- (Zayıf tablo değil: Roblox'ta Instance anahtarlı zayıf tablo girdileri Instance yaşarken de
-- düşebilir; silinen parça Destroying ile çıkarılır.)
local keyed: { [Instance]: string } = {}

function UiBuild.setText(target: Instance, key: string)
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		if keyed[target] == nil then
			target.Destroying:Once(function()
				keyed[target] = nil
			end)
		end
		keyed[target] = key
		target:SetAttribute("TextKey", key);
		(target :: any).Text = Text.Get(key)
	end
end

function UiBuild.setTexts(root: Instance, texts: { [string]: string })
	for path, key in texts do
		local target = UiBuild.find(root, path)
		if target then
			UiBuild.setText(target, key)
		end
	end
end

Text.OnChanged(function()
	for target, key in keyed do
		if target.Parent then
			(target :: any).Text = Text.Get(key)
		end
	end
end)

-- Ekran boyutu değişince (ve hemen bir kez) çağrılır. Argüman: telefon gibi kısa ekran mı.
local PHONE_MAX_HEIGHT = 500

function UiBuild.onViewport(callback: (isPhone: boolean, viewport: Vector2) -> ())
	local camera = workspace.CurrentCamera
	local function update()
		local viewport = camera.ViewportSize
		callback(viewport.Y <= PHONE_MAX_HEIGHT, viewport)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end

-- Lobi menüsü (yer tutucu düğmeler): sağda sırayla. PC'de tek sütun; telefonda Roblox üst çubuğunun
-- altından başlayan iki sütun, zıplama tuşunun üstünde kalır. index 0 = altın göstergesi.
function UiBuild.menuSlot(object: GuiObject, index: number)
	UiBuild.onViewport(function(isPhone)
		object.AnchorPoint = Vector2.new(1, 0)
		if isPhone then
			local column, row = index % 2, index // 2
			object.Position = UDim2.new(1, -6 - column * 112, 0, 6 + row * 30)
			object.Size = UDim2.fromOffset(108, 26)
		else
			object.Position = UDim2.new(1, -8, 0.3, index * 34)
			object.Size = UDim2.fromOffset(130, 30)
		end
	end)
end

-- Yer tutucu çerçeveyi kısa ekranlarda (telefon) küçültür. Kişi 3'ün şablonlarına uygulanmaz;
-- onların ölçeklemesi tasarımın kendisindedir.
function UiBuild.fitHeight(frame: GuiObject)
	local scale = UiBuild.make("UIScale", { Name = "FitScale" }, frame) :: UIScale
	local function update()
		local camera = workspace.CurrentCamera
		local height = if camera then camera.ViewportSize.Y else DESIGN_HEIGHT
		scale.Scale = math.clamp(height / DESIGN_HEIGHT, MIN_SCALE, 1)
	end
	update()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
end

-- Ortadaki büyük panel (yer tutucu): ekrana sığacak en büyük ölçek (en fazla 1, en az MIN_SCALE).
-- Telefonda yazılar okunur kalsın diye sabit tasarım yüksekliği yerine panelin kendi boyutu
-- kullanılır. Panel açıkken ekranı diğer lobi düğmelerinin üstüne çıkar.
local PANEL_MARGIN = 12

function UiBuild.fitPanel(panel: GuiObject)
	local scale = UiBuild.make("UIScale", { Name = "FitScale" }, panel) :: UIScale
	local screen = panel:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui
	-- ScreenGui'nin kullanılabilir alanı (Roblox üst çubuğu düşülmüş).
	local function update()
		local area = screen.AbsoluteSize
		if area.Y <= 0 then
			return
		end
		local width = panel.Size.X.Offset + panel.Size.X.Scale * area.X
		local height = panel.Size.Y.Offset + panel.Size.Y.Scale * area.Y
		local fit = math.min(
			(area.X - PANEL_MARGIN * 2) / math.max(width, 1),
			(area.Y - PANEL_MARGIN * 2) / math.max(height, 1)
		)
		scale.Scale = math.clamp(fit, MIN_SCALE, 1)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		screen.DisplayOrder = if panel.Visible then 2 else 0
		update()
	end)
end

-- İsteğe bağlı ölçek/yerleşim (Kişi 3 şablonu): RootFrame > UIScale tasarımı ekran yüksekliğine
-- ölçekler (ScreenGui "DesignHeight" niteliği). Kısa ekranda ("PhoneMaxHeight" altı) parçaların
-- Phone* nitelikleri (PhonePosition, PhoneSize, PhoneAnchorPoint, PhoneTextSize, PhoneVisible)
-- uygulanır ve ölçek "PhoneDesignHeight"a göre hesaplanır. Sadece ekran boyutu değişince çalışır.
local PHONE_PROPS = {
	PhonePosition = "Position",
	PhoneSize = "Size",
	PhoneAnchorPoint = "AnchorPoint",
	PhoneTextSize = "TextSize",
	PhoneVisible = "Visible",
}

function UiBuild.bindLayout(gui: ScreenGui)
	local root = gui:FindFirstChild("RootFrame")
	local scaler = root and root:FindFirstChildOfClass("UIScale")
	local designHeight = gui:GetAttribute("DesignHeight")
	if not (root and root:IsA("GuiObject") and scaler and typeof(designHeight) == "number") then
		return
	end
	local phoneHeight = gui:GetAttribute("PhoneDesignHeight")
	local phoneMax = gui:GetAttribute("PhoneMaxHeight")

	-- Phone* niteliği olan her parçanın PC değerleri bir kez saklanır.
	local entries: { { object: Instance, pc: { [string]: any }, phone: { [string]: any } } } = {}
	for _, object in root:GetDescendants() do
		local pc, phone = {}, {}
		local found = false
		for attribute, property in PHONE_PROPS do
			local value = object:GetAttribute(attribute)
			if value ~= nil then
				pc[property] = (object :: any)[property]
				phone[property] = value
				found = true
			end
		end
		if found then
			table.insert(entries, { object = object, pc = pc, phone = phone })
		end
	end

	local camera = workspace.CurrentCamera
	local lastPhone: boolean? = nil
	local function apply()
		local viewport = camera.ViewportSize
		local isPhone = typeof(phoneHeight) == "number" and typeof(phoneMax) == "number" and viewport.Y <= phoneMax
		local scale = viewport.Y / (if isPhone then phoneHeight else designHeight)
		scaler.Scale = scale
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
		if isPhone ~= lastPhone then
			lastPhone = isPhone
			for _, entry in entries do
				for property, value in (if isPhone then entry.phone else entry.pc) do
					(entry.object :: any)[property] = value
				end
			end
		end
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
	apply()
end

return UiBuild
