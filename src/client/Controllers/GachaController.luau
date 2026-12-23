--!strict
-- Soul çağırma ekranı (lobide, tam ekran). Oranlar Config/Gacha'dan, Progression/Gacha.Odds ile hesaplanıp gösterilir
-- (toplam %100; CLAUDE.md kural 7). Parçalar ve yerleşim: Util/SoulScreenView (Figma tasarımı, koddan kurulur; görsel
-- ID'leri Config/SoulScreen). Karakter, kamera ve yutma animasyonu: Util/SoulStage.
--   * Sunucuya sadece istek gider: çağırma (banner, adet, ödeme) ve Soul kuşanma/çıkarma/yükseltme. Sonuç RollResult,
--     durum SoulState ile gelir. Şerit animasyonu sonuç geldikten sonra oynar, sonucu değiştirmez.
--   * Yutma animasyonu sunucu kuşanmayı onaylayınca (SoulState) başlar.
--   * Biletle çağırma: oyuncu PaidRandomItemsRestricted ise düğmeler gizlenir (sunucu da kabul etmez). Altınla çağırma
--     sadece bu oyunculara gösterilir; diğer herkeste kaldırıldı.
--   * AutoRollButton sadece "Otomatik Roll" Game Pass'i olanda görünür (oyuncunun PassAutoRoll niteliği).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local SoulScreenView = require(script.Parent.Parent.Util.SoulScreenView)
local SoulStage = require(script.Parent.Parent.Util.SoulStage)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)

local REEL_TARGET = 24 -- sonuç şeridin bu kartında durur
local REEL_STEP = SoulScreenView.REEL_STEP
local RING_SPEED = 10 -- derece/sn
local FLASH_TIME = 0.45 -- sn
local DIM = 0.6 -- sahip olunmayan Soul ve basılamayan düğme
-- Bu ekran açıkken gizlenmeyenler.
local KEEP_GUIS = { GachaGui = true, SoulInfoGui = true, NoticeGui = true, TouchGui = true, TutorialGui = true }
-- Rol run'a dönerse bunları kendi controller'ları kapatır: geri açılmaz.
local LOBBY_GUIS = {
	GachaMenuGui = true,
	PartyGui = true,
	SoulGui = true,
	EquipmentGui = true,
	AchievementsGui = true,
	ShopGui = true,
	DailyGui = true,
	TreeGui = true,
	WeaponGui = true,
	RoomGui = true,
}
local HIDDEN_CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat }

type Phase = "Idle" | "Waiting" | "Reel" | "Result"
type Result = { SoulId: string, New: boolean, Shards: number }
type State = {
	Souls: { [string]: { Tier: number } },
	Slots: { string },
	SlotCount: number,
	Equipped: string?,
	Shards: { [string]: number },
}

local GachaController = {}

local localPlayer = Players.LocalPlayer :: Player
local bannerId = Config.Gacha.DefaultBanner
local banner = Config.Gacha.Banners[bannerId]
local pool = Gacha.Pool()
local gui: ScreenGui
local menuGui: ScreenGui
local frame: Frame
local openButton: TextButton
local view: SoulScreenView.View

local phase: Phase = "Idle"
local phaseStart = 0
local results: { Result } = {}
local selected = 1 -- results içindeki seçili sonuç
local reelSouls: { string } = {}
local reelTime = SETTINGS.ReelTime
local landed = false -- şerit bu bilette durdu mu
local lastCount = 1
local autoRolling = false
local state: State = { Souls = {}, Slots = {}, SlotCount = 1, Equipped = nil, Shards = {} }
local flyFrom: { Position: Vector2, Size: number, SoulId: string }? = nil -- yutma nereden başlasın
local hiddenGuis: { ScreenGui } = {}
local hiddenCore: { Enum.CoreGuiType } = {}
local wasOpen = false
local flashStart = -math.huge

-- Yardımcılar ----------------------------------------------------------------------------------
local function rarityName(rarity: string): string
	return Text.Get(`Rarity.{rarity}`)
end

local function soulName(soulId: string): string
	return Text.Get(Config.Souls[soulId].DisplayNameKey)
end

local function number(value: number): string
	local digits = tostring(math.floor(value))
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

