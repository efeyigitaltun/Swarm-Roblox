--!strict
-- Sandık Açma ekranı (lobide; Sandık Açma bölgesine girince ya da rehberden açılır). Ortadaki sandık seçilidir;
-- "Aç" bir tane, "Hepsini aç" bütün sandıkları açar. Ne çıktığına sunucu karar verir: EquipmentState'in Opened
-- parçası gelince açılış animasyonu oynar (sandık düşer, zıplar, kapağı açılır, eşya fırlar). Dokununca geçilir.
-- Sıradan, Nadir, Destansı ve Efsanevi'nin kendi açılış sahnesi vardır (Util/ChestScene); diğerleri buradaki ortak açılışla açılır.
-- Parçalar: Util/ChestView (ChestGui > ChestFrame > ScreenFrame). Oyuncunun "ChestWindowOpen" niteliği ekranın açık
-- olduğunu bildirir (rehber).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(ReplicatedStorage.Shared.Progression.Equipment)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local ChestArt = require(script.Parent.Parent.Util.ChestArt)
local ChestScene = require(script.Parent.Parent.Util.ChestScene)
local ChestView = require(script.Parent.Parent.Util.ChestView)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

type Drop = {
	Id: string,
	Rarity: string,
	Level: number,
	Seed: number,
	Copies: number, -- çıktıktan sonra kaç tane var
	Weapon: boolean, -- Id bir silah
	Sold: boolean,
	Gold: number, -- satıldıysa altını
}
type Opened = { Opened: number, Sold: number, Gold: number, Chest: string?, Items: { Drop } }

local ChestController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local view: ChestView.View
local root: Frame
local order = Chests.Order()
local counts: { [string]: number } = {}
local autoSell: string? = nil -- bu nadirliğin altındakiler satılır (sunucudaki AutoSellBelow)
local equipped: { [number]: boolean } = {}
local owned: { [number]: number } = {} -- item Seed'i -> yedek kopyası
local firstSold = false -- sonuç ekranındaki eşya oradan satıldı
local loaded = false

-- Otomatik satış seçenekleri: "Sıradan" = sıradanlar satılır, yani sınır bir üst sandık nadirliği.
local AUTO_BELOW: { string } = { "None" }
local AUTO_SHOWN: { string } = { "None" }
for index = 2, #order do
	table.insert(AUTO_SHOWN, Config.Chests.Types[order[index - 1]].Rarity)
	table.insert(AUTO_BELOW, Config.Chests.Types[order[index]].Rarity)
end

-- Sahne: seçili sandık ortada, diğerleri yanlarda (x, y: sandığın durduğu yer, ölçek).
local SEATS = {
	[-2] = { 237, 545, 0.46 },
	[-1] = { 480, 585, 0.58 },
	[0] = { 960, 628, 1 },
	[1] = { 1440, 585, 0.58 },
	[2] = { 1683, 545, 0.46 },
}
local OPEN_Y, OPEN_SCALE = 800, 1.18 -- açılışta sandığın yeri ve boyu
local AWAY = 1100 -- açılışta yandaki sandıklar bu kadar dışarı kayar
local SETTLE = 9 -- sandıkların yerine oturma hızı
local UNIT = ChestView.UNIT

local current = 3
local places: { { number } } = {} -- sandıkların o anki x, y, ölçeği
local mode: "Idle" | "Open" | "Result" = "Idle"
local clock = 0 -- açılış süresi
local spin = 0
local result: Opened? = nil
local jumps, openAt, endAt = 2, 2, 3.5
local popped = false
local openingSound: string? = nil -- çalan açılış sesi (sahnesi olan sandıklar)
local preloaded, legendaryPreloaded = false, false
local COINS = 20 -- sahnesi olan sandıktan saçılan altın (gem saçılmaz)
local particles: { { X: number, Y: number, Spin: number, Delay: number } } = {}
local connection: RBXScriptConnection? = nil

local function rarityOf(index: number): string
	return Config.Chests.Types[order[index]].Rarity
end

-- Animasyon hesapları -------------------------------------------------------------------------
local function part(time: number, from: number, to: number): number
	return math.clamp((time - from) / (to - from), 0, 1)
