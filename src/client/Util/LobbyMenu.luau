--!strict
-- Lobinin sağ menüsü (Figma "Lobi v7"): dört büyük düğme (Soul, Envanter, Pasif Ağaç, Mağaza) ve üstte üç küçük
-- düğme (Ayarlar, Günlük, Başarımlar). Her düğme kendi ekranının ScreenGui'sinde durur, yerini bu modül verir.
-- Controller düğmenin Text'ini yazar (büyüklerde görünür); küçüklerde "Ready" niteliği kırmızı ünlemi açar.
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local at = DesignKit.at

type Entry = { Card: string, Icon: string, Order: number, Ink: Color3? }

local BIG: { [string]: Entry } = {
	Soul = { Card = "ui_lobby_big_summon", Icon = "ui_i_soul", Order = 0, Ink = Color3.fromRGB(8, 26, 74) },
	Inventory = { Card = "ui_lobby_big_inventory", Icon = "ui_i_bag", Order = 1, Ink = Color3.fromRGB(63, 24, 2) },
	Tree = { Card = "ui_lobby_big_tree", Icon = "ui_lobby_icon_tree", Order = 2, Ink = Color3.fromRGB(4, 44, 22) },
	Shop = { Card = "ui_lobby_big_shop", Icon = "ui_lobby_icon_shop", Order = 3, Ink = Color3.fromRGB(66, 4, 40) },
}
local SMALL: { [string]: Entry } = {
	Settings = { Card = "", Icon = "", Order = -1 }, -- settingsButton çizer
	Daily = { Card = "ui_lobby_small_daily", Icon = "ui_lobby_icon_daily", Order = 0 },
	Achievements = { Card = "ui_lobby_small_achievements", Icon = "ui_lobby_icon_trophy", Order = 1 },
}

local LobbyMenu = {}

-- Ayarlar düğmesi: kartı ve dişlisi görselsiz, koddan çizilir.
local function settingsButton(kit: DesignKit.Kit, holder: Frame): TextButton
	local button = DesignKit.hit(holder, "OpenButton")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.TextTransparency = 1
	kit.tile(button, "Card", "Indigo", 3, 3, 62, 60, 16).Dots.Visible = false
	DesignKit.gear(button, 14, 12, 40)
	DesignKit.hover(button)
	return button
end

local function flatten(button: TextButton)
	-- Bu ekranlarda ZIndex genel sayılır: panel açılınca düğmenin üstünde kalsın diye hepsi 1.
	for _, object in button:GetDescendants() do
		if object:IsA("GuiObject") then
			object.ZIndex = 1
		end
	end
end

function LobbyMenu.button(screen: ScreenGui, id: string): TextButton
	local kit = DesignKit.new()
	local button: TextButton
	local big, small = BIG[id], SMALL[id]
	if big then
		local column, row = big.Order % 2, big.Order // 2
		local holder = kit.group(
			screen,
			"MenuFrame",
			"Right",
			140,
			136,
			at(1750, 196 + big.Order * 152, 1),
			at(674.5 + column * 81.8, 62 + row * 81, 0.546)
		)
		button = kit.button(holder, "OpenButton", big.Card, 0, 0, 140, 136)
		DesignKit.image(button, big.Icon, 20, -6, 100).BackgroundTransparency = 1
		kit.mirror(button, kit.text(button, "TitleLabel", 70, 108, 20, { Width = 112, Ink = big.Ink, Phone = 23 }))
	else
		local holder = kit.group(
			screen,
			"MenuFrame",
			"Right",
			68,
			68,
			at(1748 + small.Order * 76, 104, 1),
			at(744 + small.Order * 46, 12, 0.575)
		)
		if id == "Settings" then
			button = settingsButton(kit, holder)
			flatten(button)
			kit.follow(screen)
			return button
		end
		button = kit.button(holder, "OpenButton", small.Card, 0, 0, 68, 68)
		DesignKit.image(button, small.Icon, 9, 5, 50).BackgroundTransparency = 1
		local badge = DesignKit.image(button, "ui_lobby_badge", 47, -10, 34)
		badge.Visible = false
		kit.text(badge, "Label", 17, 15, 20, { Width = 20 }).Text = "!"
		button:GetAttributeChangedSignal("Ready"):Connect(function()
			badge.Visible = button:GetAttribute("Ready") == true
		end)
	end
	flatten(button)
	kit.follow(screen)
	return button
end

-- Run'daki Ayarlar düğmesi: sağ üstte, toplanan altının solunda.
function LobbyMenu.runSettings(screen: ScreenGui): TextButton
	local kit = DesignKit.new()
	local holder = kit.group(screen, "RunMenuFrame", "Right", 68, 68, at(1590, 16, 0.72), at(676, 4, 0.5))
	local button = settingsButton(kit, holder)
	flatten(button)
	kit.follow(screen)
	return button
end

-- Menüde yeri olmayan ekranın düğmesi (kod yine bulur, oyuncu görmez): Soul'lar listesi ve Silahlar.
function LobbyMenu.hidden(screen: ScreenGui)
	UiBuild.button("OpenButton", screen, "", { Visible = false })
end

return LobbyMenu