local function percent(value: number): string
	return (string.gsub(string.gsub(string.format("%.2f", value), "0+$", ""), "%.$", ""))
end

local function currency(name: string): number
	return tonumber(localPlayer:GetAttribute(name)) or 0
end

-- Nitelik gelene kadar kısıtlı say (sunucu da öyle sayar).
local function isRestricted(): boolean
	return localPlayer:GetAttribute("PaidRandomItemsRestricted") ~= false
end

local function isBusy(): boolean
	return phase == "Waiting" or phase == "Reel"
end

local function canUpgrade(soulId: string): boolean
	local owned = state.Souls[soulId]
	return owned ~= nil and owned.Tier < #Config.Souls[soulId].Tiers
end

local function lobbyGui(guiName: string, frameName: string): GuiObject?
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = playerGui and playerGui:FindFirstChild(guiName)
	local panel = screen and screen:FindFirstChild(frameName, true)
	return if panel and panel:IsA("GuiObject") then panel else nil
end

-- Bu ekranı kapatıp başka bir lobi ekranını açar.
local function goTo(guiName: string, frameName: string)
	frame.Visible = false
	local panel = lobbyGui(guiName, frameName)
	if panel then
		panel.Visible = true
	end
end

-- Çizim ----------------------------------------------------------------------------------------
local function renderOdds()
	local rarities, perSoul = Gacha.Odds(bannerId)
	for rarity, rate in view.Rates do
		local souls = pool[rarity :: any] or {}
		rate.Name.Text = rarityName(rarity)
		rate.Percent.Text = Text.Format("UI.Gacha.Percent", percent(rarities[rarity :: any] or 0))
		rate.Each.Text = if #souls > 0 then Text.Format("UI.Gacha.Each", percent(perSoul[souls[1]])) else ""
	end
end

local function renderOwned()
	for rarity, rate in view.Rates do
		local owned = 0
		for soulId, object in rate.Icons do
			local has = state.Souls[soulId] ~= nil
			owned += if has then 1 else 0
			object.ImageTransparency = if has then 0 else DIM
		end
		rate.Count.Text = `{owned}/{#(pool[rarity :: any] or {})}`
	end
	local gained: string? = nil
	local result = results[selected]
	if phase == "Result" and result and result.Shards > 0 then
		gained = Config.Souls[result.SoulId].Rarity
	end
	for rarity, cell in view.Shards do
		local count = state.Shards[rarity] or 0
		cell.Label.Text = number(count)
		cell.Icon.ImageTransparency = if count > 0 then 0 else 0.5
		SoulScreenView.setImage(cell.Card, if rarity == gained then "ui_soul_shard_cell_on" else "ui_soul_shard_cell")
	end
end

local SLOT_CARDS = {
	Legendary = "ui_soul_slot_on_mythic",
	Mythic = "ui_soul_slot_on_mythic",
}

local function renderSlots()
	-- Kilitli yuvalar sırayla: önce pasif ağaçtan altınla açılanlar, sonra mağazadakiler (Robux).
	local treeCosts: { number } = {}
	for _, branch in Config.PassiveTree.Branches do
		if branch.SoulSlots then
			treeCosts = branch.Costs or {}
		end
	end
	local baseSlots = 1
	for index, slot in view.Slots do
		local soulId = state.Slots[index]
		local soul = soulId and Config.Souls[soulId]
		slot.Icon.Visible = soul ~= nil
		slot.Name.Visible = soul ~= nil
		slot.RemoveButton.Visible = soul ~= nil
		slot.Coin.Visible = false
		slot.State.Position = UDim2.fromOffset(66, 140)
		slot.State.Size = UDim2.new(UDim.new(0, 116), slot.State.Size.Y)
		slot.State.TextColor3 = Color3.new(1, 1, 1)
		if soul and soulId then
			SoulScreenView.setImage(slot.Card, SLOT_CARDS[soul.Rarity] or "ui_soul_slot_on_epic")
			slot.Icon.Image = soul.IconAssetId
			slot.Name.Text = soulName(soulId)
			slot.State.Text = Text.Get(if soulId == state.Equipped then "UI.Soul.Equipped" else "UI.Soul.Equip")
		elseif index <= state.SlotCount then
			SoulScreenView.setImage(slot.Card, "ui_soul_slot_empty")
			slot.State.Text = Text.Get("UI.Soul.EmptySlot")
			slot.State.TextColor3 = SoulScreenView.LILAC
		else
			local cost = treeCosts[index - baseSlots]
			SoulScreenView.setImage(slot.Card, if cost then "ui_soul_slot_gold" else "ui_soul_slot_chained")
			SoulScreenView.setImage(slot.Coin, if cost then "ui_i_gold" else "ui_soul_i_robux")
			slot.Coin.Visible = true
			slot.State.Position = UDim2.fromOffset(84, 140)
			slot.State.Size = UDim2.new(UDim.new(0, 78), slot.State.Size.Y)
			slot.State.Text = if cost then number(cost) else "Robux"
		end
	end
