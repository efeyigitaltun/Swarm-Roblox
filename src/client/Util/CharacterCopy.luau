--!strict
-- Bir oyuncunun karakterinin sahnelik kopyası (ViewportFrame > WorldModel içinde): scriptsiz, çarpışmasız, bekleme
-- animasyonu oynar. SoulStage (envanterdeki karakter) ve TeamStage (oda, run sonu) kullanır.
local Players = game:GetService("Players")

local CharacterCopy = {}
CharacterCopy.__index = CharacterCopy

export type Copy = typeof(setmetatable(
	{} :: {
		Model: Model,
		Root: BasePart,
		Feet: number,
		Height: number,
		Joints: { [string]: Joint },
	},
	CharacterCopy
))
-- Eklem: duruş animasyonun üstüne Transform ile eklenir (R6'da Motor6D, R15'te AnimationConstraint; SoulStage gibi).
type Joint = {
	Motor: Motor6D | AnimationConstraint,
	Rest: CFrame, -- eklemin bağlı olduğu parçadaki dönüşü
	Offset: CFrame?,
	Base: CFrame, -- animasyonun son verdiği poz
	Written: CFrame?, -- bizim son yazdığımız
}

-- Duruş verilen karakter kendi bekleme animasyonu yerine sakin Roblox animasyonunu oynar: özel paketlerin kolları
-- savuran beklemesi duruşu bozar.
local CALM_IDLE = { R15 = "rbxassetid://507766388", R6 = "rbxassetid://180435571" }

local function findJoints(model: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, object in model:GetDescendants() do
		local name = string.gsub(object.Name, " ", "") -- R6: "Right Shoulder"
		if object:IsA("Motor6D") then
			joints[name] = { Motor = object, Rest = object.C0.Rotation, Base = object.Transform }
		elseif object:IsA("AnimationConstraint") and object.Attachment0 then
			joints[name] = { Motor = object, Rest = object.Attachment0.CFrame.Rotation, Base = object.Transform }
		end
	end
	return joints
end

local function setup(copy: Model, world: WorldModel, calm: boolean?): Copy?
	copy.Name = "CharacterCopy"
	local animate = copy:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local animation = idle and idle:FindFirstChildOfClass("Animation")
	local idleId = if animation then animation.AnimationId else nil
	for _, object in copy:GetDescendants() do
		if object:IsA("BasePart") then
			object.CanCollide = false
			object.CanQuery = false
			object.CanTouch = false
			object.Massless = true
			object.LocalTransparencyModifier = 0
			object.Anchored = object.Name == "HumanoidRootPart"
		elseif
			object:IsA("LuaSourceContainer")
			or object:IsA("Tool")
			or object:IsA("ForceField")
			or object:IsA("Highlight")
			or object:IsA("BillboardGui")
			or object:IsA("Sound")
		then
			object:Destroy()
		end
	end
	local body = copy:FindFirstChildOfClass("Humanoid")
	local root = copy:FindFirstChild("HumanoidRootPart")
	if body == nil or root == nil or not root:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	body.EvaluateStateMachine = false
	body.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	body.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	copy.Parent = world
	local self: Copy = setmetatable({
		Model = copy,
		Root = root,
		Feet = if body.RigType == Enum.HumanoidRigType.R6 then 3 else body.HipHeight + root.Size.Y / 2,
		Height = copy:GetExtentsSize().Y,
		Joints = findJoints(copy),
	}, CharacterCopy)
	if calm then
		idleId = if body.RigType == Enum.HumanoidRigType.R6 then CALM_IDLE.R6 else CALM_IDLE.R15
	end
	local animator = body:FindFirstChildOfClass("Animator")
	if animator and idleId then
		local clip = Instance.new("Animation")
		clip.AnimationId = idleId
		local ok, track = pcall(animator.LoadAnimation, animator, clip)
		if ok then
			track.Looped = true
			track:Play()
		end
	end
	return self
end

-- Oyuncunun o anki karakteri. Karakter yoksa ya da ölüyse nil (fetch kullanın). world ekrana girmiş olmalı, yoksa
-- animasyon başlamaz. calm: duruş verilecek (SetPose), sakin bekleme animasyonu oynar.
function CharacterCopy.new(player: Player, world: WorldModel, calm: boolean?): Copy?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.RootPart == nil or humanoid.Health <= 0 then
		return nil
	end
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	return if copy then setup(copy, world, calm) else nil
end

-- Oyuncunun avatarı sunucudan yüklenir (bekler); yüklenemezse nil.
function CharacterCopy.fetch(userId: number, world: WorldModel, calm: boolean?): Copy?
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromUserIdAsync(userId)
	end)
	if not ok or world.Parent == nil then
		return nil
	end
	return setup(model, world, calm)
end

-- spot: ayakların bastığı yer; karakter spot'un -Z yönüne bakar.
function CharacterCopy.Place(self: Copy, spot: CFrame)
	local model = self.Model
	model:PivotTo(spot * CFrame.new(0, self.Feet, 0) * self.Root.CFrame:ToObjectSpace(model:GetPivot()))
end

-- turns: eklem adı -> { öne/yukarı, sola dönüş, sağa açılma } (derece, eklemin bağlı olduğu parçanın eksenlerinde).
-- mirror: duruşun ayna görüntüsü (sağ ve sol yer değiştirir). Verilmeyen eklem animasyonda kalır.
function CharacterCopy.SetPose(self: Copy, turns: { [string]: { number } }, mirror: boolean?)
	for name, joint in self.Joints do
		local source = name
		if mirror then
			source = if string.find(name, "^Right")
				then "Left" .. string.sub(name, 6)
				elseif string.find(name, "^Left") then "Right" .. string.sub(name, 5)
				else name
		end
		local turn = turns[source]
		if turn then
			local side = if mirror then -1 else 1
			local rotation = CFrame.Angles(0, 0, math.rad(turn[3]) * side)
				* CFrame.Angles(0, math.rad(turn[2]) * side, 0)
				* CFrame.Angles(math.rad(turn[1]), 0, 0)
			joint.Offset = joint.Rest:Inverse() * rotation * joint.Rest
		elseif joint.Offset then
			joint.Offset = CFrame.identity
		end
	end
end

-- Animasyondan sonra, fizikten önce (PreSimulation) her karede çağrılır.
function CharacterCopy.ApplyPose(self: Copy)
	for _, joint in self.Joints do
		local offset = joint.Offset
		if offset == nil then
			continue
		end
		local motor = joint.Motor
		if motor.Transform ~= joint.Written then
			joint.Base = motor.Transform
		end
		motor.Transform = offset * joint.Base
		joint.Written = motor.Transform
	end
end

function CharacterCopy.Destroy(self: Copy)
	self.Model:Destroy()
end

-- Kaidenin yatık diski: üst yüzü spot'un y kadar üstünde.
function CharacterCopy.disc(
	world: Instance,
	spot: CFrame,
	name: string,
	y: number,
	thickness: number,
	diameter: number,
	color: Color3
): Part
	local object = Instance.new("Part")
	object.Name = name
	object.Anchored = true
	object.CanCollide = false
	object.CastShadow = false
	object.Material = Enum.Material.SmoothPlastic
	object.Shape = Enum.PartType.Cylinder
	object.Size = Vector3.new(thickness, diameter, diameter)
	object.CFrame = spot * CFrame.new(0, y - thickness / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	object.Color = color
	object.Parent = world
	return object
end

return CharacterCopy
