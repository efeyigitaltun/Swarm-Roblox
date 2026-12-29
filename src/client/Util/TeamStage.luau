--!strict
-- Takım sahnesi: oyuncuların kendi karakterleri yan yana, haritaya özel ortak bir sahnenin üstünde (tek ViewportFrame),
-- başlarının üstünde Soul'u ve adı. Herkes durduğu yere göre rastgele bir duruş alır; kişi sayısı değişince diziliş
-- ortalanır. Oyuncunun attığı Roblox emote'u sahnedeki karakterinde de oynar. Diziliş, sahne ve duruşların verisi Util/TeamScene. Oda ekranı ve run sonu kullanır.
-- Ölçüler 1920x1080 tasarım pikseli; sahne o alanın tamamını kaplar.
-- Open: sahne kurulur, Close: silinir (kapalıyken bellekte karakter durmaz). Step her karede çağrılır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CharacterCopy = require(script.Parent.CharacterCopy)
local DesignKit = require(script.Parent.DesignKit)
local TeamScene = require(script.Parent.TeamScene)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make

export type Member = { UserId: number, Soul: string?, Name: string, Leader: boolean?, Dim: boolean? }
export type Motion = "Idle" | "Hop" | "Gone"
type Slot = {
	Goal: Vector3, -- dizilişteki yeri; karakter buraya kayar
	At: Vector3, -- şu an durduğu yer
	Turn: number, -- duruşun gövdeyi ortaya çevirmesi (radyan)
	Pose: string,
	Shadow: Part?,
	Tag: Frame,
	Badge: Frame,
	Crown: ImageLabel,
	Name: TextLabel,
	Plus: TextButton?,
	Member: Member?,
	Copy: CharacterCopy.Copy?,
	Joined: number, -- karakterin sahneye düşmeye başladığı an
	Hop: number, -- son küçük zıplama
}

local TeamStage = {}
TeamStage.__index = TeamStage

export type Stage = typeof(setmetatable(
	{} :: {
		Parent: Frame,
		Slots: { Slot },
		View: ViewportFrame?,
		World: WorldModel?,
		Posing: RBXScriptConnection?,
		Sets: { [string]: Folder }, -- kurulmuş sahneler; sadece seçili haritanınki görünür
		Clock: number,
		WatchAt: number, -- emote'lara yeniden bakılacak an
		MotionAt: number,
		Motion: Motion,
	},
	TeamStage
))

local SLOTS = #TeamScene.FORMATIONS
local EYE = CFrame.new(0, TeamScene.CAMERA.Y, TeamScene.CAMERA.Z)
	* CFrame.Angles(math.rad(TeamScene.CAMERA.Pitch), 0, 0)
local FOCAL = 540 / math.tan(math.rad(TeamScene.CAMERA.FieldOfView) / 2) -- tasarım pikseli
local TAG_HEIGHT, TAG_SIZE, NAME_WIDTH = 66, 27, 176 -- yan yana duran adlar birbirine girmesin
local MIN_TALL, MAX_TALL = 5.2, 7 -- stud; etiket karakterin boyuna göre, bu sınırlar içinde
local INVITE_HEIGHT = 2.7 -- boş yerdeki "+" (stud)
local WATCH_EVERY = 0.15 -- sn; oyuncular emote atıyor mu diye bakma aralığı
local SHADOW = Color3.fromRGB(20, 8, 38)
local SHADOW_CLEAR = 0.55
local LEVEL = CFrame.Angles(0, 0, math.pi / 2) -- yatık disk

-- Sahnedeki noktanın ekrandaki yeri (tasarım pikseli).
local function toScreen(position: Vector3): Vector2
	local point = EYE:PointToObjectSpace(position)
	return Vector2.new(960 + point.X / -point.Z * FOCAL, 540 - point.Y / -point.Z * FOCAL)
end

local function placeTag(slot: Slot)
	local copy = slot.Copy
	local tall = if copy then math.clamp(copy.Height, MIN_TALL, MAX_TALL) else MIN_TALL
	local tag = toScreen(slot.At + Vector3.new(0, tall + 0.9, 0))
	slot.Tag.Position = UDim2.fromOffset(tag.X, tag.Y)
	if slot.Plus then
		local plus = toScreen(slot.At + Vector3.new(0, INVITE_HEIGHT, 0))
		slot.Plus.Position = UDim2.fromOffset(plus.X, plus.Y)
	end