end

local function renderPlate()
	local soulId = state.Equipped
	local soul = soulId and Config.Souls[soulId]
	view.Plate.Visible = soul ~= nil
	if soul and soulId then
		view.PlateIcon.Image = soul.IconAssetId
		view.PlateName.Text = soulName(soulId)
		view.PlateName.TextColor3 = SETTINGS.RarityColors[soul.Rarity]
	end
	SoulStage.SetAura(if soul then SETTINGS.RarityColors[soul.Rarity] else nil)
end

local function setAction(index: number, visible: boolean, title: string?, sub: string?, enabled: boolean?)
	local action = view.Actions[index]
	action.Frame.Visible = visible
	if not visible then
		return
	end
	local on = enabled ~= false
	action.Title.Text = title or ""
	action.Sub.Text = sub or ""
	-- Alt yazısı olmayan düğmede başlık ortada.
	action.Title.Position = UDim2.fromOffset(212, if sub and sub ~= "" then 29 else 40)
	action.Card.ImageTransparency = if on then 0 else 0.45
	action.Icon.ImageTransparency = if on then 0 else 0.45
	action.Title.TextTransparency = if on then 0 else 0.35
	action.Sub.TextTransparency = if on then 0 else 0.35
	action.Button.Active = on
end

local function costText(count: number): string
	local cost = banner.TicketCost * count
	return Text.Format(if cost == 1 then "UI.Gacha.CostTicket" else "UI.Gacha.CostTicketMulti", cost)
end

local function renderActions()
	local restricted = isRestricted()
	local busy = isBusy() or SoulStage.IsSwallowing()
	local gold = if restricted then banner.GoldCost else nil
	local result = if phase == "Result" then results[selected] else nil
	view.NoteLabel.Visible = restricted and gold == nil and result == nil
	view.NoteLabel.Text = Text.Get("UI.Gacha.Restricted")
	local iconKey = if gold then "ui_i_gold" else "ui_soul_i_ticket"
	SoulScreenView.setImage(view.Actions[1].Icon, iconKey)
	SoulScreenView.setImage(view.Actions[4].Icon, iconKey)
	local canRoll = not restricted or gold ~= nil
	local single = if gold then Text.Format("UI.Gacha.CostGold", number(gold)) else costText(1)
	setAction(1, result == nil and canRoll, Text.Format("UI.Gacha.SummonCount", 1), single, not busy)
	setAction(
		2,
		result == nil and not restricted,
		Text.Format("UI.Gacha.UseTickets", banner.TicketCost * banner.MultiCount),
		"",
		not busy
	)
	if result then
		local soul = Config.Souls[result.SoulId]
		local equipped = state.Equipped == result.SoulId
		SoulScreenView.setImage(view.Actions[3].Icon, "ui_i_equip")
		if equipped and canUpgrade(result.SoulId) then
			local cost = soul.ShardCostPerTier[state.Souls[result.SoulId].Tier + 1]
			SoulScreenView.setImage(view.Actions[3].Icon, `ui_soul_shard_{string.lower(soul.Rarity)}`)
			setAction(
				3,
				true,
				Text.Get("UI.Soul.UpgradeShort"),
				Text.Format("UI.Soul.UpgradeCost", cost, rarityName(soul.Rarity)),
				(state.Shards[soul.Rarity] or 0) >= cost
			)
		else
			local key = if equipped then "UI.Soul.Equipped" else "UI.Soul.Equip"
			setAction(3, true, Text.Get(key), "", not busy and not equipped)
		end
	else
		setAction(3, false)
	end
	local again = if gold then single else costText(lastCount)
	setAction(4, result ~= nil and canRoll, Text.Get("UI.Gacha.Again"), again, not busy)
	view.AutoButton.Visible = not restricted and localPlayer:GetAttribute("PassAutoRoll") == true
	view.AutoButton.Text = Text.Get(if autoRolling then "UI.Gacha.AutoRollStop" else "UI.Gacha.AutoRoll")
