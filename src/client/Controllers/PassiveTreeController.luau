--!strict
-- Pasif ağaç penceresi (lobide). Düğümler Config/PassiveTree dallarından üretilir (Config/init): ortada
-- "Yetenek Ağacı", dört kol ve çapraz yan dallar. Her kademe kendi altıgenidir ve hepsi bitişiktir (çizgi yok).
-- Ağaç başta küçüktür: sadece açılmış, açılabilir ve onların bir sonrası ("?") görünür; açtıkça genişler
-- (Progression/PassiveTree.Visibility). Harita sürüklenir, tekerlek / iki parmakla yakınlaşır.
-- Durum sunucudan TreeState ile gelir; istemci sadece düğüm ID'si gönderir.
-- Parçaları Util/TreeView kurar (docs/UI-sozlesmesi.md): TreeGui > OpenButton, TreeFrame > ScreenFrame >
-- MapFrame > NodesFrame, DetailFrame, ArmsFrame (CenterButton), CloseButton. Düğümün "State" niteliği: "Owned" | "Available" | "Teaser".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local TreeView = require(script.Parent.Parent.Util.TreeView)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

-- Görsel sabitler (Kişi 3 değiştirebilir).
local ZOOM_START, ZOOM_MIN, ZOOM_MAX = 1, 0.42, 1.5
local WHEEL_STEP = 1.12
local DRAG_START = 8 -- piksel; bundan az kayan dokunuş tıklama sayılır
local GLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- Yüzde olarak gösterilen ağaç ödülleri (diğerleri düz sayı).
local PERCENT_PERKS: { [string]: boolean } = { BonusChestChance = true, FriendGoldBonus = true }

local PassiveTreeController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local view: TreeView.View
local nodes: { [string]: TreeView.Node } = {} -- görünen düğümler (ilk göründüğünde kurulur)
local unlocked: { string } = {}
local weaponSlots, soulSlots = 1, 1
local selected: string? = nil
local loaded = false -- ilk durum geldi mi (o ana kadar ses ve animasyon yok)
local isPhone = false

-- Harita: pan = ortadaki altıgenin haritadaki yeri (tasarım pikseli), windowScale = pencerenin ekrandaki ölçeği.
local zoom = ZOOM_START
local pan = Vector2.zero
local windowScale = 1
local dragged = false

-- Ekrandaki ad: "Hasar 7" (tek kademeli dalda numara yok).
local function nodeName(node: Types.PassiveTreeNode): string
	local name = Text.Get(node.NameKey)
	return if Tree.BranchTiers(node.Branch) > 1 then `{name} {node.Number}` else name
end

local function perkText(perk: string, value: number): string
	local shown = if PERCENT_PERKS[perk] then math.floor(value * 1000 + 0.5) / 10 else value
	return Text.Format(`UI.Tree.Perk.{perk}`, shown)
end

-- Statlar dışındaki ödülün açıklaması: "Run başına +1 kart yenileme" (statta boş, değeri satırda yazar).
local function effectText(node: Types.PassiveTreeNode): string
	for perk, value in node.Perks or {} do
		return perkText(perk, value)
	end
	return ""
end

-- Sadece değer ("+%14", "+1"): ödülün adı zaten dalın adıdır.
local function valueText(node: Types.PassiveTreeNode, times: number): string
	for stat, value in node.Stats or {} do
		return StatText.Value(stat, value * times)
	end
	for perk, value in node.Perks or {} do
		local total = value * times
		return if PERCENT_PERKS[perk]
			then "+" .. Text.Format("UI.Gacha.Percent", string.format("%g", math.floor(total * 1000 + 0.5) / 10))
			else string.format("+%g", total)
	end
	return `+{((node.WeaponSlots or 0) + (node.SoulSlots or 0)) * times}`
end

local function stateOf(id: string): string
	return Tree.Visibility(unlocked, id)
end

-- Bu daldan açılmış kademe sayısı.
local function ownedTiers(branch: string): number
	local count = 0
	for _, id in unlocked do
		local node = Tree.Node(id)
		if node and node.Branch == branch then
			count += 1
		end
	end
	return count
