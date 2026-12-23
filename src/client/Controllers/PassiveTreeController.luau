--!strict
-- Pasif ağaç ekranı (lobide). Düğümler Config/PassiveTree dallarından üretilir (Config/init): ortada
-- "Yetenek Ağacı", dört kol ve çapraz yan dallar. Her düğüm Column/Row konumunda (ortası 0,0) çizilir,
-- önkoşuluyla çizgiyle bağlanır. Ağaç başta küçüktür: sadece açılmış, açılabilir ve onların bir
-- sonrası ("?") görünür; açtıkça genişler (Progression/PassiveTree.Visibility). Panel sürüklenerek
-- (fare ya da dokunma) gezilir, açılınca ortaya kayar. Durum sunucudan TreeState ile gelir; istemci
-- sadece düğüm ID'si gönderir.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   TreeGui > OpenButton, TreeFrame > TitleLabel, SlotsLabel, NodesFrame, DetailLabel, UnlockButton,
--   CloseButton. İsteğe bağlı: TreeFrame/NodesFrame/NodeTemplate (GuiButton; NameLabel, CostLabel).
--   İsteğe bağlı: TreeFrame/NodesFrame/CenterTemplate (GuiObject; ortadaki "Yetenek Ağacı").
--   Her düğümün "State" niteliği: "Owned" | "Available" | "Teaser" | "Hidden"; "Branch" ve "Tier" nitelikleri
--   şablonun ikon seçmesi için (ör. Branch "damage" -> kılıç ikonu).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local CELL_W, CELL_H = 112, 72 -- bir sütun / satırın genişliği ve yüksekliği (piksel)
local NODE_W, NODE_H = 100, 56
local PAD = 16 -- tuvalin kenar boşluğu
local COLORS = {
	Owned = Color3.fromRGB(60, 150, 90),
	Available = UiBuild.ACCENT,
	Teaser = Color3.fromRGB(45, 45, 55),
	Hidden = Color3.fromRGB(45, 45, 55),
}
local LINK_COLORS = {
	Owned = Color3.fromRGB(230, 210, 140),
	Open = Color3.fromRGB(120, 120, 140),
}
-- Yüzde olarak gösterilen ağaç ödülleri (diğerleri düz sayı).
local PERCENT_PERKS: { [string]: boolean } = { BonusChestChance = true, FriendGoldBonus = true }

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	TreeFrame = "GuiObject",
	["TreeFrame/TitleLabel"] = "TextLabel",
	["TreeFrame/SlotsLabel"] = "TextLabel",
	["TreeFrame/NodesFrame"] = "GuiObject",
	["TreeFrame/DetailLabel"] = "TextLabel",
	["TreeFrame/UnlockButton"] = "GuiButton",
	["TreeFrame/CloseButton"] = "GuiButton",
}
local NODE_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	CostLabel = "TextLabel",
}

local PassiveTreeController = {}

local gui: ScreenGui
local frame: GuiObject
local nodesFrame: GuiObject
local slotsLabel: TextLabel
local detailLabel: TextLabel
local unlockButton: TextButton
local nodeTemplate: GuiButton? = nil
local nodeButtons: { [string]: GuiButton } = {}
local links: { [string]: Frame } = {} -- düğüm ID'si -> önkoşulundan (ya da ortadan) gelen çizgi
local states: { [string]: string } = {} -- düğüm ID'si -> görünürlük (son render)
local unlocked: { string } = {}
local minColumn, minRow = 0, 0 -- tuvalin sol üst hücresi (düğümler eksi konumda olabilir)
local centered = false
local weaponSlots, soulSlots = 1, 1
local selected: string? = nil

local function placeholder(screen: ScreenGui)
	LobbyMenu.button(screen, "Tree")
	local panel = make("Frame", {
		Name = "TreeFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 520),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 30) })
	label("SlotsLabel", panel, {
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 20),
		TextScaled = false,
		TextSize = 15,
		Font = Enum.Font.GothamMedium,
	})
	make("ScrollingFrame", {
		Name = "NodesFrame",
		Position = UDim2.fromOffset(12, 70),
		Size = UDim2.new(1, -24, 1, -200),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.XY,
		CanvasSize = UDim2.new(),
	}, panel)
	label("DetailLabel", panel, {
		Position = UDim2.new(0, 16, 1, -124),
		Size = UDim2.new(1, -32, 0, 44),
		TextScaled = false,
		TextSize = 15,
		Font = Enum.Font.Gotham,
		TextWrapped = true,
	})
	button("UnlockButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -80, 1, -12),
		Size = UDim2.fromOffset(150, 34),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 80, 1, -12),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function placeholderNode(): GuiButton
	local node = make("TextButton", {
		Size = UDim2.fromOffset(NODE_W, NODE_H),
		BackgroundColor3 = COLORS.Hidden,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = true,
	}) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, node)
	label("NameLabel", node, { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 28) })
	label("CostLabel", node, {
		Position = UDim2.fromOffset(4, 34),
		Size = UDim2.new(1, -8, 0, 18),
		TextScaled = false,
		TextSize = 13,
		Font = Enum.Font.Gotham,
	})
	return node