end

local function setPortal(rarity: string?)
	local core, ring = "ui_fx_portal_idle_core", "ui_fx_portal_idle_ring"
	local tint = Color3.new(1, 1, 1)
	if rarity == "Epic" or rarity == "Mythic" then
		local key = string.lower(rarity)
		core, ring = `ui_fx_portal_{key}_core`, `ui_fx_portal_{key}_ring`
	elseif rarity then
		core, tint = "ui_fx_flash", SETTINGS.RarityColors[rarity]
	end
	SoulScreenView.setImage(view.PortalCore, core)
	SoulScreenView.setImage(view.PortalRing, ring)
	view.PortalCore.ImageColor3 = tint
	view.PortalCore.ImageTransparency = if core == "ui_fx_flash" then 0.35 else 0
end

local function renderStage()
	local showing = phase == "Result"
	local multi = #results > 1
	view.Idle.Visible = phase == "Idle" or phase == "Waiting"
	view.Reel.Visible = phase == "Reel"
	view.Pointer.Visible = phase == "Reel"
	view.SkipButton.Visible = phase == "Reel" and multi
	view.ReelCount.Visible = phase == "Reel" and multi
	view.ReelCount.Text = `{selected}/{#results}`
	view.Result.Visible = showing and not multi
	view.Grid.Visible = showing and multi
	local result = results[selected]
	if not showing or result == nil then
		setPortal(nil)
		return
	end
	local soul = Config.Souls[result.SoulId]
	setPortal(soul.Rarity)
	if multi then
		for index, card in view.GridCards do
			local entry = results[index]
			card.Button.Visible = entry ~= nil
			card.Card.Visible = entry ~= nil
			card.Icon.Visible = entry ~= nil
			card.New.Visible = entry ~= nil
			card.Selected.Enabled = entry ~= nil and index == selected
			if entry then
				local rarity = Config.Souls[entry.SoulId].Rarity
				local key = if rarity == "Uncommon" then "ui_soul_card_uncommon" else `ui_card_{string.lower(rarity)}`
				SoulScreenView.setImage(card.Card, key)
				card.Icon.Image = Config.Souls[entry.SoulId].IconAssetId
				card.New.Text = if entry.New then Text.Get("UI.Gacha.New") else `+{entry.Shards}`
				card.New.TextColor3 = if entry.New
					then SETTINGS.RarityColors.Uncommon
					else SETTINGS.RarityColors[rarity]
			end
		end
		return
	end
	view.ResultIcon.Image = soul.IconAssetId
	view.ResultName.Text = soulName(result.SoulId)
	view.ResultRarity.Text = rarityName(soul.Rarity)
	view.ResultRarity.TextColor3 = SETTINGS.RarityColors[soul.Rarity]
	view.NewTag.Visible = result.New
	view.CopyTag.Visible = not result.New
	view.GainIcon.Visible = result.Shards > 0
	view.GainLabel.Visible = result.Shards > 0
	view.GainLabel.Text = `+{result.Shards}`
	view.GainLabel.TextColor3 = SETTINGS.RarityColors[soul.Rarity]
	SoulScreenView.setImage(view.GainIcon, `ui_soul_shard_{string.lower(soul.Rarity)}`)
end

local function render()
	view.TicketsLabel.Text = number(currency("RollTickets"))
	view.GoldLabel.Text = number(currency("Gold"))
	renderStage()
	renderActions()
	-- Şerit dönerken yeni Soul listede belirmesin: sonuç belli olmasın.
	if not isBusy() then
		renderOwned()
		renderSlots()
		if not SoulStage.IsSwallowing() then
			renderPlate()
		end
	end
end

