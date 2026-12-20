--!strict
-- Soul roll ekranı (lobide). Oranlar Config/Gacha'dan, Progression/Gacha.Odds ile hesaplanıp
-- gösterilir (toplam %100; CLAUDE.md kural 7). Oyuncu PaidRandomItemsRestricted ise biletle
-- roll düğmeleri gizlenir (sunucu da kabul etmez). Sözleşme (docs/UI-sozlesmesi.md):
--   GachaGui > OpenButton, GachaFrame > TitleLabel, OddsLabel, TicketsLabel, RollTicketButton,
--   RollTicketMultiButton, RollGoldButton, ResultLabel, CloseButton, AutoRollButton
-- AutoRollButton sadece "Otomatik Roll" Game Pass'i olanda görünür (oyuncunun PassAutoRoll niteliği):
-- biletler bitene, ekran kapanana ya da tekrar basılana kadar biletle roll ister.
-- Sunucuya sadece istek gider: (banner, adet, ödeme). Sonuç RollResult ile gelir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	GachaFrame = "GuiObject",
	["GachaFrame/TitleLabel"] = "TextLabel",
	["GachaFrame/OddsLabel"] = "TextLabel",
	["GachaFrame/TicketsLabel"] = "TextLabel",
	["GachaFrame/RollTicketButton"] = "GuiButton",
	["GachaFrame/RollTicketMultiButton"] = "GuiButton",
	["GachaFrame/RollGoldButton"] = "GuiButton",
	["GachaFrame/ResultLabel"] = "TextLabel",
	["GachaFrame/CloseButton"] = "GuiButton",
	["GachaFrame/AutoRollButton"] = "GuiButton",
}
local AUTO_ROLL_INTERVAL = 1.2 -- sn; sunucunun RollRequest hız sınırının altında

local GachaController = {}