end

function TeamStage.new(kit: DesignKit.Kit, parent: Instance, onInvite: (() -> ())?): Stage
	local frame = DesignKit.frame(parent, "TeamFrame", 0, 0, 1920, 1080)
	local slots: { Slot } = {}
	for index = 1, SLOTS do
		local height = TAG_HEIGHT
		local tag = DesignKit.frame(frame, `Tag_{index}`, 0, 0, 420, height)
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.ZIndex = 3
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}, tag)
		-- Soul'u: nadirlik renginde yuvarlak rozet.
		local badge = DesignKit.frame(tag, "SoulFrame", 0, 0, height, height)
		badge.BackgroundColor3 = Color3.new(1, 1, 1)
		badge.BackgroundTransparency = 0
		badge.LayoutOrder = 1
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badge)
		make("UIGradient", { Rotation = 90 }, badge)
		make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4 }, badge)
		local icon = DesignKit.image(badge, "ui_fx_none", 3, 3, height - 6)
		icon.Name = "IconImage"
		icon.BackgroundTransparency = 1
		icon.ScaleType = Enum.ScaleType.Fit
		icon.ZIndex = 2
		local crown = DesignKit.image(badge, "ui_i_crown", height / 2 - 25, -44, 50)
		crown.BackgroundTransparency = 1
		crown.ZIndex = 3
		local name = kit.text(tag, "NameLabel", 0, 0, TAG_SIZE, { Flow = true })
		name.TextTruncate = Enum.TextTruncate.AtEnd
		make("UISizeConstraint", { MaxSize = Vector2.new(NAME_WIDTH, math.huge) }, name)
		name.LayoutOrder = 2
		local plus: TextButton? = nil
		if onInvite then
			local button = kit.gloss(frame, `Invite_{index}`, "Green", 0, 0, 84, 84, 58)
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Text = "+"
			button.ZIndex = 3
			button.Activated:Connect(onInvite)
			plus = button
		end
		slots[index] = {
			Goal = Vector3.zero,
			At = Vector3.zero,
			Turn = 0,
			Pose = "",
			Shadow = nil,
			Tag = tag,
			Badge = badge,
			Crown = crown,
			Name = name,
			Plus = plus,
			Member = nil,
			Copy = nil,
			Joined = 0,
			Hop = -10,
		}
	end
	return setmetatable({
		Parent = frame,
		Slots = slots,
		View = nil :: ViewportFrame?,
		World = nil :: WorldModel?,
		Posing = nil :: RBXScriptConnection?,
		Sets = {},
		Clock = 0,
		WatchAt = 0,
		MotionAt = 0,
		Motion = "Idle" :: Motion,
	}, TeamStage) :: Stage
end

function TeamStage.Open(self: Stage)
	if self.View then
		return
	end
	local view = make("ViewportFrame", {
		Name = "TeamViewport",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Ambient = Color3.fromRGB(196, 190, 220),
		LightColor = Color3.fromRGB(255, 247, 235),
		LightDirection = Vector3.new(0.4, -0.6, -1),
	}) :: ViewportFrame
	local world = make("WorldModel", {}, view) :: WorldModel
	local eye = make("Camera", { FieldOfView = TeamScene.CAMERA.FieldOfView, CFrame = EYE }, view) :: Camera
	view.CurrentCamera = eye
	for _, slot in self.Slots do
		local shadow = CharacterCopy.disc(world, CFrame.identity, "Shadow", 0, 0.04, 3.2, SHADOW)
		shadow.Transparency = 1
		slot.Shadow = shadow
	end
	view.Parent = self.Parent
	self.View, self.World = view, world
	self.Motion, self.MotionAt = "Idle", self.Clock
	self.Posing = RunService.PreSimulation:Connect(function(delta)
		for _, slot in self.Slots do
			if slot.Copy then
				slot.Copy:ApplyPose(delta)
			end
		end
	end)
end

function TeamStage.Close(self: Stage)
	for _, slot in self.Slots do
		slot.Copy = nil
		slot.Member = nil
		slot.Shadow = nil
	end
	if self.Posing then
		self.Posing:Disconnect()
		self.Posing = nil
	end
	if self.View then
		self.View:Destroy()
	end
	for _, folder in self.Sets do
		folder:Destroy() -- görünmeyen sahneler view'un dışında durur
	end
	table.clear(self.Sets)
	self.View, self.World = nil, nil
