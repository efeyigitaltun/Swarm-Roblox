--!strict
-- Takım sahnesi: oyuncuların kendi karakterleri renkli kaidelerin üstünde (tek ViewportFrame), başlarının üstünde
-- Soul'u ve adı. Oda ekranı ve run sonu kullanır. Ölçüler 1920x1080 tasarım pikseli; sahne o alanın tamamını kaplar.
-- Open: sahne kurulur, Close: silinir (kapalıyken bellekte karakter durmaz). Step her karede çağrılır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CharacterCopy = require(script.Parent.CharacterCopy)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make

-- Oturma yeri: sahnedeki nokta ve başın üstündeki etiketin yeri (tasarım pikseli).
export type Seat = { X: number, Z: number, TagX: number, TagY: number, Small: boolean?, Color: string }
export type Member = { UserId: number, Soul: string?, Name: string, Leader: boolean?, Dim: boolean? }
export type Motion = "Idle" | "Hop" | "Gone"
type Slot = {
	Seat: Seat,
	Spot: CFrame,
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
		Clock: number,
		MotionAt: number,
		Motion: Motion,
	},
	TeamStage
))

-- Kamera: iki öndeki kaide yan yana, arkadakiler yanlarda ve daha küçük görünür.
local FIELD_OF_VIEW = 30
local CAMERA = CFrame.new(0, 9.05, 34) * CFrame.Angles(math.rad(-8.5), 0, 0)
TeamStage.SEATS = {
	{ X = -2.75, Z = 0, TagX = 785, TagY = 382, Color = "Purple" },
	{ X = 2.75, Z = 0, TagX = 1135, TagY = 382, Color = "Blue" },
	{ X = -9.2, Z = -14, TagX = 556, TagY = 330, Small = true, Color = "Red" },
	{ X = 9.2, Z = -14, TagX = 1364, TagY = 330, Small = true, Color = "Teal" },
} :: { Seat }

function TeamStage.new(kit: DesignKit.Kit, parent: Instance, seats: { Seat }, onInvite: (() -> ())?): Stage
	local frame = DesignKit.frame(parent, "TeamFrame", 0, 0, 1920, 1080)
	local slots: { Slot } = {}
	for index, seat in seats do
		local size, height = if seat.Small then 24 else 29, if seat.Small then 54 else 66
		local tag = DesignKit.frame(frame, `Tag_{index}`, seat.TagX, seat.TagY, 420, height)
		tag.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.ZIndex = 3
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 14),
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
		local name = kit.text(tag, "NameLabel", 0, 0, size, { Flow = true })
		name.LayoutOrder = 2
		local plus: TextButton? = nil
		if onInvite then
			local button = kit.gloss(
				frame,
				`Invite_{index}`,
				"Green",
				seat.TagX - 42,
				seat.TagY + (if seat.Small then 90 else 150),
				84,
				84,
				58
			)
			button.Text = "+"
			button.ZIndex = 3
			button.Activated:Connect(onInvite)
			plus = button
		end
		slots[index] = {
			Seat = seat,
			Spot = CFrame.new(seat.X, 0, seat.Z) * CFrame.Angles(0, math.pi + math.atan2(-seat.X, 34 - seat.Z), 0),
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
		Clock = 0,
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
	local eye = make("Camera", { FieldOfView = FIELD_OF_VIEW, CFrame = CAMERA }, view) :: Camera
	view.CurrentCamera = eye
	for _, slot in self.Slots do
		local tone = DesignKit.TILE_COLORS[slot.Seat.Color]
		local spot = CFrame.new(slot.Spot.Position)
		CharacterCopy.disc(world, spot, "Top", 0, 0.14, 4.3, tone.Top:Lerp(Color3.new(1, 1, 1), 0.35))
		CharacterCopy.disc(world, spot, "Ring", -0.06, 0.2, 4.75, Color3.fromRGB(255, 214, 110))
		CharacterCopy.disc(world, spot, "Step", -0.12, 0.42, 5.3, tone.Top)
		CharacterCopy.disc(world, spot, "Base", -0.48, 0.5, 5.45, tone.Bottom)
	end
	view.Parent = self.Parent
	self.View, self.World = view, world
	self.Motion, self.MotionAt = "Idle", self.Clock
end

function TeamStage.Close(self: Stage)
	for _, slot in self.Slots do
		slot.Copy = nil
		slot.Member = nil
	end
	if self.View then
		self.View:Destroy()
	end
	self.View, self.World = nil, nil
end

function TeamStage.SetMotion(self: Stage, motion: Motion)
	if self.Motion ~= motion then
		self.Motion, self.MotionAt = motion, self.Clock
	end
end

-- Herkes bir kez zıplar (harita ya da zorluk değişince).
function TeamStage.Cheer(self: Stage)
	for index, slot in self.Slots do
		slot.Hop = self.Clock + index * 0.06
	end
end

-- members[i] i. kaidede durur; boş yerlerde emptyText yazar.
function TeamStage.Set(self: Stage, members: { Member }, emptyText: string?)
	local world = self.World
	if world == nil then
		return
	end
	for index, slot in self.Slots do
		local member = members[index]
		local before = slot.Member
		if slot.Copy and (member == nil or before == nil or before.UserId ~= member.UserId) then
			slot.Copy:Destroy()
			slot.Copy = nil
		end
		slot.Member = member
		if member and slot.Copy == nil and (before == nil or before.UserId ~= member.UserId) then
			local player = Players:GetPlayerByUserId(member.UserId)
			slot.Copy = if player then CharacterCopy.new(player, world) else nil
			slot.Joined = self.Clock
			if slot.Copy == nil and member.UserId > 0 then
				-- Karakteri yok ya da düşmüş: avatarı yüklenir.
				task.spawn(function()
					local copy = CharacterCopy.fetch(member.UserId, world)
					local now = slot.Member
					if copy and (now == nil or now.UserId ~= member.UserId or slot.Copy ~= nil) then
						copy:Destroy()
					elseif copy then
						slot.Copy, slot.Joined = copy, self.Clock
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
			slot.Plus.Visible = member == nil
		end
		local tone = DesignKit.TILE_COLORS[if soul then soul.Rarity else "Purple"]
		local gradient = slot.Badge:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = ColorSequence.new(tone.Top, tone.Bottom)
		end
		UiBuild.setIcon(slot.Badge, if soul then soul.IconAssetId else nil)
	end
end

local function fall(k: number): number
	-- 1'den 0'a, sonda küçük bir sekmeyle.
	return if k < 0.7 then 1 - (k / 0.7) ^ 2 else 0.1 * math.sin((k - 0.7) / 0.3 * math.pi)
end

function TeamStage.Step(self: Stage, delta: number)
	self.Clock += delta
	local clock, since = self.Clock, self.Clock - self.MotionAt
	for index, slot in self.Slots do
		local copy = slot.Copy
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
			if self.Motion == "Hop" then
				lift += math.abs(math.sin((since + index * 0.12) * 6.3)) * 0.8
			elseif self.Motion == "Gone" then
				local k = math.clamp((since - index * 0.08) / 0.9, 0, 1)
				lift += k * k * 16
				turn = k * k * 9
			end
			copy:Place(slot.Spot * CFrame.new(0, lift, 0) * CFrame.Angles(0, turn, 0))
		end
	end
end

return TeamStage
