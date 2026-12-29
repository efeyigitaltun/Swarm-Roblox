--!strict
-- Envanter penceresinin Soul tarafı (lobide): çağırma, yuvalar, oranlar. Oranlar Config/Gacha'dan, Progression/Gacha.Odds ile hesaplanıp gösterilir
-- (toplam %100; CLAUDE.md kural 7). Sahip olunmayan Soul'lar "?" görünür; Ayrıntılar mağazadaki tam listeyi açar.
-- Parçalar ve yerleşim: Util/SoulScreenView (koddan kurulur; görsel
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

local Config = require(ReplicatedStorage.Shared.Config)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local ShopController = require(script.Parent.ShopController)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local SoulScreenView = require(script.Parent.Parent.Util.SoulScreenView)
local SoulStage = require(script.Parent.Parent.Util.SoulStage)
local TabSlide = require(script.Parent.Parent.Util.TabSlide)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)

local number = DesignKit.number

local REEL_TARGET = 24 -- sonuç şeridin bu kartında durur
local RAY_SPEED = 8 -- ışınların dönüşü, derece/sn
local IDLE_SPEED = 0.35 -- boştayken geçen Soul/sn
local FLASH_TIME = 0.45 -- sn
type Phase = "Idle" | "Waiting" | "Reel" | "Result"
type Result = { SoulId: string, New: boolean, Shards: number }
type State = {
	Souls: { [string]: { Tier: number } },
	Slots: { string },
	SlotCount: number,
	TreeSlots: number,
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
local idleSouls: { string } = {} -- boştayken dönenler
local reelTime = SETTINGS.ReelTime
local landed = false -- şerit bu bilette durdu mu
local lastCount = 1
local autoRolling = false
local state: State = { Souls = {}, Slots = {}, SlotCount = 1, TreeSlots = 0, Equipped = nil, Shards = {} }
local flyFrom: { Position: Vector2, Size: number, SoulId: string }? = nil -- yutma nereden başlasın
local wasOpen = false
local flashStart = -math.huge

-- Yardımcılar ----------------------------------------------------------------------------------
local function rarityName(rarity: string): string
	return Text.Get(`Rarity.{rarity}`)
end

local function soulName(soulId: string): string
	return Text.Get(Config.Souls[soulId].DisplayNameKey)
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
		-- Sahip olunanlar başta; diğerlerinin kim olduğu burada belli olmaz (tam liste Ayrıntılar'da).
		local souls = pool[rarity :: any] or {}
		local owned, hidden = 0, 0
		for _, soulId in souls do
			owned += if state.Souls[soulId] then 1 else 0
		end
		local shown = 0
		for _, soulId in souls do
			if state.Souls[soulId] then
				shown += 1
				SoulScreenView.setRateIcon(rate, soulId, Config.Souls[soulId].IconAssetId, shown)
			else
				hidden += 1
				SoulScreenView.setRateIcon(rate, soulId, nil, owned + hidden)
			end
		end
		rate.Count.Text = `{owned}/{#souls}`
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
		cell.Edge.Enabled = rarity == gained
	end
end

local function renderSlots()
	-- Kilitli yuvalar sırayla: önce pasif ağaçta altınla açılacak olanlar, sonra mağazadakiler (Robux). Mağazadan
	-- alınan yuva hemen açılır; o zaman sona ağacın yuvaları kalır.
	local treeCosts: { number } = {}
	for _, branch in Config.PassiveTree.Branches do
		if branch.SoulSlots then
			treeCosts = branch.Costs or {}
		end
	end
	for index, slot in view.Slots do
		local soulId = state.Slots[index]
		local soul = soulId and Config.Souls[soulId]
		if soul and soulId then
			local key = if soulId == state.Equipped then "UI.Soul.Equipped" else "UI.Soul.Equip"
			SoulScreenView.setSlot(slot, "Soul", Text.Get(key), soul.IconAssetId, soul.Rarity)
		elseif index <= state.SlotCount then
			SoulScreenView.setSlot(slot, "Empty", Text.Get("UI.Soul.EmptySlot"))
		else
			local cost = treeCosts[index - state.SlotCount + state.TreeSlots]
			SoulScreenView.setSlot(slot, if cost then "Gold" else "Robux", if cost then number(cost) else "Robux")
		end
	end
end

-- Kartta gösterilen stat: sıradaki seviyenin geliştirdikleri (son seviyede o seviyenin verdikleri). Değerler ilk
-- seviyeden bu yana toplamdır, çünkü her seviye öncekinin üstüne eklenir.
type StatLine = { Stat: string, Now: number, Gain: number? }
local function statLines(soulId: string, tier: number): { StatLine }
	local tiers = Config.Souls[soulId].Tiers
	local nextTier = tiers[tier + 1]
	local lines: { StatLine } = {}
	for stat, gain in (nextTier or tiers[#tiers]) :: { [string]: number } do
		local now = 0
		for level = 1, math.min(tier, #tiers) do
			now += (tiers[level] :: { [string]: number })[stat] or 0
		end
		table.insert(lines, { Stat = stat, Now = now, Gain = if nextTier then gain else nil })
	end
	table.sort(lines, function(a: StatLine, b: StatLine)
		return a.Stat < b.Stat
	end)
	return lines
end

local function renderPlate()
	local soulId = state.Equipped
	local soul = soulId and Config.Souls[soulId]
	view.Plate.Visible = soul ~= nil
	if soul and soulId then
		SoulScreenView.setPlate(view, soul.IconAssetId, soul.Rarity)
		view.PlateName.Text = soulName(soulId)
		view.PlateHint.Text = `{Text.Get("UI.Soul.EquippedSoul")} · {rarityName(soul.Rarity)}`
		local owned = state.Souls[soulId]
		local tier = if owned then owned.Tier else 1
		view.PlateTier.Text = Text.Format("UI.Soul.Level", tier, #soul.Tiers)
		SoulScreenView.setPips(view, tier, #soul.Tiers)
		local lines = statLines(soulId, tier)
		for index, row in view.PlateRows do
			local line = lines[index]
			row.Frame.Visible = line ~= nil
			if line then
				local gain = line.Gain
				SoulScreenView.setStat(
					row,
					Text.Get(`Stat.{line.Stat}`),
					StatText.Value(line.Stat, line.Now),
					if gain then StatText.Value(line.Stat, line.Now + gain) else nil,
					if gain then StatText.Value(line.Stat, gain) else nil
				)
			end
		end
		-- Yükseltme aynı nadirlikten shard ile.
		local cost = soul.ShardCostPerTier[tier + 1]
		local upgradable = cost ~= nil and canUpgrade(soulId)
		view.PlateUpgrade.Visible = upgradable
		view.PlateMax.Visible = not upgradable
		view.PlateMax.Text = Text.Get("UI.Soul.MaxTier")
		if upgradable then
			local have = state.Shards[soul.Rarity] or 0
			view.PlateUpgrade.Text = Text.Get("UI.Soul.UpgradeShort")
			view.PlateUpgradeCost.Text = number(cost)
			view.PlateUpgradeHave.Text = Text.Format("UI.Soul.ShardsHave", number(have))
			DesignKit.setSoft(view.PlateUpgrade, if have >= cost then "Green" else "Grey")
		end
	end
	SoulStage.SetAura(if soul then SETTINGS.RarityColors[soul.Rarity] else nil)
end

local function setAction(index: number, visible: boolean, title: string?, enabled: boolean?, iconKey: string?)
	local action = view.Actions[index]
	action.Visible = visible
	if not visible then
		return
	end
	action.Text = title or ""
	local icon = action:FindFirstChild("IconImage", true)
	if iconKey and icon and icon:IsA("ImageLabel") then
		SoulScreenView.setImage(icon, iconKey)
		icon.BackgroundTransparency = 1
	end
	DesignKit.setEnabled(action, enabled ~= false)
end

local function renderActions()
	local restricted = isRestricted()
	local busy = isBusy() or SoulStage.IsSwallowing()
	local gold = if restricted then banner.GoldCost else nil
	local result = if phase == "Result" then results[selected] else nil
	view.NoteLabel.Visible = restricted and gold == nil and result == nil
	view.NoteLabel.Text = Text.Get("UI.Gacha.Restricted")
	local iconKey = if gold then "ui_i_gold" else "ui_soul_i_ticket"
	local canRoll = not restricted or gold ~= nil
	setAction(
		1,
		result == nil and canRoll,
		if gold
			then Text.Format("UI.Gacha.CostGold", number(gold))
			else Text.Format("UI.Gacha.UseTickets", banner.TicketCost),
		not busy,
		iconKey
	)
	setAction(
		2,
		result == nil and not restricted,
		Text.Format("UI.Gacha.UseTickets", banner.TicketCost * banner.MultiCount),
		not busy
	)
	local equipped = result ~= nil and state.Equipped == result.SoulId
	setAction(
		3,
		result ~= nil,
		Text.Get(if equipped then "UI.Soul.Equipped" else "UI.Soul.Equip"),
		not busy and not equipped
	)
	setAction(4, result ~= nil and canRoll, Text.Get("UI.Gacha.Again"), not busy, iconKey)
	view.AutoButton.Visible = not restricted and localPlayer:GetAttribute("PassAutoRoll") == true
	view.AutoButton.Text = Text.Get(if autoRolling then "UI.Gacha.AutoRollStop" else "UI.Gacha.AutoRoll")
	DesignKit.setSoft(view.AutoButton, if autoRolling then "Red" else "Grey")
end

-- Atlıkarıncanın arkasındaki ışık ortadaki Soul'un rengini alır; sonuçta güçlenir.
local function setMood(rarity: string?, strong: boolean)
	local tone = if rarity then DesignKit.RARITY_EDGE[rarity] else nil
	view.Rays.ImageColor3 = if tone then tone.Top else Color3.fromRGB(168, 134, 255)
	view.Halo.ImageColor3 = if tone then tone.Bottom else Color3.fromRGB(122, 75, 255)
	view.Rays.ImageTransparency = if strong then 0.4 else 0.8
	view.Halo.ImageTransparency = if strong then 0.15 else 0.45
end

local function drawSeats(list: { string }, position: number, fade: number, loop: boolean)
	local middle = math.round(position)
	local half = #view.Seats // 2
	for index, seat in view.Seats do
		-- Her koltuk sırasına göre sabit bir Soul'u taşır: kaydıkça resim değişmez, dışarı çıkınca öteki uca geçer.
		local at = middle + (index - 1 - middle - half) % #view.Seats - half
		local soulId = list[if loop then (at - 1) % #list + 1 else at]
		if soulId == nil then
			seat.Frame.Visible = false
			continue
		end
		local soul = Config.Souls[soulId]
		SoulScreenView.fillSeat(seat, soul.IconAssetId, soul.Rarity)
		SoulScreenView.place(seat, at - position, fade)
	end
end

local function renderStage()
	local showing = phase == "Result"
	local multi = #results > 1
	local idle = phase == "Idle" or phase == "Waiting"
	local result = results[selected]
	local soul = if showing and result then Config.Souls[result.SoulId] else nil
	view.SkipButton.Visible = phase == "Reel" and multi
	view.NameLabel.Visible = (idle or soul ~= nil) and not (multi and not idle)
	view.RarityLabel.Visible = soul ~= nil and not multi
	view.Tag.Visible = soul ~= nil
	-- 10 bilet: çıkanlar altta sırayla dizilir.
	for index, cell in view.Tray do
		local entry = if multi and not idle then results[index] else nil
		local open = entry ~= nil and (showing or index < selected or (index == selected and landed))
		cell.Button.Visible = entry ~= nil
		cell.Icon.Visible = open
		cell.Disc.ImageTransparency = if open then (if showing and index == selected then 0 else 0.35) else 0.8
		if entry then
			local config = Config.Souls[entry.SoulId]
			cell.Icon.Image = config.IconAssetId
			cell.Disc.ImageColor3 = if open then DesignKit.RARITY_EDGE[config.Rarity].Top else Color3.new(1, 1, 1)
			cell.Icon.ImageTransparency = if not showing or index == selected then 0 else 0.35
		end
	end
	if soul == nil or result == nil then
		view.NameLabel.Text = Text.Get("UI.Gacha.Summon")
		setMood(nil, false)
		return
	end
	setMood(soul.Rarity, true)
	local tone = DesignKit.RARITY_EDGE[soul.Rarity]
	view.NameLabel.Text = soulName(result.SoulId)
	view.RarityLabel.Text = rarityName(soul.Rarity)
	view.RarityLabel.TextColor3 = tone.Top
	-- Yeni Soul'da yeşil etiket, kopyada kazanılan shard.
	view.TagLabel.Text = if result.New then Text.Get("UI.Gacha.New") else `{Text.Get("UI.Gacha.Copy")} +{result.Shards}`
	view.TagLabel.TextColor3 = if result.New then Color3.fromRGB(6, 51, 26) else Color3.new(1, 1, 1)
	view.TagFill.Color = if result.New
		then ColorSequence.new(Color3.fromRGB(143, 240, 127), Color3.fromRGB(47, 174, 85))
		else ColorSequence.new(tone.Bottom, tone.Ink)
	view.TagIcon.Visible = result.Shards > 0
	SoulScreenView.setImage(view.TagIcon, `ui_soul_shard_{string.lower(soul.Rarity)}`)
	reelSouls[REEL_TARGET] = result.SoulId
	drawSeats(reelSouls, REEL_TARGET, 0.65, false)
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
	view.Title.Text = Text.Get("UI.Equipment.Open")
	view.EquipmentLabel.Text = Text.Get("UI.Soul.EquipmentTab")
	view.SoulLabel.Text = Text.Get("UI.Soul.Title")
	view.RatesTitle.Text = Text.Get("UI.Gacha.OddsPanel")
	view.DetailsButton.Text = Text.Get("UI.Gacha.Details")
	local pity = {}
	for _, rule in banner.Pity do
		table.insert(pity, `{rarityName(rule.Rarity)} {rule.Every}`)
	end
	view.GuaranteeLabel.Text = `{Text.Get("UI.Gacha.Guarantee")}: {table.concat(pity, " · ")}`
	view.SlotsTitle.Text = Text.Get("UI.Soul.SlotsTitle")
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
	for index = 1, REEL_TARGET + 5 do
		reelSouls[index] = all[math.random(#all)]
	end
	reelSouls[REEL_TARGET] = target
end

local function drawReel(progress: number)
	local eased = 1 - (1 - progress) ^ 4
	-- position: ortadaki Soul'un (kesirli) sırası.
	local position = 5 + (REEL_TARGET - 5) * eased
	drawSeats(reelSouls, position, 0, false)
	setMood(Config.Souls[reelSouls[math.clamp(math.round(position), 1, #reelSouls)]].Rarity, progress >= 1)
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
	if #reelSouls == 0 then
		fillReel(results[selected].SoulId)
	end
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
		renderStage()
		drawReel(1)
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

-- Kuşanılan Soul yükseldiyse kazanılanları gösterir. before: önceki seviyesi (nil: Soul yeni geldi).
local function celebrate(soulId: string, before: number?)
	local soul, owned = Config.Souls[soulId], state.Souls[soulId]
	if not frame.Visible or soul == nil or owned == nil or before == nil or owned.Tier <= before then
		return
	end
	local gains = {}
	for _, line in statLines(soulId, before) do
		if line.Gain then
			table.insert(gains, `{StatText.Value(line.Stat, line.Gain)} {Text.Get("Stat." .. line.Stat)}`)
		end
	end
	SoulStage.LevelUp(SETTINGS.RarityColors[soul.Rarity])
	SoulScreenView.playLevelUp(view, Text.Format("UI.Soul.LevelUp", owned.Tier), gains, SETTINGS.LevelUpTime)
	Sfx.Play("LevelUp")
end

local function onSoulState(payload: any)
	if type(payload) ~= "table" or type(payload.Souls) ~= "table" then
		return
	end
	local equippedBefore = state.Equipped
	local soulBefore = if equippedBefore then state.Souls[equippedBefore] else nil
	local tierBefore = if soulBefore then soulBefore.Tier else nil
	state = {
		Souls = payload.Souls,
		Slots = if type(payload.Slots) == "table" then payload.Slots else {},
		SlotCount = tonumber(payload.SlotCount) or 1,
		TreeSlots = tonumber(payload.TreeSlots) or 0,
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
				setPhase("Idle") -- Soul ortadan çıkıp karaktere uçar
			end
		end
	end
	render()
	if state.Equipped and state.Equipped == equippedBefore then
		celebrate(state.Equipped, tierBefore)
	end
end

-- Açılış ve kapanış ----------------------------------------------------------------------------
local function step()
	local now = os.clock()
	view.Rays.Rotation = (now * RAY_SPEED) % 360
	local fade = (now - flashStart) / FLASH_TIME
	view.Flash.ImageTransparency = math.clamp(fade, 0, 1)
	local elapsed = now - phaseStart
	if phase == "Idle" or phase == "Waiting" then
		drawSeats(idleSouls, now * IDLE_SPEED, 0.15, true)
	end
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
	if wasOpen then
		phase, results = "Idle", {}
		SoulStage.Open(view.Stage)
		table.clear(idleSouls)
		for soulId in Config.Souls do
			table.insert(idleSouls, math.random(#idleSouls + 1), soulId)
		end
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
		SoulScreenView.stopLevelUp(view)
		SoulStage.Close()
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
	openButton = LobbyMenu.button(menu, "Soul")
	local order: { string } = {}
	for index = #Gacha.ORDER, 1, -1 do
		table.insert(order, Gacha.ORDER[index])
	end
	view = SoulScreenView.build(gui, order, pool :: any, Config.PassiveTree.MaxSoulSlots, banner.MultiCount)
	frame = view.Root
	FullScreen.Bind(gui, frame)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	menu.Parent = playerGui
	menuGui = menu
	gui.Parent = playerGui

	for _, rate in view.Rates do
		for soulId, object in rate.Icons do
			local holding = SoulInfo.BindAbility(object, function()
				return if state.Souls[soulId] then soulId else nil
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
	for index, cell in view.Tray do
		cell.Button.Activated:Connect(function()
			if phase == "Result" and results[index] then
				selected = index
				render()
			end
		end)
	end
	view.PlateUpgrade.Activated:Connect(function()
		if state.Equipped and canUpgrade(state.Equipped) then
			Remotes.SoulRequest:FireServer("Upgrade", state.Equipped)
		end
	end)
	view.Actions[1].Activated:Connect(function()
		roll(1)
	end)
	view.Actions[2].Activated:Connect(function()
		roll(banner.MultiCount)
	end)
	view.Actions[3].Activated:Connect(function()
		local result = results[selected]
		if phase ~= "Result" or result == nil then
			return
		end
		equip(result.SoulId, view.Center)
	end)
	view.Actions[4].Activated:Connect(function()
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
	view.DetailsButton.Activated:Connect(function()
		if not isBusy() then
			ShopController:ShowSoulOdds(frame)
		end
	end)
	view.EquipmentTab.Activated:Connect(function()
		local panel = lobbyGui("EquipmentGui", "EquipmentFrame")
		if panel then
			TabSlide.go(frame, panel)
		end
	end)
	view.CloseButton.Activated:Connect(function()
		frame.Visible = false
	end)
	frame:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		SoulScreenView.layout(gui)
		renderSlots()
	end)
	SoulScreenView.layout(gui)
	-- Menü düğmesi ekranı her yerde açar; bölgeye girince de açılır (Util/LobbyZones).
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	LobbyZones.watch("zone_gacha", frame, true)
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
		TicketButtons = view.Actions[1].Visible and view.Actions[2].Visible,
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
	if ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
		return
	end
	-- PreloadAsync düz ID metnini görsel olarak yüklemez: ImageLabel gerekir. İndirilen görsel ekranda hiç
	-- çizilmezse ilk açılışta yine geç gelir; bu yüzden etiketler köşede 1 piksel, neredeyse saydam durur.
	local screen = UiBuild.make("ScreenGui", { Name = "PreloadGui", ResetOnSpawn = false, DisplayOrder = -100 })
	local labels: { Instance } = {}
	local function add(id: string)
		if id ~= "" then
			local label = UiBuild.make("ImageLabel", {
				BackgroundTransparency = 1,
				Image = id,
				ImageTransparency = 0.99,
				Size = UDim2.fromOffset(1, 1),
			}, screen)
			table.insert(labels, label)
		end
	end
	for _, id in SETTINGS.Images do
		add(id)
	end
	for _, soul in Config.Souls do
		add(soul.IconAssetId)
	end
	-- Run'da lobi ekranları açılmaz: görseller bellekte tutulmaz.
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		if ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
			screen:Destroy()
		end
	end)
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	ContentProvider:PreloadAsync(labels)
end

return GachaController