end

-- Harita ----------------------------------------------------------------------------------
local function applyMap()
	view.Canvas.Position = UDim2.fromOffset(pan.X, pan.Y)
	view.CanvasScale.Scale = zoom
	TreeView.setMapScale(zoom * windowScale)
end

-- Görünen altıgenlerin kapladığı alan; harita bunun dışına kaydırılamaz.
local function clampPan(target: Vector2): Vector2
	local minX, minY, maxX, maxY = 0, 0, 0, 0
	for id in nodes do
		local node = Tree.Node(id)
		if node then
			local at = TreeView.cell(node.Column, node.Row)
			minX, maxX = math.min(minX, at.X), math.max(maxX, at.X)
			minY, maxY = math.min(minY, at.Y), math.max(maxY, at.Y)
		end
	end
	local middle = TreeView.FOCUS
	return Vector2.new(
		math.clamp(target.X, middle.X - maxX * zoom, middle.X - minX * zoom),
		math.clamp(target.Y, middle.Y - maxY * zoom, middle.Y - minY * zoom)
	)
end

local function zoomTo(value: number, focus: Vector2?)
	local at = focus or TreeView.FOCUS
	local before = zoom
	zoom = math.clamp(value, ZOOM_MIN, ZOOM_MAX)
	pan = clampPan(at - (at - pan) * (zoom / before))
	applyMap()
end

-- Verilen hücreyi haritanın görünen ortasına kaydırır.
local function centerOn(cell: Vector2, animate: boolean)
	pan = clampPan(TreeView.FOCUS - cell * zoom)
	if animate then
		TweenService:Create(view.Canvas, GLIDE, { Position = UDim2.fromOffset(pan.X, pan.Y) }):Play()
	else
		applyMap()
	end
end

local function mapPoint(position: Vector3 | Vector2): Vector2
	local corner = view.Map.AbsolutePosition
	return (Vector2.new(position.X, position.Y) - corner) / windowScale
end

-- Seçili kademe ----------------------------------------------------------------------------
-- Bu kademe açılınca açılabilir olacaklar: aynı dalın sıradaki kademesi ve buradan çıkan yan dallar.
local function nextNodes(id: string): { Types.PassiveTreeNode }
	local list = {}
	for _, node in Config.PassiveTree.Nodes do
		if table.find(node.Requires, id) and stateOf(node.Id) ~= "Owned" then
			table.insert(list, node)
		end
	end
	return list
end