end

local function buildSet(name: string, blocks: { TeamScene.Block }): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	for _, block in blocks do
		local size = block.Size
		local spot = CFrame.new(block.At[1], block.At[2], block.At[3]) * CFrame.Angles(0, math.rad(block.Yaw or 0), 0)
		local part = Instance.new("Part")
		part.Name = block.Name
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromHex(block.Color)
		part.Transparency = block.Clear or 0
		if block.Shape == "Ball" then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(size[1], size[1], size[1])
		elseif block.Shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size[2], size[1], size[1])
			spot *= LEVEL
		else
			part.Size = Vector3.new(size[1], size[2], size[3])
		end
		part.CFrame = spot
		part.Parent = folder
	end
	return folder
end

-- Haritanın sahnesi (Open'dan sonra). Bir kez kurulur; harita değişince sadece görünen sahne değişir.
function TeamStage.SetMap(self: Stage, mapId: string)
	local view, world = self.View, self.World
	if view == nil or world == nil then
		return
	end
	local id = if TeamScene.SETS[mapId] then mapId else TeamScene.DEFAULT
	local set = TeamScene.SETS[id]
	if self.Sets[id] == nil then
		self.Sets[id] = buildSet(id, set.Blocks)
	end
	for name, folder in self.Sets do
		local parent = if name == id then world else nil
		if folder.Parent ~= parent then
			folder.Parent = parent
		end
	end
	view.Ambient = Color3.fromHex(set.Ambient)
	view.LightColor = Color3.fromHex(set.Light)
end

-- Durduğu yere göre rastgele duruş: ortadakiler ve kenardakiler ayrı listeden alır. Sahnedeki başka birinin duruşu
-- ve kendi eskisi seçilmez. Dirseği olmayan (R6) karakter sadece ona uyan duruşları alır.
local function pose(self: Stage, slot: Slot)
	local copy = slot.Copy
	if copy == nil then
		return
	end
	local x = slot.Goal.X
	local side = math.abs(x) > TeamScene.SIDE_FROM
	local usable: { TeamScene.Pose } = {}
	local fresh: { TeamScene.Pose } = {}
	for _, option in TeamScene.POSES[if side then "Side" else "Center"] do
		if option.R6 or copy.Joints.RightElbow then
			table.insert(usable, option)
			local taken = false
			for _, other in self.Slots do
				taken = taken or (other.Copy ~= nil and other.Pose == option.Name)
			end
			if not taken then
				table.insert(fresh, option)
			end
		end
	end
	local list = if #fresh > 0 then fresh else usable
	local chosen = list[math.random(#list)]
	local mirror = if side then x > 0 else math.random() < 0.5
	copy:SetPose(chosen.Joints, mirror)
	slot.Pose = chosen.Name
	slot.Turn = math.rad(chosen.Turn or 0) * -math.sign(x)
end

function TeamStage.SetMotion(self: Stage, motion: Motion)
	if self.Motion ~= motion then
		self.Motion, self.MotionAt = motion, self.Clock
		if motion == "Hop" then
			for _, slot in self.Slots do
				pose(self, slot)
			end
		end
	end
end

-- Herkes bir kez zıplar ve duruş değiştirir (harita ya da zorluk değişince).
function TeamStage.Cheer(self: Stage)
	for index, slot in self.Slots do
		slot.Hop = self.Clock + index * 0.06
		pose(self, slot)
	end
end

-- members[i] i. sırada durur. emptyText verilirse boş yerler de gösterilir (yazı ve "+"), yoksa sadece gelenler ortalanır.
function TeamStage.Set(self: Stage, members: { Member }, emptyText: string?)
	local world = self.World
	if world == nil then
		return
	end
	local spots = TeamScene.FORMATIONS[if emptyText then SLOTS else math.clamp(#members, 1, SLOTS)]
	for index, slot in self.Slots do
		local member = members[index]
		local before = slot.Member
		if slot.Copy and (member == nil or before == nil or before.UserId ~= member.UserId) then
			slot.Copy:Destroy()
			slot.Copy = nil
		end
		slot.Member = member
		local spot = spots[index]
		if spot then
			slot.Goal = Vector3.new(spot.X, 0, spot.Z)
		end
		if member == nil or before == nil then
			slot.At = slot.Goal -- yeni gelen yerine düşer, eskiler kayar
		end
		if member and slot.Copy == nil and (before == nil or before.UserId ~= member.UserId) then
			local player = Players:GetPlayerByUserId(member.UserId)
			slot.Copy = if player then CharacterCopy.new(player, world, true) else nil
			slot.Joined = self.Clock
			pose(self, slot)
			if slot.Copy == nil and member.UserId > 0 then
				-- Karakteri yok ya da düşmüş: avatarı yüklenir.
				task.spawn(function()
					local copy = CharacterCopy.fetch(member.UserId, world, true)
					local now = slot.Member
					if copy and (now == nil or now.UserId ~= member.UserId or slot.Copy ~= nil) then
						copy:Destroy()
					elseif copy then
						slot.Copy, slot.Joined = copy, self.Clock
						pose(self, slot)
						placeTag(slot)
					end
				end)
			end
		end
		slot.Tag.Visible = member ~= nil or emptyText ~= nil
		slot.Name.Text = if member then member.Name else emptyText or ""
		slot.Name.TextTransparency = if member then 0 else 0.15
		local soul = if member and member.Soul then Config.Souls[member.Soul] else nil
		slot.Badge.Visible = soul ~= nil or (member ~= nil and member.Leader == true)
		slot.Crown.Visible = member ~= nil and member.Leader == true
		if slot.Plus then
			slot.Plus.Visible = member == nil and emptyText ~= nil
		end
		local tone = DesignKit.TILE_COLORS[if soul then soul.Rarity else "Purple"]
		local gradient = slot.Badge:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = ColorSequence.new(tone.Top, tone.Bottom)
		end
		UiBuild.setIcon(slot.Badge, if soul then soul.IconAssetId else nil)
		placeTag(slot)
	end
end

local function fall(k: number): number
	-- 1'den 0'a, sonda küçük bir sekmeyle.
	return if k < 0.7 then 1 - (k / 0.7) ^ 2 else 0.1 * math.sin((k - 0.7) / 0.3 * math.pi)
end

function TeamStage.Step(self: Stage, delta: number)
	self.Clock += delta
	local clock, since = self.Clock, self.Clock - self.MotionAt
	local glide = 1 - math.exp(-delta * 8)
	local watch = clock >= self.WatchAt
	if watch then
		self.WatchAt = clock + WATCH_EVERY
	end
	for index, slot in self.Slots do
		local copy = slot.Copy
		if copy and watch then
			copy:Watch()
		end
		if (slot.Goal - slot.At).Magnitude > 0.01 then
			slot.At = slot.At:Lerp(slot.Goal, glide)
			placeTag(slot)
		end
		local shade = 1
		if copy then
			local lift, turn = 0, 0
			local join = clock - slot.Joined
			if join < 0.55 then
				lift = fall(join / 0.55) * 9
			end
			local hop = clock - slot.Hop
			if hop > 0 and hop < 0.45 then
				lift += math.sin(hop / 0.45 * math.pi) * 1
			end
			if self.Motion == "Hop" and not copy.Emoting then
				-- Saniyede bir küçük zıplama, sırayla; arada duruş görünür. Emote atan zıplamaz.
				local beat = (since - index * 0.1) % 1
				lift += if since > index * 0.1 and beat < 0.35 then math.sin(beat / 0.35 * math.pi) * 0.7 else 0
			elseif self.Motion == "Gone" then
				local k = math.clamp((since - index * 0.08) / 0.9, 0, 1)
				lift += k * k * 16
				turn = k * k * 9
			end
			local at = slot.At
			local facing = math.pi + math.atan2(-at.X, TeamScene.CAMERA.Z - at.Z) + slot.Turn
			copy:Place(CFrame.new(at + Vector3.new(0, lift, 0)) * CFrame.Angles(0, facing + turn, 0))
			shade = SHADOW_CLEAR + (1 - SHADOW_CLEAR) * math.clamp(lift / 5, 0, 1)
		end
		local shadow = slot.Shadow
		if shadow then
			shadow.CFrame = CFrame.new(slot.At.X, 0.06, slot.At.Z) * LEVEL
			shadow.Transparency = shade
		end
	end
end

return TeamStage