end
local function easeOut(k: number): number
	return 1 - (1 - k) ^ 3
end
local function easeBack(k: number): number
	return 1 + 2.7 * (k - 1) ^ 3 + 1.7 * (k - 1) ^ 2
end
local function bounce(k: number): number
	local n = 7.5625
	if k < 1 / 2.75 then
		return n * k * k
	elseif k < 2 / 2.75 then
		k -= 1.5 / 2.75
		return n * k * k + 0.75
	elseif k < 2.5 / 2.75 then
		k -= 2.25 / 2.75
		return n * k * k + 0.9375
	end
	k -= 2.625 / 2.75
	return n * k * k + 0.984375
end

-- Seçme ekranı --------------------------------------------------------------------------------
local function total(): number
	local sum = 0
	for _, id in order do
		sum += counts[id] or 0
	end
	return sum
end

local function setInk(label: TextLabel, rarity: string)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = DesignKit.TILE_COLORS[rarity].Ink
	end
end

local function renderDrops(rarity: string)
	local odds = Chests.ItemOdds(order[current])
	for index, card in view.Drops do
		local item = odds[index]
		card.Tile.Frame.Visible = item ~= nil
		if item then
			ChestView.setItem(card, item.Id, rarity)
			-- Sığmayanların sayısı son kutuda yazar.
			local hidden = #odds - #view.Drops
			card.Label.Text = if index == #view.Drops and hidden > 0
				then `+{hidden + 1}`
				else Text.Format("UI.Gacha.Percent", string.format("%.3g", item.Percent))
			card.Icon.ImageTransparency = if index == #view.Drops and hidden > 0 then 0.55 else 0
		end
	end
end

local function render()
	view.Screen.Title.Text = Text.Get("UI.Chest.Title")
	view.Gold.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	local rarity, count, all = rarityOf(current), counts[order[current]] or 0, total()
	for index, seat in view.Seats do
		seat.Name.Text = Text.Get(`Rarity.{rarityOf(index)}`)
		seat.Count.Text = `x{counts[order[index]] or 0}`
	end
	view.Name.Text = Text.Format("UI.Chest.Name", Text.Get(`Rarity.{rarity}`))
	setInk(view.Name, rarity)
	view.Count.Text = if count > 0 then Text.Format("UI.Chest.Count", count) else Text.Get("UI.Chest.None")
	view.Open.Text = Text.Get("UI.Chest.Open")
	view.OpenAll.Text = Text.Format("UI.Equipment.OpenAll", all)
	DesignKit.setEnabled(view.Open, count > 0)
	DesignKit.setEnabled(view.OpenAll, all > 0)
	local weapons = {}
	for _, odds in Chests.WeaponOdds(order[current]) do
		local percent = Text.Format("UI.Gacha.Percent", string.format("%.3g", odds.Percent))
		table.insert(weapons, `{Text.Get(`Rarity.{odds.Rarity}`)} {percent}`)
	end
	local amounts = {}
	for index, chance in Chests.WeaponChances(order[current]) do
		local percent = Text.Format("UI.Gacha.Percent", string.format("%.3g", chance))
		table.insert(amounts, Text.Format("UI.Chest.WeaponCount", index, percent))
	end
	view.DropTitle.Text = Text.Format("UI.Chest.Drop", Text.Get(`Rarity.{rarity}`))
	view.WeaponTitle.Text = `{table.concat(amounts, ", ")}  ·  {table.concat(weapons, ", ")}`
	renderDrops(rarity)
	view.AutoTitle.Text = Text.Get("UI.Chest.AutoSell")
	local selected = 1
	for index, below in AUTO_BELOW do
		if below == autoSell then
			selected = index
		end
	end
	for index, option in view.Auto do
		local shown = AUTO_SHOWN[index]
		option.Label.Text = Text.Get(if shown == "None" then "UI.Chest.AutoSellOff" else `Rarity.{shown}`)
		option.Select.Visible = index == selected
		option.Tile.Shade.Visible = index ~= selected
	end
	view.AutoHint.Text = if selected == 1
		then Text.Get("UI.Chest.AutoSellNone")
		else Text.Format("UI.Chest.AutoSellHint", Text.Get(`Rarity.{AUTO_SHOWN[selected]}`))
	view.Rays.ImageColor3 = DesignKit.TILE_COLORS[rarity].Top