local function renderDetail()
	view.WeaponSlots.Label.Text = Text.Format("UI.Tree.WeaponSlotChip", `{weaponSlots}/{#view.WeaponSlots.Pips}`)
	view.SoulSlots.Label.Text = Text.Format("UI.Tree.SoulSlotChip", `{soulSlots}/{#view.SoulSlots.Pips}`)
	TreeView.setSlots(view.WeaponSlots, weaponSlots)
	TreeView.setSlots(view.SoulSlots, soulSlots)
	local node = selected and Tree.Node(selected)
	local state = if node then stateOf(node.Id) else "Hidden"
	TreeView.select(view, if node then nodes[node.Id] else nil)
	view.Content.Visible = node ~= nil and (state == "Owned" or state == "Available")
	view.Empty.Visible = not view.Content.Visible
	if node == nil then
		view.Empty.Text = Text.Get("UI.Tree.Pick")
		TreeView.layoutDetail(view, 0, isPhone)
		return
	end
	if state ~= "Owned" and state ~= "Available" then
		-- Bir sonraki adım: adı ve etkisi gizli, sadece önkoşulu yazar.
		local names = {}
		for _, required in node.Requires do
			local requiredNode = Tree.Node(required)
			table.insert(names, if requiredNode then nodeName(requiredNode) else required)
		end
		view.Empty.Text = Text.Format("UI.Tree.Requires", table.concat(names, ", "))
		TreeView.layoutDetail(view, 0, isPhone)
		return
	end
	local tone = TreeView.look(node.Branch).Tone
	local tiers = Tree.BranchTiers(node.Branch)
	local owned = ownedTiers(node.Branch)
	TreeView.setTone(view, tone)
	view.Disc.ImageColor3 = tone.Top
	TreeView.setIcon(view.HeroIcon, node.Branch)
	view.Name.Text = nodeName(node)
	TreeView.setLevel(view, tone, owned, tiers, node.Tier)
	view.NowTitle.Text = Text.Get("UI.Tree.ThisTier")
	view.NowValue.Text = valueText(node, 1)
	view.TotalRow.Visible = tiers > 1
	view.TotalTitle.Text = Text.Get("UI.Tree.Total")
	view.TotalValue.Text = if state == "Available" and owned > 0
		then `{valueText(node, owned)} › {valueText(node, owned + 1)}`
		else valueText(node, math.max(owned, 1))
	local effect = effectText(node)
	view.Description.Text = effect
	view.Description.Visible = effect ~= ""
	local following = nextNodes(node.Id)
	local count = math.min(#following, #view.Next)
	view.NextTitle.Visible = count > 0
	view.NextTitle.Text = Text.Get(if state == "Owned" then "UI.Tree.NextOwned" else "UI.Tree.Next")
	TreeView.layoutDetail(view, count, isPhone)
	for index = 1, count do
		TreeView.setIcon(view.Next[index].Icon, following[index].Branch)
		view.Next[index].Name.Text = nodeName(following[index])
		view.Next[index].Button:SetAttribute("Node", following[index].Id)
	end
	local affordable = (tonumber(localPlayer:GetAttribute("Gold")) or 0) >= node.Cost
	view.Unlock.Text = Text.Get(
		if state == "Owned" then "UI.Tree.Owned" elseif affordable then "UI.Tree.UnlockShort" else "UI.Tree.NoGold"
	)
	view.UnlockCost.Text = DesignKit.number(node.Cost)
	TreeView.setUnlock(view, state == "Owned", affordable)
end

-- Dört kolun açılan / toplam kademe sayısı.
local function renderArms()
	for branch, arm in view.Arms do
		local suffix = TreeView.look(branch).Suffix
		local total, owned = 0, 0
		for _, node in Config.PassiveTree.Nodes do
			if TreeView.look(node.Branch).Suffix == suffix then
				total += 1
				owned += if table.find(unlocked, node.Id) then 1 else 0
			end
			if node.Branch == branch and node.Tier == 1 then
				arm.Name.Text = Text.Get(node.NameKey)
			end
		end
		arm.Count.Text = `{owned}/{total}`
	end
end

local function pick(id: string)
	selected = id
	renderDetail()
end

-- Kademeyi seçer ve haritayı ona kaydırır.
local function goTo(id: string)
	local node = Tree.Node(id)
	if node then
		if stateOf(id) ~= "Hidden" then
			pick(id)
		end
		centerOn(TreeView.cell(node.Column, node.Row), true)
	end
end

-- Düğümler ---------------------------------------------------------------------------------
local function addNode(node: Types.PassiveTreeNode): TreeView.Node
	local item = TreeView.node(view, node.Id, node.Branch, TreeView.cell(node.Column, node.Row))
	item.Button:SetAttribute("Branch", node.Branch)
	item.Button:SetAttribute("Tier", node.Tier)
	item.Button.Activated:Connect(function()
		if not dragged then
			pick(node.Id)
		end
	end)
	nodes[node.Id] = item
	return item
end

local function render()
	view.Title.Text = Text.Get("UI.Tree.Title")
	view.CenterLabel.Text = Text.Get("UI.Tree.Center")
	view.CenterName.Text = Text.Get("UI.Tree.Center")
	local gold = tonumber(localPlayer:GetAttribute("Gold")) or 0
	for _, node in Config.PassiveTree.Nodes do
		local state = stateOf(node.Id)
		local item = nodes[node.Id]
		if state == "Hidden" then
			if item then
				item.Button.Visible = false
			end
			continue
		end
		local isNew = item == nil
		local entry = item or addNode(node)
		TreeView.paint(entry, state, isPhone, gold >= node.Cost)
		if state ~= "Teaser" then
			entry.Name.Text = if isPhone then tostring(node.Number) else nodeName(node)
			entry.Cost.Text = DesignKit.number(node.Cost)
		end
		entry.Button:SetAttribute("State", state)
		entry.Button.Visible = true
		if isNew and loaded and view.Root.Visible then
			-- Yeni açılan altıgen büyüyerek gelir.
			local scale = UiBuild.make("UIScale", { Scale = 0.2 }, entry.Button) :: UIScale
			local tween = TweenService:Create(scale, POP, { Scale = 1 })
			tween.Completed:Once(function()
				scale:Destroy()
			end)
			tween:Play()
		end
	end
	renderArms()
	renderDetail()
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Nodes) ~= "table" then
		return
	end
	local grew = loaded and #payload.Nodes > #unlocked
	unlocked = payload.Nodes
	weaponSlots = tonumber(payload.WeaponSlots) or 1
	localPlayer:SetAttribute("WeaponSlots", weaponSlots) -- run HUD'ındaki kilitli yuvalar (sadece bu istemcide)
	soulSlots = tonumber(payload.SoulSlots) or 1
	if grew then
		Sfx.Play("TreeUnlock")
		-- Açılan kademenin sıradakisi seçilir: art arda basarak yükseltilir.
		local node = selected and Tree.Node(selected)
		if node and stateOf(node.Id) == "Owned" then
			for _, following in nextNodes(node.Id) do
				if following.Branch == node.Branch then
					selected = following.Id
					break
				end
			end
		end
	end
	render()
	loaded = true
