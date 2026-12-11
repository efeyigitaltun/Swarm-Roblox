--!strict
-- Pasif ağaç ekranı (lobide). Düğümler Config/PassiveTree'den çizilir: Kişi 2 Config'e düğüm ekleyince
-- burada Column/Row konumunda görünür, önkoşullarıyla çizgiyle bağlanır. Durum sunucudan TreeState
-- ile gelir; istemci sadece düğüm ID'si gönderir.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   TreeGui > OpenButton, TreeFrame > TitleLabel, SlotsLabel, NodesFrame, DetailLabel, UnlockButton,
--   CloseButton. İsteğe bağlı: TreeFrame/NodesFrame/NodeTemplate (GuiButton; NameLabel, CostLabel).
--   Her düğümün "State" niteliği: "Owned" | "Available" | "Locked".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Types = require(ReplicatedStorage.Shared.Types)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local CELL_W, CELL_H = 118, 76 -- bir sütun / satırın genişliği ve yüksekliği (piksel)
local NODE_W, NODE_H = 106, 56
local COLORS = {
	Owned = Color3.fromRGB(60, 150, 90),
	Available = UiBuild.ACCENT,
	Locked = Color3.fromRGB(55, 55, 65),
}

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
local unlocked: { string } = {}
local weaponSlots, soulSlots = 1, 1
local selected: string? = nil

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {})
	UiBuild.menuSlot(menuButton, 4)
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
		BackgroundColor3 = COLORS.Locked,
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

local function centerOf(node: Types.PassiveTreeNode): Vector2
	return Vector2.new(node.Column * CELL_W + 8 + NODE_W / 2, node.Row * CELL_H + 8 + NODE_H / 2)
end

-- Önkoşul çizgileri: düğümler bir kez çizilir (Config değişince oyun yeniden başlar).
local function drawLink(from: Types.PassiveTreeNode, to: Types.PassiveTreeNode)
	local a, b = centerOf(from), centerOf(to)
	local middle = (a + b) / 2
	local delta = b - a
	make("Frame", {
		Name = `Link_{from.Id}_{to.Id}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(middle.X, middle.Y),
		Size = UDim2.fromOffset(delta.Magnitude, 3),
		Rotation = math.deg(math.atan2(delta.Y, delta.X)),
		BackgroundColor3 = Color3.fromRGB(120, 120, 140),
		BorderSizePixel = 0,
		ZIndex = 1,
	}, nodesFrame)
end

local function effectText(node: Types.PassiveTreeNode): string
	local parts = {}
	if node.Stats and next(node.Stats) then
		table.insert(parts, StatText.Format(node.Stats))
	end
	if node.WeaponSlots then
		table.insert(parts, Text.Format("UI.Tree.WeaponSlots", node.WeaponSlots))
	end
	if node.SoulSlots then
		table.insert(parts, Text.Format("UI.Tree.SoulSlots", node.SoulSlots))
	end
	return table.concat(parts, ", ")
end

local function stateOf(id: string): string
	local reason = Tree.CanUnlock(unlocked, id)
	return if reason == "Owned" then "Owned" elseif reason == nil then "Available" else "Locked"
end

local function renderDetail()
	local node = selected and Tree.Node(selected)
	if node == nil then
		detailLabel.Text = Text.Get("UI.Tree.Pick")
		unlockButton.Visible = false
		return
	end
	local lines = { `{Text.Get(node.NameKey)}: {effectText(node)}` }
	local state = stateOf(node.Id)
	if state == "Locked" then
		local names = {}
		for _, required in node.Requires do
			local requiredNode = Tree.Node(required)
			table.insert(names, if requiredNode then Text.Get(requiredNode.NameKey) else required)
		end
		table.insert(lines, Text.Format("UI.Tree.Requires", table.concat(names, ", ")))
	end
	detailLabel.Text = table.concat(lines, "\n")
	unlockButton.Visible = true
	unlockButton.Text = if state == "Owned"
		then Text.Get("UI.Tree.Owned")
		elseif state == "Locked" then Text.Get("UI.Tree.Locked")
		else Text.Format("UI.Tree.Unlock", node.Cost)
end

local function render()
	slotsLabel.Text = Text.Format("UI.Tree.Slots", weaponSlots, soulSlots)
	for id, nodeButton in nodeButtons do
		local node = Tree.Node(id)
		if node then
			(UiBuild.get(nodeButton, "NameLabel") :: TextLabel).Text = Text.Get(node.NameKey);
			(UiBuild.get(nodeButton, "CostLabel") :: TextLabel).Text = Text.Format("UI.Tree.Cost", node.Cost)
		end
		local state = stateOf(id)
		nodeButton:SetAttribute("State", state)
		if nodeTemplate == nil then
			nodeButton.BackgroundColor3 = COLORS[state]
		end
	end
	renderDetail()
end

local function buildNodes()
	for _, node in Config.PassiveTree.Nodes do
		for _, required in node.Requires do
			local from = Tree.Node(required)
			if from then
				drawLink(from, node)
			end
		end
	end
	for _, node in Config.PassiveTree.Nodes do
		local template = nodeTemplate
		local nodeButton = if template then template:Clone() :: GuiButton else placeholderNode()
		nodeButton.Name = node.Id
		nodeButton.Visible = true
		nodeButton.Position = UDim2.fromOffset(node.Column * CELL_W + 8, node.Row * CELL_H + 8)
		-- Çizgilerin üstünde kalsın (ekran Global ZIndex kullanıyor olabilir).
		nodeButton.ZIndex = 2
		for _, child in nodeButton:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex = 3
			end
		end
		local nameLabel = UiBuild.get(nodeButton, "NameLabel") :: TextLabel
		local costLabel = UiBuild.get(nodeButton, "CostLabel") :: TextLabel
		nameLabel.Text = Text.Get(node.NameKey)
		costLabel.Text = Text.Format("UI.Tree.Cost", node.Cost)
		nodeButton.Activated:Connect(function()
			selected = node.Id
			renderDetail()
		end)
		nodeButton.Parent = nodesFrame
		nodeButtons[node.Id] = nodeButton
	end
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Nodes) ~= "table" then
		return
	end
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
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	unlockButton.Activated:Connect(function()
		if selected and stateOf(selected) == "Available" then
			Remotes.TreeRequest:FireServer(selected)
		end
	end)
	buildNodes()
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