end

-- Sonuç ---------------------------------------------------------------------------------------
-- Çıkan eşyanın ya da silahın adı; birden çoksa toplam adediyle.
local function dropName(drop: Drop): string
	local config: any = if drop.Weapon then Config.Weapons[drop.Id] else Config.Items[drop.Id]
	local name = if config then Text.Get(config.DisplayNameKey) else drop.Id
	return if drop.Copies > 1 and not drop.Sold then `{name} x{drop.Copies}` else name
end

local function renderActions()
	local opened = result
	local first = opened and opened.Items[1]
	if first == nil then
		return
	end
	local spare = owned[first.Seed]
	local here = spare ~= nil and not firstSold
	view.Equip.Visible = not first.Sold
	view.Equip.Text = Text.Get(if equipped[first.Seed] then "UI.Equipment.Equipped" else "UI.Equipment.Equip")
	DesignKit.setEnabled(view.Equip, spare ~= nil and not equipped[first.Seed])
	local price = Equipment.CopyValue(first.Rarity :: any)
	local sold = first.Sold or not here
	view.Sell.Text = Text.Format(if sold then "UI.Chest.SoldFor" else "UI.Chest.SellFor", DesignKit.number(price))
	DesignKit.setEnabled(view.Sell, not sold and ((spare or 0) > 0 or not equipped[first.Seed]))
	view.Again.Text = Text.Get("UI.Chest.Again")
	DesignKit.setEnabled(view.Again, (counts[order[current]] or 0) > 0)
	view.Back.Text = Text.Get("UI.Chest.Back")
end