local function writeTexts()
	openButton.Text = Text.Get("UI.Gacha.Open")
	view.EquipmentLabel.Text = Text.Get("UI.Soul.EquipmentTab")
	view.SoulLabel.Text = Text.Get("UI.Soul.Title")
	view.RatesTitle.Text = Text.Get("UI.Gacha.OddsPanel")
	view.GuaranteeLabel.Text = Text.Get("UI.Gacha.Guarantee")
	view.SlotsTitle.Text = Text.Get("UI.Soul.SlotsTitle")
	view.PlateHint.Text = Text.Get("UI.Soul.EquippedSoul")
	view.CloseLabel.Text = Text.Get("UI.Gacha.Exit")
	view.IdleLabel.Text = Text.Get("UI.Gacha.Summon")
	view.NewLabel.Text = Text.Get("UI.Gacha.New")
	view.CopyLabel.Text = Text.Get("UI.Gacha.Copy")
	renderOdds()
	render()
end

-- Çağırma --------------------------------------------------------------------------------------
local function setPhase(nextPhase: Phase)
	phase = nextPhase
	phaseStart = os.clock()
	render()
end

local function roll(count: number)
	if isBusy() or SoulStage.IsSwallowing() then
		return
	end
	local payment = if isRestricted() then "Gold" else "Ticket"
	Remotes.RollRequest:FireServer(bannerId, count, payment)
	-- Yetmiyorsa sunucu bildirim gönderir, beklenecek sonuç yok.
	local cost = (if payment == "Gold" then banner.GoldCost or 0 else banner.TicketCost) * count
	if currency(if payment == "Gold" then "Gold" else "RollTickets") < cost then
		return
	end
	lastCount = count
	setPhase("Waiting")
end

local function setAutoRoll(on: boolean)
	autoRolling = on and view.AutoButton.Visible
	renderActions()
	if autoRolling and not isBusy() then
		roll(1)
	end
end

-- Dönüş sesi, sonuçta en iyi Soul'un nadirliğine göre ses (Config/Sounds SoulSounds).
local function bestIndex(list: { Result }): number
	local best = 1
	for index, result in list do
		local rank = Gacha.Rank(Config.Souls[result.SoulId].Rarity)
		if rank > Gacha.Rank(Config.Souls[list[best].SoulId].Rarity) then
			best = index
		end
	end
	return best
end

local function playReveal(soulId: string)
	Sfx.Stop("SoulRoll")
	local reveal = Config.Sounds.SoulSounds[Config.Souls[soulId].Rarity]
	if reveal then
		Sfx.Play(reveal)
	end
end