end

-- Hücrenin tuvaldeki sol üst köşesi (piksel).
local function cellOrigin(column: number, row: number): Vector2
	return Vector2.new((column - minColumn) * CELL_W + PAD, (row - minRow) * CELL_H + PAD)
end

local function cellCenter(column: number, row: number): Vector2
	return cellOrigin(column, row) + Vector2.new(NODE_W / 2, NODE_H / 2)
end

-- Önkoşul çizgileri: bir kez çizilir (Config değişince oyun yeniden başlar), görünürlüğü render'da.
local function drawLink(a: Vector2, b: Vector2, to: Types.PassiveTreeNode)
	local middle = (a + b) / 2
	local delta = b - a
	links[to.Id] = make("Frame", {
		Name = `Link_{to.Id}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(middle.X, middle.Y),
		Size = UDim2.fromOffset(delta.Magnitude, 3),
		Rotation = math.deg(math.atan2(delta.Y, delta.X)),
		BackgroundColor3 = LINK_COLORS.Open,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
	}, nodesFrame) :: Frame
end

-- Ekrandaki ad: "Hasar VII" (tek kademeli dalda numara yok).
local function nodeName(node: Types.PassiveTreeNode): string
	local name = Text.Get(node.NameKey)
	if Tree.BranchTiers(node.Branch) > 1 then
		return `{name} {Tree.Roman(node.Number)}`
	end
	return name
end

local function perkText(perk: string, value: number): string
	local shown = if PERCENT_PERKS[perk] then math.floor(value * 1000 + 0.5) / 10 else value
	return Text.Format(`UI.Tree.Perk.{perk}`, shown)
end

-- Düğümün (ya da times kadar kademesinin) etkisi: "Hasar +%2", "+1 kart yenileme hakkı" ...
local function effectText(node: Types.PassiveTreeNode, times: number): string
	local parts = {}
	if node.Stats and next(node.Stats) then
		local scaled: Types.StatBonuses = {}
		for stat, value in node.Stats do
			scaled[stat] = value * times
		end
		table.insert(parts, StatText.Format(scaled))
	end
	for perk, value in node.Perks or {} do
		table.insert(parts, perkText(perk, value * times))
	end
	if node.WeaponSlots then
		table.insert(parts, Text.Format("UI.Tree.WeaponSlots", node.WeaponSlots * times))
	end
	if node.SoulSlots then
		table.insert(parts, Text.Format("UI.Tree.SoulSlots", node.SoulSlots * times))
	end
	return table.concat(parts, ", ")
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

local function renderDetail()
	local node = selected and Tree.Node(selected)
	if node == nil then
		detailLabel.Text = Text.Get("UI.Tree.Pick")
		unlockButton.Visible = false
		return
	end
	local state = stateOf(node.Id)
	if state == "Teaser" or state == "Hidden" then
		-- Bir sonraki adım: adı ve etkisi gizli, sadece önkoşulu yazar.
		local names = {}
		for _, required in node.Requires do
			local requiredNode = Tree.Node(required)
			table.insert(names, if requiredNode then nodeName(requiredNode) else required)
		end
		detailLabel.Text = Text.Format("UI.Tree.Requires", table.concat(names, ", "))
		unlockButton.Visible = true
		unlockButton.Text = Text.Get("UI.Tree.Locked")
		return
	end
	local tiers = Tree.BranchTiers(node.Branch)
	local lines = { `{nodeName(node)}: {effectText(node, 1)}` }
	if tiers > 1 then
		local owned = ownedTiers(node.Branch)
		table.insert(lines, Text.Format("UI.Tree.Progress", owned, tiers, effectText(node, owned)))
	end
	detailLabel.Text = table.concat(lines, "\n")
	unlockButton.Visible = true
	unlockButton.Text = if state == "Owned" then Text.Get("UI.Tree.Owned") else Text.Format("UI.Tree.Unlock", node.Cost)
end

local function render()
	slotsLabel.Text = Text.Format("UI.Tree.Slots", weaponSlots, soulSlots)
	for id in nodeButtons do
		states[id] = stateOf(id)
	end
	for id, nodeButton in nodeButtons do
		local node = Tree.Node(id)
		local state = states[id]
		local teaser = state == "Teaser"
		if node then
			(UiBuild.get(nodeButton, "NameLabel") :: TextLabel).Text = if teaser then "?" else nodeName(node);
			(UiBuild.get(nodeButton, "CostLabel") :: TextLabel).Text = if state == "Available"
				then Text.Format("UI.Tree.Cost", node.Cost)
				else ""
			-- Çizgi: iki ucu da görünürse; açılmış yol altın rengi.
			local link = links[id]
			if link then
				local from = node.Requires[1]
				local fromState = if from then states[from] else "Owned"
				link.Visible = state ~= "Hidden" and fromState ~= "Hidden"
				link.BackgroundColor3 = if state == "Owned" then LINK_COLORS.Owned else LINK_COLORS.Open
			end
		end
		nodeButton.Visible = state ~= "Hidden"
		nodeButton:SetAttribute("State", state)
		if nodeTemplate == nil then
			nodeButton.BackgroundColor3 = COLORS[state]
		end
	end
	renderDetail()
end

-- Ortadaki "Yetenek Ağacı" (bedava, hep açık; düğüm değil, sadece görsel).
local function buildCenter()
	local template = nodesFrame:FindFirstChild("CenterTemplate")
	local center: GuiObject
	if template and template:IsA("GuiObject") then
		center = template
	else
		local box = make("Frame", {
			Size = UDim2.fromOffset(NODE_W, NODE_H),
			BackgroundColor3 = Color3.fromRGB(200, 170, 70),
			BorderSizePixel = 0,
		}) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
		local title = label("TitleLabel", box, { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8) })
		UiBuild.setText(title, "UI.Tree.Center")
		center = box
	end
	center.Name = "CenterNode"
	center.Visible = true
	center.ZIndex = 2
	local origin = cellOrigin(0, 0)
	center.Position = UDim2.fromOffset(origin.X, origin.Y)
	center.Parent = nodesFrame
end

-- Tuvali (0,0) hücresi panelin ortasına gelecek şekilde kaydırır.
local function centerView()
	local scroller = nodesFrame
	if not scroller:IsA("ScrollingFrame") then
		return
	end
	local middle = cellCenter(0, 0)
	-- Kaydırma ekran pikselidir: panel küçültülmüşse (UIScale, telefon) tuval de küçülür.
	middle *= scroller.AbsoluteCanvasSize.X / math.max(scroller.CanvasSize.X.Offset, 1)
	local size = scroller.AbsoluteSize
	scroller.CanvasPosition = Vector2.new(math.max(middle.X - size.X / 2, 0), math.max(middle.Y - size.Y / 2, 0))
end

-- Fareyle sürükleyerek gezme (dokunmada ScrollingFrame zaten kayar).
local function bindDrag()
	local scroller = nodesFrame
	if not scroller:IsA("ScrollingFrame") then
		return
	end
	local dragging = false
	local last = Vector2.zero
	scroller.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			last = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local now = Vector2.new(input.Position.X, input.Position.Y)
			scroller.CanvasPosition -= now - last
			last = now
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)
end

local function buildNodes()
	for _, node in Config.PassiveTree.Nodes do
		minColumn = math.min(minColumn, node.Column)
		minRow = math.min(minRow, node.Row)
	end
	for _, node in Config.PassiveTree.Nodes do
		local from = Tree.Node(node.Requires[1] or "")
		local a = if from then cellCenter(from.Column, from.Row) else cellCenter(0, 0)
		drawLink(a, cellCenter(node.Column, node.Row), node)
	end
	buildCenter()
	-- Tuval bütün ağacın boyutunda (gizli düğümler dahil), böylece ortalama ve kaydırma sabit kalır.
	local scroller = nodesFrame
	if scroller:IsA("ScrollingFrame") then
		local maxColumn, maxRow = 0, 0
		for _, node in Config.PassiveTree.Nodes do
			maxColumn = math.max(maxColumn, node.Column)
			maxRow = math.max(maxRow, node.Row)
		end
		local corner = cellOrigin(maxColumn, maxRow) + Vector2.new(NODE_W + PAD, NODE_H + PAD)
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.None
		scroller.CanvasSize = UDim2.fromOffset(corner.X, corner.Y)
	end
	for _, node in Config.PassiveTree.Nodes do
		local template = nodeTemplate
		local nodeButton = if template then template:Clone() :: GuiButton else placeholderNode()
		nodeButton.Name = node.Id
		nodeButton.Visible = false
		local origin = cellOrigin(node.Column, node.Row)
		nodeButton.Position = UDim2.fromOffset(origin.X, origin.Y)
		nodeButton:SetAttribute("Branch", node.Branch)
		nodeButton:SetAttribute("Tier", node.Tier)
		-- Çizgilerin üstünde kalsın (ekran Global ZIndex kullanıyor olabilir).
		nodeButton.ZIndex = 2
		for _, child in nodeButton:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex = 3
			end
		end
		local nameLabel = UiBuild.get(nodeButton, "NameLabel") :: TextLabel
		local costLabel = UiBuild.get(nodeButton, "CostLabel") :: TextLabel
		nameLabel.Text = nodeName(node)
		costLabel.Text = ""
		nodeButton.Activated:Connect(function()
			selected = node.Id
			renderDetail()
		end)
		nodeButton.Parent = nodesFrame
		nodeButtons[node.Id] = nodeButton
	end
end

local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Nodes) ~= "table" then
		return
	end
	if loaded and #payload.Nodes > #unlocked then
		Sfx.Play("TreeUnlock")
	end
	loaded = true
	unlocked = payload.Nodes
	weaponSlots = tonumber(payload.WeaponSlots) or 1
	soulSlots = tonumber(payload.SoulSlots) or 1
	render()
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		frame.Visible = false
	end
end

local function bind()
	gui = UiBuild.screen("TreeGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "TreeFrame")
	nodesFrame = UiBuild.get(gui, "TreeFrame/NodesFrame")
	slotsLabel = UiBuild.get(gui, "TreeFrame/SlotsLabel")
	detailLabel = UiBuild.get(gui, "TreeFrame/DetailLabel")
	unlockButton = UiBuild.get(gui, "TreeFrame/UnlockButton")
	local template = nodesFrame:FindFirstChild("NodeTemplate")
	if template and template:IsA("GuiButton") then
		local missing = UiBuild.missing(template, NODE_SPEC)
		if #missing == 0 then
			template.Visible = false
			nodeTemplate = template
		else
			warn(`[UI] TreeGui NodeTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu düğüm kullanılıyor.`)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Tree.Open",
		["TreeFrame/TitleLabel"] = "UI.Tree.Title",
		["TreeFrame/CloseButton"] = "UI.Gacha.Close",
	})
	local openButton = UiBuild.get(gui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(gui, "TreeFrame/CloseButton") :: GuiButton
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	-- İlk açılışta ortaya kay (menü düğmesi ya da lobi bölgesi açabilir).
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible and not centered then
			centered = true
			task.defer(centerView) -- panelin boyutu bir kare sonra belli olur
		end
	end)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	unlockButton.Activated:Connect(function()
		if selected and stateOf(selected) == "Available" then
			Remotes.TreeRequest:FireServer(selected)
		end
	end)
	buildNodes()
	bindDrag()
end

-- Test için: ekranın görünen hali.
function PassiveTreeController.GetState(_self: typeof(PassiveTreeController)): { [string]: any }
	local nodes = {}
	for _, node in Config.PassiveTree.Nodes do
		local nodeButton = nodeButtons[node.Id]
		table.insert(nodes, `{node.Id}={nodeButton and nodeButton:GetAttribute("State")}`)
	end
	return {
		Enabled = gui.Enabled,
		Slots = slotsLabel.Text,
		Detail = detailLabel.Text,
		Unlock = if unlockButton.Visible then unlockButton.Text else "-",
		Nodes = table.concat(nodes, " "),
	}
end

-- Test için: düğümü seçer (düğmeye basmak gibi).
function PassiveTreeController.Select(_self: typeof(PassiveTreeController), id: string)
	selected = id
	renderDetail()
end

function PassiveTreeController:Init()
	bind()
	render()
	Remotes.TreeState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function PassiveTreeController:Start() end

return PassiveTreeController