local function renderResult()
	local opened = result
	local first = opened and opened.Items[1]
	if opened == nil or first == nil then
		return
	end
	ChestView.setIcon(view.Item, first.Id)
	view.ItemName.Text = dropName(first)
	setInk(view.ItemName, first.Rarity)
	DesignKit.setTag(view.Rarity, first.Rarity)
	view.RarityLabel.Text = Text.Get(`Rarity.{first.Rarity}`)
	local stats: { { Stat: string, Value: number } } = {}
	for stat, value in Equipment.Stats(first :: any) :: any do
		table.insert(stats, { Stat = stat, Value = value })
	end
	table.sort(stats, function(a, b)
		return a.Stat < b.Stat
	end)
	for index, chip in view.Stats do
		local stat = stats[index]
		chip.Frame.Visible = stat ~= nil
		if stat then
			chip.Name.Text = Text.Get(`Stat.{stat.Stat}`)
			chip.Value.Text = StatText.Value(stat.Stat, stat.Value)
		end
	end
	local extras = math.min(#opened.Items - 1, #view.Extras)
	view.ExtraTitle.Text = Text.Get("UI.Chest.Extra")
	for index, card in view.Extras do
		local item = if index <= extras then opened.Items[index + 1] else nil
		card.Tile.Frame.Visible = item ~= nil
		if item then
			ChestView.setItem(card, item.Id, item.Rarity)
			card.Tile.Frame.Position = UDim2.fromOffset(960 + (index - (extras + 1) / 2) * 108 - 46, 972)
			card.Tile.Shade.Visible = item.Sold
		end
	end
	view.SkipHint.Text = Text.Get("UI.Chest.Skip")
	renderActions()
end

local MULTI_COLUMNS, MULTI_X, MULTI_Y = 9, 166, 206
local function renderMulti(opened: Opened)
	view.MultiTitle.Text = Text.Format("UI.Chest.Opened", opened.Opened)
	view.MultiDone.Text = Text.Get("UI.Chest.Done")
	view.MultiNote.Text = if opened.Sold > 0
		then Text.Format("UI.Equipment.AutoSold", opened.Sold, DesignKit.number(opened.Gold))
		else Text.Get("UI.Chest.Kept")
	local items = opened.Items
	local lines = math.ceil(#items / MULTI_COLUMNS)
	local top = math.max((640 - lines * MULTI_Y) / 2, 14)
	view.MultiList.CanvasSize = UDim2.fromOffset(0, top + lines * MULTI_Y)
	for index = 1, math.max(#items, #view.MultiCards) do
		local item = items[index]
		local card = ChestView.multiCard(view, index)
		card.Tile.Frame.Visible = item ~= nil
		if item then
			local line, column = (index - 1) // MULTI_COLUMNS, (index - 1) % MULTI_COLUMNS
			local count = math.min(MULTI_COLUMNS, #items - line * MULTI_COLUMNS)
			ChestView.setItem(card, item.Id, item.Rarity)
			card.Tile.Frame.Position = UDim2.fromOffset(765 + (column - count / 2) * MULTI_X + 10, top + line * MULTI_Y)
			card.Label.Text = dropName(item)
			if card.Sold and card.SoldLabel then
				card.Sold.Visible = item.Sold
				card.SoldLabel.Text = `+{DesignKit.number(item.Gold)}`
			end
		end
	end
end

-- Açılış --------------------------------------------------------------------------------------
local function stopSound()
	if openingSound then
		Sfx.Stop(openingSound)
		openingSound = nil
	end
end

local function backToIdle()
	stopSound()
	mode, clock, result = "Idle", 0, nil
	view.Opening.Visible = false
	view.Multi.Visible = false
	view.Idle.Visible = true
	render()
end

local function startOpening(opened: Opened)
	local chest = opened.Chest
	local index = if chest then table.find(order, chest) else nil
	if index == nil or #opened.Items == 0 then
		return
	end
	-- Toplu açılışta sahnede en iyi sandık ve en iyi eşya görünür.
	if opened.Opened > 1 then
		table.sort(opened.Items, function(a: Drop, b: Drop)
			local ra, rb = Equipment.Rank(a.Rarity :: any), Equipment.Rank(b.Rarity :: any)
			if ra ~= rb then
				return ra > rb
			elseif a.Seed ~= b.Seed then
				return a.Seed > b.Seed -- silahın Seed'i 0: aynı nadirlikte eşya önce
			end
			return if a.Id ~= b.Id then a.Id < b.Id else a.Copies > b.Copies
		end)
	end
	current, result, firstSold = index, opened, false
	jumps = if index <= 2 then 2 elseif index <= 4 then 3 else 4
	openAt = 1.05 + jumps * 0.55
	endAt = openAt + 1.5
	stopSound()
	local rarity = rarityOf(index)
	if ChestScene.has(rarity) then
		openAt = ChestScene.openAt(rarity)
		endAt = openAt + ChestScene.RESULT_TIME
		local sound = Config.Sounds.ChestOpenings[rarity]
		local config = if sound then Config.Sounds.Sounds[sound] else nil
		if config and config.Id ~= "" then
			openingSound = sound
			Sfx.Play(sound)
		end
	end
	mode, clock, popped = "Open", 0, false
	for i = 1, ChestView.PARTICLES do
		local angle = math.random() * math.pi
		particles[i] = {
			X = math.cos(angle) * (1.2 + math.random() * 2.6),
			Y = 6 + math.random() * 4.5,
			Spin = math.random(-9, 9),
			Delay = math.random() * 0.18,
		}
	end
	render()
	view.Idle.Visible = false
	view.Multi.Visible = false
	view.Opening.Visible = true
	renderResult()
	if opened.Opened > 1 then
		renderMulti(opened)
	end
end

-- Beliren parça: büyükten yerine oturur.
local function reveal(object: GuiObject, delay: number)
	object.Visible = mode ~= "Idle" and clock >= openAt + delay
end

local function drawSeats(delta: number)
	local settle = 1 - math.exp(-delta * SETTLE)
	local busy = mode ~= "Idle"
	local rarity = rarityOf(current)
	local leave = if busy then easeOut(part(clock, 0, 0.35)) else 0
	if busy and not ChestScene.covered(rarity, clock) then
		leave, busy = 0, false -- yelpaze ekranı kapatana kadar seçme düzeni yerinde kalır
	elseif busy and ChestScene.fullScreen(rarity) then
		leave = 1
	end
	for index, seat in view.Seats do
		local offset = (index - current + 7) % 5 - 2
		local target = SEATS[offset]
		local place = places[index]
		local on = offset == 0
		local goalY = if busy and on then OPEN_Y else target[2]
		local goalScale = if busy and on then OPEN_SCALE else target[3]
		place[1] += (target[1] - place[1]) * settle
		place[2] += (goalY - place[2]) * settle
		place[3] += (goalScale - place[3]) * settle
		local side = if offset < 0 then -1 elseif offset > 0 then 1 else 0
		seat.Frame.Position = UDim2.fromOffset(place[1] + side * leave * AWAY, place[2])
		seat.Scale.Scale = place[3]
		seat.Frame.Visible = on or leave < 1
		seat.Frame.ZIndex = 3 - math.abs(offset)
		seat.Labels.Visible = not on and not busy
		seat.Labels.ZIndex = 4
		seat.Labels.Position = UDim2.fromOffset(place[1], place[2] + 28 * place[3] + 8)
		if not on then
			seat.Chest.Position = UDim2.fromOffset(320, ChestView.SEAT_H)
			seat.Chest.Rotation = 0
			seat.Chest.Visible, seat.Stand.Visible = true, true
			ChestView.setFrame(seat.Chest, rarityOf(index), 1, ChestView.SEAT_W, ChestView.SEAT_H)
			ChestArt.setStand(seat.Stand, rarityOf(index), ChestView.SEAT_H, 0)
		end
	end
end

-- Kendi sahnesi olan sandığın açılışı (Util/ChestScene).
local function drawScene(rarity: string)
	local seat, place = view.Seats[current], places[current]
	local pose = ChestScene.draw(view.Scene, rarity, clock, spin)
	if ChestScene.covered(rarity, clock) then
		local settle = if ChestScene.fullScreen(rarity) then 1 else easeOut(part(clock, 0, 0.5))
		place[1] += (pose.Center - place[1]) * settle
		place[2] += (pose.Ground - place[2]) * settle
		place[3] += (pose.Scale - place[3]) * settle
		seat.Frame.Position = UDim2.fromOffset(place[1], place[2])
		seat.Scale.Scale = place[3]
	end
	local down = pose.Down / place[3]
	ChestArt.setFrame(seat.Chest, rarity, pose.Frame, pose.Sx, pose.Sy)
	seat.Chest.Position = UDim2.fromOffset(320 + pose.X, ChestView.SEAT_H - pose.Y + down)
	seat.Chest.Rotation = pose.Tilt
	seat.Chest.Visible = pose.Shown
	seat.Chest.ImageColor3 = pose.Tint
	seat.Stand.Visible = pose.Stand
	ChestArt.setStand(seat.Stand, rarity, ChestView.SEAT_H, down)
	seat.Frame.Visible = pose.Down < 900
	view.Idle.Visible = not ChestScene.covered(rarity, clock)
end

-- Destansı ve Efsanevi sahne ekranı kaplar: başlık, para ve kapatma düğmesi o sırada gizlenir.
local function setHeader(shown: boolean)
	view.Screen.Header.Visible = shown
	view.Screen.Money.Visible = shown
	view.Screen.Close.Visible = shown
end

-- Efsanevi açılışın görselleri o sandık ilk seçilince indirilir.
local function preloadLegendary()
	if legendaryPreloaded then
		return
	end
	legendaryPreloaded = true
	task.spawn(function()
		ContentProvider:PreloadAsync(ChestScene.preloadLegendary(view.Scene))
	end)
end

local function drawChest()
	local seat = view.Seats[current]
	local rarity = rarityOf(current)
	local own = ChestScene.has(rarity)
	view.Rays.Visible = not own
	setHeader(mode == "Idle" or not ChestScene.fullScreen(rarity) or not ChestScene.covered(rarity, clock))
	if own and mode ~= "Idle" then
		view.Dark.BackgroundTransparency = 1
		view.Flash.BackgroundTransparency = 1
		drawScene(rarity)
		return
	elseif own then
		if rarity == "Legendary" then
			preloadLegendary()
		end
		ChestScene.idle(view.Scene, rarity, spin)
	else
		ChestScene.hide(view.Scene)
	end
	seat.Chest.Visible, seat.Stand.Visible = true, true
	seat.Chest.ImageColor3 = Color3.new(1, 1, 1)
	local time = clock
	local y, sx, sy, tilt, glow, flash, pose = 0, 1, 1, 0, 0, 0, 1
	if mode == "Idle" then
		y = math.abs(math.sin(spin * 1.7)) * 0.06
	else
		-- Yukarıdan düşer ve yere çarpınca ezilir.
		y = (1 - bounce(part(time, 0.12, 0.75))) * 6.5
		local impact = part(time, 0.36, 0.62)
		if impact > 0 and impact < 1 then
			sy, sx = 1 - 0.22 * math.sin(impact * math.pi), 1 + 0.14 * math.sin(impact * math.pi)
		end
		-- Giderek güçlenen zıplamalar: kapak aralanır, ışık artar.
		for jump = 1, jumps do
			local from = 1.05 + (jump - 1) * 0.55
			local k, power = part(time, from, from + 0.42), jump / jumps
			if k > 0 and k < 1 then
				local wave = math.sin(k * math.pi)
				tilt = math.sin(k * math.pi * 6) * 5 * power * wave
				y += wave * 0.32 * power
				sy *= 1 + 0.09 * wave
				glow = math.max(glow, power * wave * 0.8)
				pose = if wave * power > 0.3 then 2 else pose
			elseif k >= 1 then
				glow = math.max(glow, 0.18 * power)
			end
		end
		local crouch = part(time, openAt - 0.16, openAt)
		if crouch > 0 and crouch < 1 then
			sy, sx = sy * (1 - 0.2 * crouch), sx * (1 + 0.12 * crouch)
		end
		if time >= openAt then
			local k = part(time, openAt, openAt + 0.5)
			local stretch = math.sin(math.min(k * 1.6, 1) * math.pi)
			pose = if time < openAt + 0.07 then 3 else 4
			sy, sx = 1 + 0.16 * stretch, 1 - 0.08 * stretch
			glow, flash = 1, 1 - k
		end
	end
	-- Eşya çıktıktan sonra sandık aşağı çekilir.
	local gone = if mode == "Idle" then 0 else part(time, openAt + 0.45, openAt + 1.05)
	local down = gone ^ 3 * 900
	ChestView.setFrame(seat.Chest, rarity, pose, ChestView.SEAT_W * sx, ChestView.SEAT_H * sy)
	if pose >= 3 and ChestArt.isNew(rarity) then
		ChestArt.setFrame(seat.Chest, rarity, ChestArt.lidFrame(rarity, time - openAt), sx, sy)
	end
	seat.Chest.Position = UDim2.fromOffset(320, ChestView.SEAT_H - y * UNIT + down)
	seat.Chest.Rotation = tilt
	ChestArt.setStand(seat.Stand, rarity, ChestView.SEAT_H, down)
	seat.Frame.Visible = gone < 1

	local lift = if mode == "Idle" then 0 else easeOut(part(time, openAt + 0.35, openAt + 1))
	view.Rays.Rotation = spin * (if mode == "Idle" then 7 else 22) % 360
	view.Rays.Position = UDim2.fromOffset(960, if mode == "Idle" then 470 else 560 - 210 * lift)
	view.Rays.ImageTransparency = if mode == "Idle" then 0.6 else 0.88 - glow * 0.68
	view.Dark.BackgroundTransparency = if mode == "Idle" then 1 else 1 - part(time, 0, 0.35) * 0.62 * (1 - 0.3 * glow)
	view.Flash.BackgroundTransparency = 1 - flash ^ 1.5
end

local function drawResult()
	if mode == "Idle" then
		return
	end
	local time = clock
	local rarity = rarityOf(current)
	local own = ChestScene.has(rarity)
	local wave = part(time, openAt, openAt + 0.7)
	local size = 60 + easeOut(wave) * 1300
	view.Ring.Size = UDim2.fromOffset(size, size)
	view.RingStroke.Transparency = if wave > 0
			and wave < 1
			and (not own or rarity == "Common")
		then 0.35 + wave * 0.65
		else 1
	for index, coin in view.Particles do
		local move = particles[index]
		local age = time - openAt - move.Delay
		coin.Visible = age > 0 and age < 2 and (not own or (index <= COINS and index % 3 ~= 0))
		if coin.Visible then
			coin.Position = UDim2.fromOffset(960 + move.X * age * UNIT, 560 - (move.Y * age - 6.8 * age * age) * UNIT)
			coin.Rotation = move.Spin * age * 40
		end
	end
	local multi = result ~= nil and result.Opened > 1
	local done = mode == "Result"
	local out = part(time, openAt + (if own then 0.3 else 0.12), openAt + 0.95)
	view.Item.Visible = out > 0 and not (multi and done)
	if out > 0 then
		local grow = 0.12 + 0.88 * easeBack(out)
		view.Item.Size = UDim2.fromOffset(380 * grow, 380 * grow)
		view.Item.Rotation = if own then 0 else (1 - easeOut(out)) * -540
		view.Item.Position =
			UDim2.fromOffset(960, 350 + (1 - easeBack(out)) * 250 + (if out >= 1 then math.sin(spin * 2) * 7 else 0))
	end
	local single = not (multi and done)
	local late = if own then 0.22 else 0
	reveal(view.Rarity, if single then 0.8 + late else math.huge)
	reveal(view.ItemName, if single then 0.92 + late else math.huge)
	reveal(view.StatsFrame, if single then 1.08 + late else math.huge)
	view.Actions.Visible = done and not multi
	local extras = done and not multi and result ~= nil and #result.Items > 1
	view.ExtraTitle.Visible = extras
	for index, card in view.Extras do
		card.Tile.Frame.Visible = extras and result ~= nil and result.Items[index + 1] ~= nil
	end
	view.SkipHint.Visible = mode == "Open" and time > 0.4
	view.Skip.Visible = mode == "Open"
	if multi and done and not view.Multi.Visible then
		view.Multi.Visible = true
	end
	if view.Multi.Visible then
		for index, card in view.MultiCards do
			local k = part(time, endAt + (index - 1) * 0.04, endAt + (index - 1) * 0.04 + 0.3)
			card.Scale.Scale = if k <= 0 then 0.001 else easeBack(k)
		end
	end
end

local function step(delta: number)
	spin += delta
	if mode ~= "Idle" then
		clock += delta
		if not popped and clock >= openAt then
			popped = true
			-- Açılış sesi zaten çalıyorsa kapak sesi onun içindedir.
			if openingSound == nil then
				Sfx.Play(Config.Sounds.ChestSounds[rarityOf(current)] or "ChestOpen")
			end
		end
		if mode == "Open" and clock >= endAt then
			mode = "Result"
			renderActions()
		end
	end
	drawSeats(delta)
	drawChest()
	drawResult()
end
ChestController.Step = step -- test için

-- Durum ---------------------------------------------------------------------------------------
local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Items) ~= "table" then
		return
	end
	counts = if type(payload.Chests) == "table" then payload.Chests else {}
	autoSell = if type(payload.AutoSell) == "string" then payload.AutoSell else nil
	table.clear(owned)
	table.clear(equipped)
	for _, item in payload.Items do
		owned[item.Seed] = item.Copies
	end
	for _, seed in payload.Equipped or {} do
		equipped[seed] = true
	end
	-- İlk açılışta en iyi dolu sandık seçili gelir.
	if not loaded then
		loaded = true
		for index, id in order do
			if (counts[id] or 0) > 0 then
				current = index
			end
		end
	end
	local opened = payload.Opened
	if type(opened) == "table" and type(opened.Items) == "table" and root.Visible then
		startOpening(opened)
	elseif mode == "Idle" then
		render()
	else
		renderActions()
	end
end

-- Sahnenin görselleri ekran ilk açılınca indirilir, açılış sırasında parça parça gelmesin.
local function preload()
	if preloaded then
		return
	end
	preloaded = true
	task.spawn(function()
		ContentProvider:PreloadAsync(ChestScene.preload(view.Scene))
	end)
end

local function onVisible()
	localPlayer:SetAttribute("ChestWindowOpen", root.Visible)
	if root.Visible then
		preload()
		backToIdle()
		if connection == nil then
			connection = RunService.RenderStepped:Connect(step)
		end
	elseif connection then
		connection:Disconnect()
		connection = nil
		stopSound()
	end
end

local function choose(index: number)
	if mode == "Idle" then
		current = (index - 1) % #order + 1
		render()
	end
end

local function request(action: string, value: any?)
	Remotes.EquipmentRequest:FireServer(action, value)
end

local function openCurrent()
	if (counts[order[current]] or 0) > 0 and mode ~= "Open" then
		request("OpenOne", order[current])
	end
end

local function bind()
	gui = UiBuild.screen("ChestGui", {}, function(screen)
		local rarities = {}
		for index in order do
			rarities[index] = rarityOf(index)
		end
		view = ChestView.build(screen, rarities, AUTO_SHOWN)
	end)
	root = view.Screen.Root
	for index in order do
		local place = SEATS[(index - current + 7) % 5 - 2]
		places[index] = { place[1], place[2], place[3] }
	end
	FullScreen.Bind(gui, root)
	LobbyZones.watch("zone_chests", root, true)
	root:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	view.Screen.Close.Activated:Connect(function()
		root.Visible = false
	end)
	for index, seat in view.Seats do
		seat.Hit.Activated:Connect(function()
			if index == current then
				openCurrent()
			else
				choose(index)
			end
		end)
	end
	view.Previous.Activated:Connect(function()
		choose(current - 1)
	end)
	view.Next.Activated:Connect(function()
		choose(current + 1)
	end)
	view.Open.Activated:Connect(openCurrent)
	view.Again.Activated:Connect(openCurrent)
	view.OpenAll.Activated:Connect(function()
		if mode == "Idle" and total() > 0 then
			request("OpenAll")
		end
	end)
	for index, option in view.Auto do
		option.Button.Activated:Connect(function()
			request("AutoSell", AUTO_BELOW[index])
		end)
	end
	view.Skip.Activated:Connect(function()
		if clock < openAt then
			stopSound()
		end
		clock = if clock < openAt then openAt - 0.01 else math.max(clock, endAt)
	end)
	view.Back.Activated:Connect(backToIdle)
	view.MultiDone.Activated:Connect(backToIdle)
	local function onItem(action: string)
		local first = result and result.Items[1]
		local spare = if first then owned[first.Seed] else nil
		if first == nil or mode ~= "Result" or spare == nil then
			return
		end
		if action == "Sell" then
			if firstSold or (spare == 0 and equipped[first.Seed]) then
				return
			end
			firstSold = true
			request(if spare > 0 then "SellCopy" else "Sell", first.Seed)
			renderActions()
		elseif not equipped[first.Seed] then
			request(action, first.Seed)
			if action == "Equip" then
				local config = Config.Items[first.Id]
				Sfx.Play((config and Config.Sounds.EquipSounds[config.Slot]) or "EquipItem")
			end
		end
	end
	view.Equip.Activated:Connect(function()
		onItem("Equip")
	end)
	view.Sell.Activated:Connect(function()
		onItem("Sell")
	end)
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		root.Visible = false
	end
end

-- Test için: ekranın görünen hali.
function ChestController.GetState(_self: typeof(ChestController)): { [string]: any }
	return {
		Enabled = gui.Enabled,
		Mode = mode,
		Chest = view.Name.Text,
		Count = view.Count.Text,
		AutoSell = view.AutoHint.Text,
		Result = if result then `{view.ItemName.Text} ({view.RarityLabel.Text})` else "-",
	}
end

function ChestController:Init()
	bind()
	render()
	Remotes.EquipmentState.OnClientEvent:Connect(onState)
	Text.OnChanged(function()
		render()
		renderResult()
	end)
	localPlayer:GetAttributeChangedSignal("Gold"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function ChestController:Start() end

return ChestController