-- Şeritteki kartlar: gerçek oranlarla çekilmiş gibi görünen rastgele Soul'lar, hedefte sonuç.
local function fillReel(target: string)
	local all: { string } = {}
	for soulId in Config.Souls do
		table.insert(all, soulId)
	end
	table.clear(reelSouls)
	for index = 1, REEL_TARGET + 4 do
		reelSouls[index] = all[math.random(#all)]
	end
	reelSouls[REEL_TARGET] = target
end

local function drawReel(progress: number)
	local eased = 1 - (1 - progress) ^ 4
	-- position: ortadaki kartın (kesirli) sırası.
	local position = 1.5 + (REEL_TARGET - 1.5) * eased
	local first = math.max(math.floor(position) - 3, 1)
	for offset, cell in view.ReelCards do
		local index = first + offset - 1
		local soulId = reelSouls[index]
		cell.Frame.Visible = soulId ~= nil
		if soulId then
			local x = SoulScreenView.REEL_WIDTH / 2 + (index - position) * REEL_STEP - 68
			cell.Frame.Position = UDim2.fromOffset(x, 10)
			local soul = Config.Souls[soulId]
			if cell.Icon.Image ~= soul.IconAssetId then
				local key = if soul.Rarity == "Uncommon"
					then "ui_soul_card_uncommon"
					else `ui_card_{string.lower(soul.Rarity)}`
				SoulScreenView.setImage(cell.Card, key)
				cell.Icon.Image = soul.IconAssetId
			end
		end
	end
end

local function flash()
	local soulId = results[selected].SoulId
	flashStart = os.clock()
	view.Flash.ImageColor3 = SETTINGS.RarityColors[Config.Souls[soulId].Rarity]
	playReveal(soulId)
end

-- Bütün sonuçlar ekranda (tek Soul ya da ızgara), en iyisi seçili.
local function finishReel()
	selected = bestIndex(results)
	flash()
	setPhase("Result")
end

-- results[index] için şeridi döndürür. 10 bilet atınca biletler sırayla, tek tek döner.
local function startReel(index: number)
	selected = index
	landed = false
	Sfx.Play("SoulRoll")
	fillReel(results[index].SoulId)
	reelTime = if #results > 1
		then SETTINGS.MultiReelTime
		elseif autoRolling then SETTINGS.AutoReelTime
		else SETTINGS.ReelTime
	drawReel(0)
	setPhase("Reel")
end

local function stepReel(elapsed: number)
	drawReel(math.min(elapsed / reelTime, 1))
	if #results == 1 then
		if elapsed >= reelTime + 0.15 then
			finishReel()
		end
		return
	end
	if elapsed >= reelTime and not landed then
		landed = true
		flash()
	end
	if elapsed >= reelTime + SETTINGS.MultiPause then
		if selected < #results then
			startReel(selected + 1)
		else
			finishReel()
		end
	end
end

local function onRollResult(payload: any)
	if type(payload) ~= "table" or type(payload.Results) ~= "table" then
		return
	end
	local list: { Result } = {}
	for _, entry in payload.Results do
		if type(entry) == "table" and type(entry.SoulId) == "string" and Config.Souls[entry.SoulId] then
			table.insert(list, {
				SoulId = entry.SoulId,
				New = entry.New == true,
				Shards = tonumber(entry.Shards) or 0,
			})
		end
	end
	if #list == 0 then
		setPhase("Idle")
		return
	end
	results = list
	if not frame.Visible then
		-- Rehberin bedava çağırması bu ekran kapalıyken gelir: sadece ses.
		Sfx.Play("SoulRoll")
		local soulId = list[bestIndex(list)].SoulId
		task.delay(Config.Sounds.SoulRevealDelay, playReveal, soulId)
		phase = "Idle"
		return
	end
	startReel(1)
end

-- Kuşanma --------------------------------------------------------------------------------------
local function centerOf(object: GuiObject): Vector2
	return object.AbsolutePosition - frame.AbsolutePosition + object.AbsoluteSize / 2
end

-- Soul'u kuşanmak ister; yuvalar doluysa önce kuşanılanı (yoksa sonuncuyu) çıkarır. Soul kaybolmaz.
local function equip(soulId: string, source: GuiObject)
	if state.Souls[soulId] == nil or state.Equipped == soulId or isBusy() or SoulStage.IsSwallowing() then
		return
	end
	flyFrom = { Position = centerOf(source), Size = source.AbsoluteSize.Y, SoulId = soulId }
	if table.find(state.Slots, soulId) == nil and #state.Slots >= state.SlotCount then
		Remotes.SoulRequest:FireServer("Unslot", state.Equipped or state.Slots[#state.Slots])
	end
	Remotes.SoulRequest:FireServer("Equip", soulId)
end

local function onSoulState(payload: any)
	if type(payload) ~= "table" or type(payload.Souls) ~= "table" then
		return
	end
	state = {
		Souls = payload.Souls,
		Slots = if type(payload.Slots) == "table" then payload.Slots else {},
		SlotCount = tonumber(payload.SlotCount) or 1,
		Equipped = if type(payload.Equipped) == "string" then payload.Equipped else nil,
		Shards = if type(payload.Shards) == "table" then payload.Shards else {},
	}
	local from = flyFrom
	if from and state.Equipped == from.SoulId then
		flyFrom = nil
		if frame.Visible then
			local soul = Config.Souls[from.SoulId]
			view.FlyIcon.Image = soul.IconAssetId
			local color = SETTINGS.RarityColors[soul.Rarity]
			SoulStage.Swallow(view.FlyIcon, from.Position, from.Size, color, render)
			if phase == "Result" and #results == 1 then
				setPhase("Idle") -- Soul portaldan çıkıp karaktere uçar
			end
		end
	end
	render()
end

-- Açılış ve kapanış ----------------------------------------------------------------------------
local function hideOthers()
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and not KEEP_GUIS[screen.Name] then
			screen.Enabled = false
			table.insert(hiddenGuis, screen)
		end
	end
	for _, kind in HIDDEN_CORE do
		if StarterGui:GetCoreGuiEnabled(kind) then
			StarterGui:SetCoreGuiEnabled(kind, false)
			table.insert(hiddenCore, kind)
		end
	end
end

local function showOthers()
	local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	for _, screen in hiddenGuis do
		if not (run and LOBBY_GUIS[screen.Name]) then
			screen.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	for _, kind in hiddenCore do
		StarterGui:SetCoreGuiEnabled(kind, true)
	end
	table.clear(hiddenCore)
end

local function step()
	local now = os.clock()
	view.PortalRing.Rotation = (now * RING_SPEED) % 360
	local fade = (now - flashStart) / FLASH_TIME
	view.Flash.ImageTransparency = math.clamp(fade, 0, 1)
	local elapsed = now - phaseStart
	if phase == "Waiting" and elapsed > SETTINGS.ResponseTimeout then
		autoRolling = false
		setPhase("Idle")
	elseif phase == "Reel" then
		stepReel(elapsed)
	elseif phase == "Result" and autoRolling and elapsed >= SETTINGS.AutoResultTime then
		if currency("RollTickets") >= banner.TicketCost and view.AutoButton.Visible then
			roll(1)
		else
			setAutoRoll(false)
		end
	end
end

local connection: RBXScriptConnection? = nil

local function onVisible()
	if frame.Visible == wasOpen then
		return
	end
	wasOpen = frame.Visible
	localPlayer:SetAttribute("SoulScreenOpen", wasOpen) -- rehber kutusu gizlensin (OnboardingController)
	if wasOpen then
		hideOthers()
		phase, results = "Idle", {}
		SoulStage.SetShare(SoulScreenView.layout(gui))
		SoulStage.Open()
		connection = RunService.Heartbeat:Connect(step)
		render()
	else
		autoRolling = false
		flyFrom = nil
		phase = "Idle"
		if connection then
			connection:Disconnect()
			connection = nil
		end
		Sfx.Stop("SoulRoll")
		SoulStage.Close()
		showOthers()
	end
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	if not lobby then
		frame.Visible = false
	end
	gui.Enabled = lobby
	menuGui.Enabled = lobby
end

local function bind()
	gui = UiBuild.make("ScreenGui", {
		Name = "GachaGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, -- CanvasGroup (şerit) kırpması ve solması için gerekli
	}) :: ScreenGui
	-- Menü düğmesi diğerleriyle aynı hizada dursun diye kendi ekranında (o ekranda üst çubuk payı var).
	local menu = UiBuild.make("ScreenGui", { Name = "GachaMenuGui", ResetOnSpawn = false }) :: ScreenGui
	openButton = UiBuild.button("OpenButton", menu, "", { BackgroundColor3 = UiBuild.ACCENT })
	UiBuild.menuSlot(openButton, 1)
	frame = UiBuild.make("Frame", {
		Name = "GachaFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, gui) :: Frame
	local order: { string } = {}
	for index = #Gacha.ORDER, 1, -1 do
		table.insert(order, Gacha.ORDER[index])
	end
	view =
		SoulScreenView.build(frame, order, pool :: any, banner.Pity, Config.PassiveTree.MaxSoulSlots, banner.MultiCount)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	menu.Parent = playerGui
	menuGui = menu
	gui.Parent = playerGui

	for _, rate in view.Rates do
		for soulId, object in rate.Icons do
			object.Image = Config.Souls[soulId].IconAssetId
			local holding = SoulInfo.BindAbility(object, function()
				return soulId
			end)
			object.Activated:Connect(function()
				if not holding() then
					equip(soulId, object)
				end
			end)
		end
	end
	for index, slot in view.Slots do
		slot.Button.Activated:Connect(function()
			local soulId = state.Slots[index]
			if soulId then
				equip(soulId, slot.Icon)
			elseif index > state.SlotCount then
				if slot.State.Text == "Robux" then
					goTo("ShopGui", "ShopFrame")
				else
					goTo("TreeGui", "TreeFrame")
				end
			end
		end)
		slot.RemoveButton.Activated:Connect(function()
			local soulId = state.Slots[index]
			if soulId and not SoulStage.IsSwallowing() then
				Remotes.SoulRequest:FireServer("Unslot", soulId)
			end
		end)
	end
	for index, card in view.GridCards do
		card.Button.Activated:Connect(function()
			if phase == "Result" and results[index] then
				selected = index
				render()
			end
		end)
	end
	view.Actions[1].Button.Activated:Connect(function()
		roll(1)
	end)
	view.Actions[2].Button.Activated:Connect(function()
		roll(banner.MultiCount)
	end)
	view.Actions[3].Button.Activated:Connect(function()
		local result = results[selected]
		if phase ~= "Result" or result == nil then
			return
		end
		if state.Equipped == result.SoulId then
			if canUpgrade(result.SoulId) then
				Remotes.SoulRequest:FireServer("Upgrade", result.SoulId)
			end
		else
			equip(result.SoulId, if #results > 1 then view.GridCards[selected].Icon else view.ResultIcon)
		end
	end)
	view.Actions[4].Button.Activated:Connect(function()
		roll(lastCount)
	end)
	-- Biletler dönerken portala dokununca hepsi birden açılır.
	view.SkipButton.Activated:Connect(function()
		if phase == "Reel" then
			finishReel()
		end
	end)
	view.AutoButton.Activated:Connect(function()
		setAutoRoll(not autoRolling)
	end)
	view.EquipmentTab.Activated:Connect(function()
		goTo("EquipmentGui", "EquipmentFrame")
	end)
	for _, close in { view.CloseButton, view.PhoneCloseButton } do
		close.Activated:Connect(function()
			frame.Visible = false
		end)
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		SoulStage.SetShare(SoulScreenView.layout(gui))
		renderSlots()
	end)
	SoulScreenView.layout(gui)
	-- Menü düğmesi oyuncuyu lobideki bölgeye ışınlar; ekran bölgeye girince açılır (Util/LobbyZones).
	LobbyZones.bind("zone_gacha", frame, openButton, true)
end

-- Test için: otomatik çağırma düğmesine basmak gibi (ekranı açar; düğme gizliyse bir şey yapmaz).
function GachaController.SetAutoRoll(_self: typeof(GachaController), on: boolean)
	if view.AutoButton.Visible then
		frame.Visible = true
		setAutoRoll(on)
	end
end

-- Test için: ekranın görünen hali.
function GachaController.GetState(_self: typeof(GachaController)): { [string]: any }
	local odds = {}
	for rarity, rate in view.Rates do
		table.insert(odds, `{rarity} {rate.Percent.Text} {rate.Each.Text} {rate.Count.Text}`)
	end
	local shown = {}
	for _, result in results do
		table.insert(shown, `{result.SoulId} {if result.New then "new" else "+" .. result.Shards}`)
	end
	return {
		Enabled = gui.Enabled,
		Open = frame.Visible,
		Phase = phase,
		Odds = table.concat(odds, "\n"),
		Tickets = view.TicketsLabel.Text,
		TicketButtons = view.Actions[1].Frame.Visible and view.Actions[2].Frame.Visible,
		AutoRoll = if view.AutoButton.Visible then (if autoRolling then "on" else "off") else "-",
		Equipped = state.Equipped,
		Swallowing = SoulStage.IsSwallowing(),
		Result = table.concat(shown, "\n"),
	}
end

function GachaController:Init()
	bind()
	writeTexts()
	Remotes.RollResult.OnClientEvent:Connect(onRollResult)
	Remotes.SoulState.OnClientEvent:Connect(onSoulState)
	for _, attribute in { "PaidRandomItemsRestricted", "RollTickets", "PassAutoRoll", "Gold" } do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(render)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	Text.OnChanged(writeTexts)
	updateRole()
end

-- Görseller oyuncu ekranı açmadan arka planda yüklenir; yoksa ilk çağırmada kartlar boş dönüyordu.
function GachaController:Start()
	local ids: { string } = {}
	for _, id in SETTINGS.Images do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	for _, soul in Config.Souls do
		table.insert(ids, soul.IconAssetId)
	end
	ContentProvider:PreloadAsync(ids)
end

return GachaController