end

local function renderGold()
	view.GoldLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	render()
end

-- Sürükleme, tekerlek ve iki parmak -----------------------------------------------------------
local function bindMap()
	local touches: { [InputObject]: Vector2 } = {}
	local pressed = false
	local start, last = Vector2.zero, Vector2.zero
	local pinch: number? = nil

	-- Düğmelerin üstünden de sürüklenebilsin: haritanın üstünde duran kartı biz ayırırız.
	local function onMap(position: Vector3): boolean
		local corner, size = view.Card.AbsolutePosition, view.Card.AbsoluteSize
		local x, y = position.X - corner.X, position.Y - corner.Y
		local onCard = x >= 0 and y >= 0 and x <= size.X and y <= size.Y
		return view.Root.Visible and not onCard
	end
	local function touchPair(): (Vector2?, Vector2?)
		local first: Vector2? = nil
		for _, point in touches do
			if first then
				return first, point
			end
			first = point
		end
		return nil, nil
	end

	UserInputService.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not (touch or input.UserInputType == Enum.UserInputType.MouseButton1) or not onMap(input.Position) then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		if touch then
			touches[input] = point
			pinch = nil
		end
		pressed, dragged = true, false
		start, last = point, point
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if onMap(input.Position) then
				zoomTo(zoom * WHEEL_STEP ^ input.Position.Z, mapPoint(input.Position))
			end
			return
		end
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not pressed or not (touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		if touch then
			if touches[input] == nil then
				return
			end
			touches[input] = point
			local a, b = touchPair()
			if a and b then
				local distance = math.max((a - b).Magnitude, 1)
				if pinch then
					zoomTo(zoom * distance / pinch, mapPoint((a + b) / 2))
				end
				pinch = distance
				dragged = true
				last = point
				return
			end
		end
		if not dragged and (point - start).Magnitude < DRAG_START then
			return
		end
		dragged = true
		pan = clampPan(pan + (point - last) / windowScale)
		last = point
		applyMap()
	end)
	UserInputService.InputEnded:Connect(function(input)
		if touches[input] then
			touches[input] = nil
			pinch = nil
			local _, rest = next(touches)
			if rest then
				last = rest
				return
			end
		elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		pressed = false
		-- Düğmenin Activated'ı bu olaydan sonra gelebilir: sürükleme tıklama sayılmasın.
		task.defer(function()
			if not pressed then
				dragged = false
			end
		end)
	end)
	view.Center.Activated:Connect(function()
		zoomTo(ZOOM_START)
		centerOn(Vector2.zero, true)
	end)
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		view.Root.Visible = false
	end