local localPlayer = Players.LocalPlayer :: Player
local bannerId = Config.Gacha.DefaultBanner
local banner = Config.Gacha.Banners[bannerId]
local gui: ScreenGui
local frame: GuiObject
local oddsLabel: TextLabel
local ticketsLabel: TextLabel
local resultLabel: TextLabel
local ticketButton: GuiButton
local ticketMultiButton: GuiButton
local goldButton: GuiButton
local autoButton: GuiButton
local autoRolling = false

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {
		BackgroundColor3 = UiBuild.ACCENT,
	})
	UiBuild.menuSlot(menuButton, 1)
	local panel = make("Frame", {
		Name = "GachaFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 470),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 32) })
	label("OddsLabel", panel, {
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(1, -32, 0, 170),
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
	})
	label("TicketsLabel", panel, { Position = UDim2.fromOffset(10, 222), Size = UDim2.new(1, -20, 0, 24) })
	button("RollTicketButton", panel, "", { Position = UDim2.fromOffset(16, 252), Size = UDim2.fromOffset(196, 40) })
	button("RollTicketMultiButton", panel, "", {
		Position = UDim2.new(1, -212, 0, 252),
		Size = UDim2.fromOffset(196, 40),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("RollGoldButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 300),
		Size = UDim2.fromOffset(240, 40),
		BackgroundColor3 = Color3.fromRGB(150, 110, 30),
	})
	label("ResultLabel", panel, {
		Position = UDim2.fromOffset(16, 348),
		Size = UDim2.new(1, -32, 0, 70),
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(255, 220, 120),
	})
	button("AutoRollButton", panel, "", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -10),
		Size = UDim2.fromOffset(130, 34),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function rarityName(rarity: string): string
	return Text.Get(`Rarity.{rarity}`)
end

-- Oran listesi: nadirlik yüzdesi, altında o nadirlikteki her Soul'un yüzdesi, sonra pity kuralları.
local function renderOdds()
	local rarities, perSoul = Gacha.Odds(bannerId)
	local pool = Gacha.Pool()
	local lines = { Text.Get("UI.Gacha.OddsTitle") }
	for _, rarity in Gacha.ORDER do
		local percent = rarities[rarity]
		if percent then
			table.insert(lines, string.format("%s  %%%.2f", rarityName(rarity), percent))
			for _, soulId in pool[rarity] or {} do
				local soul = Config.Souls[soulId]
				table.insert(lines, string.format("    %s  %%%.2f", Text.Get(soul.DisplayNameKey), perSoul[soulId]))
			end
		end
	end
	for _, rule in banner.Pity do
		table.insert(lines, Text.Format("UI.Gacha.Pity", rule.Every, rarityName(rule.Rarity)))
	end
	oddsLabel.Text = table.concat(lines, "\n")
end

local function setText(target: GuiButton, text: string)
	if target:IsA("TextButton") then
		target.Text = text
	end
end

local function tickets(): number
	return tonumber(localPlayer:GetAttribute("RollTickets")) or 0
end

local function setAutoRoll(on: boolean)
	autoRolling = on
	setText(autoButton, Text.Get(if on then "UI.Gacha.AutoRollStop" else "UI.Gacha.AutoRoll"))
	if not on then
		return
	end
	task.spawn(function()
		while autoRolling and frame.Visible and autoButton.Visible and tickets() >= banner.TicketCost do
			local count = if tickets() >= banner.TicketCost * banner.MultiCount then banner.MultiCount else 1
			Remotes.RollRequest:FireServer(bannerId, count, "Ticket")
			task.wait(AUTO_ROLL_INTERVAL)
		end
		if autoRolling then
			setAutoRoll(false)
		end
	end)
end

local function updatePolicy()
	-- Nitelik gelene kadar kısıtlı say (sunucu da öyle sayar).
	local restricted = localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
	ticketButton.Visible = not restricted
	ticketMultiButton.Visible = not restricted
	autoButton.Visible = not restricted and localPlayer:GetAttribute("PassAutoRoll") == true
	if not autoButton.Visible and autoRolling then
		setAutoRoll(false)
	end
	ticketsLabel.Text = if restricted
		then Text.Get("UI.Gacha.Restricted")
		else Text.Format("UI.Gacha.Tickets", localPlayer:GetAttribute("RollTickets") or 0)
end

-- Düğme yazıları (dil değişince de yeniden yazılır).
local function writeButtons()
	setText(autoButton, Text.Get(if autoRolling then "UI.Gacha.AutoRollStop" else "UI.Gacha.AutoRoll"))
	setText(ticketButton, Text.Format("UI.Gacha.RollTicket", banner.TicketCost))
	setText(
		ticketMultiButton,
		Text.Format("UI.Gacha.RollTicketMulti", banner.MultiCount, banner.TicketCost * banner.MultiCount)
	)
	setText(goldButton, Text.Format("UI.Gacha.RollGold", banner.GoldCost or 0))
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		frame.Visible = false
	end
end

-- Dönüş sesi, ardından en iyi Soul'un nadirliğine göre ses (Config/Sounds SoulSounds).
local function playRollSound(soulIds: { string })
	local best: string? = nil
	for _, soulId in soulIds do
		local rarity = Config.Souls[soulId].Rarity
		if best == nil or Gacha.Rank(rarity) > Gacha.Rank(best :: any) then
			best = rarity
		end
	end
	if best == nil then
		return
	end
	Sfx.Play("SoulRoll")
	local reveal = Config.Sounds.SoulSounds[best]
	if reveal then
		task.delay(Config.Sounds.SoulRevealDelay, function()
			Sfx.Stop("SoulRoll")
			Sfx.Play(reveal)
		end)
	end
end

local function showResults(payload: any)
	if type(payload) ~= "table" or type(payload.Results) ~= "table" then
		return
	end
	-- Aynı Soul'ları birleştir: "Karga Ninja (Nadir) +18 parça".
	local order: { string } = {}
	local summary: { [string]: { New: boolean, Shards: number, Rarity: string } } = {}
	for _, result in payload.Results do
		local soulId = result.SoulId
		if type(soulId) == "string" and Config.Souls[soulId] then
			local entry = summary[soulId]
			if entry == nil then
				entry = { New = false, Shards = 0, Rarity = Config.Souls[soulId].Rarity }
				summary[soulId] = entry
				table.insert(order, soulId)
			end
			entry.New = entry.New or result.New == true
			entry.Shards += tonumber(result.Shards) or 0
		end
	end
	local lines = {}
	for _, soulId in order do
		local entry = summary[soulId]
		local name = Text.Get(Config.Souls[soulId].DisplayNameKey)
		if entry.New then
			table.insert(lines, Text.Format("UI.Gacha.ResultNew", name, rarityName(entry.Rarity)))
		end
		if entry.Shards > 0 then
			table.insert(lines, Text.Format("UI.Gacha.ResultDuplicate", name, rarityName(entry.Rarity), entry.Shards))
		end
	end
	resultLabel.Text = table.concat(lines, "\n")
	playRollSound(order)
end

local function bind()
	gui = UiBuild.screen("GachaGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "GachaFrame")
	oddsLabel = UiBuild.get(gui, "GachaFrame/OddsLabel")
	ticketsLabel = UiBuild.get(gui, "GachaFrame/TicketsLabel")
	resultLabel = UiBuild.get(gui, "GachaFrame/ResultLabel")
	ticketButton = UiBuild.get(gui, "GachaFrame/RollTicketButton")
	ticketMultiButton = UiBuild.get(gui, "GachaFrame/RollTicketMultiButton")
	goldButton = UiBuild.get(gui, "GachaFrame/RollGoldButton")
	autoButton = UiBuild.get(gui, "GachaFrame/AutoRollButton")
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Gacha.Open",
		["GachaFrame/TitleLabel"] = banner.DisplayNameKey,
		["GachaFrame/CloseButton"] = "UI.Gacha.Close",
	})
	goldButton.Visible = banner.GoldCost ~= nil
	writeButtons()
	resultLabel.Text = ""

	local openButton = UiBuild.get(gui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(gui, "GachaFrame/CloseButton") :: GuiButton
	-- Menü düğmesi oyuncuyu lobideki bölgeye ışınlar; ekran bölgeye girince açılır (Util/LobbyZones).
	LobbyZones.bind("zone_gacha", frame, openButton)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	ticketButton.Activated:Connect(function()
		Remotes.RollRequest:FireServer(bannerId, 1, "Ticket")
	end)
	ticketMultiButton.Activated:Connect(function()
		Remotes.RollRequest:FireServer(bannerId, banner.MultiCount, "Ticket")
	end)
	goldButton.Activated:Connect(function()
		Remotes.RollRequest:FireServer(bannerId, 1, "Gold")
	end)
	autoButton.Activated:Connect(function()
		setAutoRoll(not autoRolling)
	end)
end

-- Test için: otomatik roll düğmesine basmak gibi (ekranı açar; düğme gizliyse bir şey yapmaz).
function GachaController.SetAutoRoll(_self: typeof(GachaController), on: boolean)
	if autoButton.Visible then
		frame.Visible = true
		setAutoRoll(on)
	end
end

-- Test için: ekranın görünen hali.
function GachaController.GetState(_self: typeof(GachaController)): { [string]: any }
	return {
		Enabled = gui.Enabled,
		Open = frame.Visible,
		Odds = oddsLabel.Text,
		Tickets = ticketsLabel.Text,
		TicketButtons = ticketButton.Visible and ticketMultiButton.Visible,
		GoldButton = goldButton.Visible,
		AutoRoll = if autoButton.Visible then (if autoRolling then "on" else "off") else "-",
		Result = resultLabel.Text,
	}
end

function GachaController:Init()
	bind()
	renderOdds()
	Remotes.RollResult.OnClientEvent:Connect(showResults)
	for _, attribute in { "PaidRandomItemsRestricted", "RollTickets", "PassAutoRoll" } do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(updatePolicy)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	Text.OnChanged(function()
		renderOdds()
		writeButtons()
		updatePolicy()
	end)
	updatePolicy()
	updateRole()
end

function GachaController:Start() end

return GachaController
