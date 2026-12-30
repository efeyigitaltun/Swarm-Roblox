--!strict
-- Lobi odası ekranı. Boş odaya giren lider ya da tek oyuncu odanın sahibi olur; sunucu ona RoomState gönderir ve bu
-- ekran açılır. Sahip haritayı ve zorluğu seçer, "Başlat"a basar; geri sayım bitince geçiş oynar ve run'a gidilir.
-- Odadaki diğerlerinde ekran geri sayım başlayınca açılır, sahip iptal edince kapanır; seçim ve İptal onlarda yoktur.
-- Odadan çıkınca sunucu nil gönderir, ekran kapanır. Yürüyüş kilitlenmez: oyuncu ekran
-- açıkken de odadan çıkabilir; kapatırsa odada kalır (çıkıp girince yeniden açılır).
-- Seçenekler sadece gösterilir; sunucu her seçimi doğrular (zorluk odadakilerin hepsinde açık olmalı).
-- Parçalar: Util/RoomView (RoomGui > RoomFrame > ScreenFrame), oyuncular Util/TeamStage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local RoomView = require(script.Parent.Parent.Util.RoomView)
local TeamStage = require(script.Parent.Parent.Util.TeamStage)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

type RoomState = {
	Room: string,
	Map: string,
	Difficulty: string,
	Allowed: { string },
	Started: boolean,
	EndsAt: number?, -- geri sayımın bittiği an (sunucu saati)
	Owner: number,
	Players: { { UserId: number, Soul: string? } },
	Max: number,
}

local RoomController = {}

local localPlayer = Players.LocalPlayer :: Player
local view: RoomView.View
local root: Frame
local state: RoomState? = nil
local dismissed = false -- oyuncu ekranı kapattı; odadan çıkıp girince yeniden açılır
local leaving: number? = nil -- run'a gidiş geçişinin başladığı an
local connection: RBXScriptConnection? = nil
local clock = 0
local shownMap, shownMode, shownNumber = "", "", 0
local motes: { { X: number, Y: number, Speed: number, Sway: number } } = {}

local LEAVE_LIMIT = 15 -- sn; ışınlanma olmazsa geçiş kapanır
local HARD_FROM = 3 -- bu sıradaki zorluktan itibaren ekran kızarır
local PETAL, EMBER = Color3.fromRGB(255, 170, 224), Color3.fromRGB(255, 208, 110)

local function nameOf(userId: number): string
	if userId == localPlayer.UserId then
		return Text.Get("UI.Room.You")
	end
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "?"
end