end

local function bind()
	local openButton: TextButton
	local screen = Instance.new("ScreenGui")
	screen.Name = "TreeGui"
	screen.ResetOnSpawn = false
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screen
	openButton = LobbyMenu.button(screen, "Tree")
	UiBuild.setText(openButton, "UI.Tree.Open")
	local ready = false
	view = TreeView.build(screen, function(layout: DesignKit.Layout)
		windowScale = layout.Fit * (if layout.IsPhone then TreeView.PHONE_SCALE else 1)
		if ready then
			applyMap()
			if isPhone ~= layout.IsPhone then
				isPhone = layout.IsPhone
				render()
			end
		else
			isPhone = layout.IsPhone
		end
	end)
	ready = true
	centerOn(Vector2.zero, false)
	FullScreen.Bind(screen, view.Root)
	openButton.Activated:Connect(function()
		view.Root.Visible = true
	end)
	view.CloseButton.Activated:Connect(function()
		view.Root.Visible = false
	end)
	view.Unlock.Activated:Connect(function()
		if selected and stateOf(selected) == "Available" then
			Remotes.TreeRequest:FireServer(selected)
		end
	end)
	for _, item in view.Next do
		item.Button.Activated:Connect(function()
			goTo(item.Button:GetAttribute("Node") :: string)
		end)
	end
	for branch, arm in view.Arms do
		arm.Button.Activated:Connect(function()
			-- Kolun açılan son kademesi (hiç yoksa ilki).
			local tier = math.max(ownedTiers(branch), 1)
			for _, node in Config.PassiveTree.Nodes do
				if node.Branch == branch and node.Tier == tier then
					goTo(node.Id)
				end
			end
		end)
	end
	-- Yuvalar: dalın açılmamış ilk kademesi (hepsi açıksa sonuncusu).
	local slotRows: { [string]: TreeView.Slots } = { weapon_slot = view.WeaponSlots, soul_slot = view.SoulSlots }
	for branch, slots in slotRows do
		slots.Button.Activated:Connect(function()
			local tier = math.min(ownedTiers(branch) + 1, Tree.BranchTiers(branch))
			for _, node in Config.PassiveTree.Nodes do
				if node.Branch == branch and node.Tier == tier then
					goTo(node.Id)
				end
			end
		end)
	end
	bindMap()
end

-- Test için: ekranın görünen hali.
function PassiveTreeController.GetState(_self: typeof(PassiveTreeController)): { [string]: any }
	local shown = {}
	for _, node in Config.PassiveTree.Nodes do
		local item = nodes[node.Id]
		if item and item.Button.Visible then
			table.insert(shown, `{node.Id}={item.Button:GetAttribute("State")}`)
		end
	end
	return {
		Enabled = gui.Enabled,
		Slots = `{view.WeaponSlots.Label.Text} | {view.SoulSlots.Label.Text}`,
		Detail = if view.Content.Visible
			then `{view.Name.Text} | {view.NowValue.Text} | {view.TotalValue.Text}`
			else view.Empty.Text,
		Unlock = if view.Content.Visible then `{view.Unlock.Text} {view.UnlockCost.Text}` else "-",
		Zoom = zoom,
		Nodes = table.concat(shown, " "),
	}
end

-- Test için: düğümü seçer (düğmeye basmak gibi).
function PassiveTreeController.Select(_self: typeof(PassiveTreeController), id: string)
	pick(id)
end

function PassiveTreeController:Init()
	bind()
	render()
	renderGold()
	Remotes.TreeState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	localPlayer:GetAttributeChangedSignal("Gold"):Connect(renderGold)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function PassiveTreeController:Start() end

return PassiveTreeController