local function invite()
	task.spawn(function()
		local ok, allowed = pcall(function()
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		if ok and allowed then
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end
	end)
end

local function renderBosses(current: RoomState)
	local waves = Config.Waves[Maps.Resolve(current.Map).WaveSet]
	local list = {}
	for _, entry in (waves and waves.Bosses) or {} do
		if entry.Difficulties == nil or table.find(entry.Difficulties, current.Difficulty :: any) then
			table.insert(list, entry.BossId)
		end
	end
	view.BossTitle.Text = Text.Get("UI.Room.Bosses")
	for index, card in view.Bosses do
		local boss = if list[index] then Config.Bosses[list[index]] else nil
		card.Tile.Frame.Visible = boss ~= nil
		if boss then
			local main = boss.Kind == "MainBoss"
			DesignKit.setTile(card.Tile, if main then "Red" elseif index == 1 then "Blue" else "Purple")
			DesignKit.setImage(card.Face, `ui_{boss.Id}`)
			card.Face.BackgroundTransparency = 1
			card.Name.Text = Text.Get(boss.DisplayNameKey)
			card.Tag.Visible = main
			card.TagLabel.Text = Text.Get("UI.Room.MainBoss")
		end
	end
end

local function render()
	local current = state
	local onRun = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	local owner = current ~= nil and current.Owner == localPlayer.UserId
	local shown = current ~= nil and (owner or current.Started) and not dismissed
	root.Visible = not onRun and (leaving ~= nil or shown)
	-- Rehber kutusu ekranın üstüne binmesin diye gizlenir (OnboardingController).
	localPlayer:SetAttribute("RoomWindowOpen", root.Visible)
	view.LeaveLabel.Text = Text.Get("UI.Room.Leaving")
	if current == nil then
		return
	end
	view.Screen.Title.Text = Text.Get("UI.Room.Title")
	local map = Maps.Resolve(current.Map)
	local mapName = Text.Get(map.NameKey)
	view.MapName.Text = mapName
	view.Seats.Text = Text.Format("UI.Room.Seats", #current.Players, current.Max)
	for _, card in view.Maps do
		local on = card.Id == map.Id
		card.Name.Text = Text.Get(card.NameKey)
		card.Select.Visible, card.Check.Visible = on, on
	end
	local modeName, modeIndex = "", 1
	for index, card in view.Modes do
		local open = table.find(current.Allowed, card.Mode.Id) ~= nil
		local on = card.Mode.Id == current.Difficulty
		card.Title.Text = Text.Get(card.Mode.NameKey)
		card.GoldLabel.Text = `x{card.Mode.Gold}`
		card.Gold.Visible, card.LockTag.Visible, card.Lock.Visible = open, not open, not open
		card.Tile.Shade.Visible = not open
		card.Face.ImageColor3 = if open then Color3.new(1, 1, 1) else Color3.fromRGB(105, 90, 130)
		card.Select.Visible = on
		card.Button.ZIndex = if on then 3 else 1
		local before = view.Modes[index - 1]
		if before then
			card.LockLabel.Text = Text.Format("UI.Room.Locked", Text.Get(before.Mode.NameKey))
		end
		if on then
			modeName, modeIndex = card.Title.Text, index
		end
	end
	renderBosses(current)
	view.Start.Text = Text.Get("UI.Room.Start")
	view.StartNote.Text = Text.Format("UI.Room.Pick", mapName, modeName)
	view.Cancel.Text = Text.Get("UI.Room.Cancel")
	local counting = current.Started or leaving ~= nil
	view.Choices.Visible = not counting
	view.Screen.Header.Visible = not counting
	-- Üye geri sayımı kapatabilir: telefonda yürüme düğmeleri geri gelir, odadan çıkabilir.
	view.Screen.Close.Visible = leaving == nil and not (counting and owner)
	view.Counting.Visible = current.Started and leaving == nil
	view.CountingNote.Text = view.StartNote.Text
	view.Cancel.Visible = owner
	view.Danger:SetAttribute("On", modeIndex >= HARD_FROM)

	if root.Visible then
		view.Stage:Open()
		view.Stage:SetMap(map.Id)
		-- Sahip hep birinci sırada.
		local members: { TeamStage.Member } = {}
		for _, entry in current.Players do
			local member = {
				UserId = entry.UserId,
				Soul = entry.Soul,
				Name = nameOf(entry.UserId),
				Leader = entry.UserId == current.Owner,
			}
			table.insert(members, if member.Leader then 1 else #members + 1, member)
		end
		view.Stage:Set(members, if counting then nil else Text.Get("UI.Room.Empty"))
		view.Stage:SetMotion(if leaving then "Gone" elseif counting then "Hop" else "Idle")
		if shownMap ~= current.Map or shownMode ~= current.Difficulty then
			view.Stage:Cheer()
			shownMap, shownMode = current.Map, current.Difficulty
		end
		for _, slot in view.Stage.Slots do
			slot.Tag.Visible = slot.Tag.Visible and leaving == nil
		end
	end
end

local function stopLeaving()
	leaving = nil
	view.Leave.Visible, view.LeaveLabel.Visible = false, false
	render()
end

local function step(delta: number)
	clock += delta
	local current = state
	view.Stage:Step(delta)
	-- Harita görselleri yumuşak geçer ve yavaşça kayar.
	local mapId = if current then Maps.Resolve(current.Map).Id else ""
	local fade = math.min(delta * 3, 1)
	for id, scene in view.Scenes do
		local goal = if id == mapId then 0 else 1
		scene.ImageTransparency += (goal - scene.ImageTransparency) * fade
		scene.Position = UDim2.fromScale(0.5 + math.sin(clock * 0.14) * 0.015, 0.5)
	end
	local red = if view.Danger:GetAttribute("On") then 0.45 + math.sin(clock * 2.6) * 0.15 else 1
	view.Danger.ImageTransparency += (red - view.Danger.ImageTransparency) * fade
	-- Tapınakta düşen yapraklar, kalede yükselen kıvılcımlar.
	local falling = mapId == "map_moonlit_shrine"
	for index, mote in view.Motes do
		local move = motes[index]
		local way = (move.Y + clock * move.Speed) % 1
		local x = (move.X + (if falling then -way * 0.14 else math.sin(clock * 0.7 + index) * 0.01)) % 1
		mote.Position = UDim2.fromOffset(x * 1920, (if falling then way else 1 - way) * 1180 - 50)
		mote.ImageColor3 = if falling then PETAL else EMBER
		mote.ImageTransparency = 0.25 + way * 0.6
	end
	if current and current.Started and leaving == nil then
		local ends = current.EndsAt
		local remaining = if ends then ends - workspace:GetServerTimeNow() else Config.Lobby.Countdown
		local number = math.ceil(math.max(remaining, 0)) -- önce sınırla: ceil(-0.3) = -0, ekranda "-0" yazar
		if number ~= shownNumber then
			shownNumber = number
			view.Number.Text = tostring(number)
			view.NumberScale.Scale = 1.5
		end
		view.NumberScale.Scale += (1 - view.NumberScale.Scale) * math.min(delta * 12, 1)
	end
	local start = leaving
	if start then
		local k = math.clamp((clock - start - 0.3) / 1.3, 0, 1)
		view.Leave.Visible = k > 0
		view.WheelScale.Scale = k * k
		view.Wheel.Rotation = clock * 90 % 360
		view.LeaveLabel.Visible = k > 0.75
		if clock - start > LEAVE_LIMIT then
			state = nil -- ışınlanma olmadı; oda sürüyorsa sunucu yeni durumu gönderir
			stopLeaving()
		end
	end
end
RoomController.Step = step -- test için

local function onVisible()
	if root.Visible and connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	elseif not root.Visible and connection then
		connection:Disconnect()
		connection = nil
		view.Stage:Close()
	end
end

local function onState(received: RoomState?)
	local before = state
	if received == nil and before and before.Started and before.EndsAt then
		-- Geri sayım bitti: sunucu gruptakileri ışınlıyor. Yoksa oda kapandı (oyuncu çıktı).
		if before.EndsAt - workspace:GetServerTimeNow() < 0.5 and root.Visible then
			leaving = clock
			render()
			return
		end
	end
	if received then
		leaving = nil
		view.Leave.Visible, view.LeaveLabel.Visible = false, false
		-- Üyenin kapattığı geri sayım bir sonrakinde yeniden açılır; oda ona geçerse penceresi de açılır.
		local owner = received.Owner == localPlayer.UserId
		if (not owner and not received.Started) or (owner and before ~= nil and before.Owner ~= received.Owner) then
			dismissed = false
		end
	else
		dismissed = false
		shownMap, shownMode = "", ""
	end
	state = received
	render()
end

local function choose(mapId: string?, modeId: string?)
	local current = state
	if current and not current.Started then
		Remotes.RoomSelect:FireServer(current.Room, mapId or current.Map, modeId or current.Difficulty)
	end
end

local function start(on: boolean)
	local current = state
	if current then
		Remotes.RoomStart:FireServer(current.Room, on)
	end
end

local function bind()
	local gui = UiBuild.screen("RoomGui", {}, function(screen)
		view = RoomView.build(screen, invite)
	end)
	root = view.Screen.Root
	for index in view.Motes do
		motes[index] = {
			X = index * 0.137 % 1,
			Y = index * 0.291 % 1,
			Speed = 0.05 + index % 5 * 0.012,
			Sway = index,
		}
	end
	FullScreen.Bind(gui, root)
	root:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	view.Start.Activated:Connect(function()
		start(true)
	end)
	view.Cancel.Activated:Connect(function()
		start(false)
	end)
	view.Screen.Close.Activated:Connect(function()
		dismissed = true
		render()
	end)
	for _, card in view.Maps do
		card.Button.Activated:Connect(function()
			choose(card.Id, nil)
		end)
	end
	for _, card in view.Modes do
		card.Button.Activated:Connect(function()
			local current = state
			if current and table.find(current.Allowed, card.Mode.Id) then
				choose(nil, card.Mode.Id)
			end
		end)
	end
end

-- Test için: ekranın görünen hali.
function RoomController.GetState(_self: typeof(RoomController)): { [string]: any }
	local current = state
	return {
		Visible = root.Visible,
		Room = if current then current.Room else nil,
		Map = if current then current.Map else nil,
		Difficulty = if current then current.Difficulty else nil,
		Players = view.Seats.Text,
		Start = view.StartNote.Text,
		Counting = view.Counting.Visible,
		Leaving = leaving ~= nil,
	}
end

function RoomController:Init()
	bind()
	Remotes.RoomState.OnClientEvent:Connect(onState)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		if ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
			state = nil
			stopLeaving()
		end
		render()
	end)
	Text.OnChanged(render)
	render()
end

function RoomController:Start() end

return RoomController
