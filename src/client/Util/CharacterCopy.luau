--!strict
-- Bir oyuncunun karakterinin sahnelik kopyası (ViewportFrame > WorldModel içinde): scriptsiz, çarpışmasız, bekleme
-- animasyonu oynar. SoulStage (envanterdeki karakter) ve TeamStage (oda, run sonu) kullanır.
local Players = game:GetService("Players")

local CharacterCopy = {}
CharacterCopy.__index = CharacterCopy

export type Copy = typeof(setmetatable(
	{} :: { Model: Model, Root: BasePart, Feet: number, Height: number },
	CharacterCopy
))

local function setup(copy: Model, world: WorldModel): Copy?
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
	}, CharacterCopy)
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
-- animasyon başlamaz.
function CharacterCopy.new(player: Player, world: WorldModel): Copy?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.RootPart == nil or humanoid.Health <= 0 then
		return nil
	end
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	return if copy then setup(copy, world) else nil
end

-- Oyuncunun avatarı sunucudan yüklenir (bekler); yüklenemezse nil.
function CharacterCopy.fetch(userId: number, world: WorldModel): Copy?
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromUserIdAsync(userId)
	end)
	if not ok or world.Parent == nil then
		return nil
	end
	return setup(model, world)
end

-- spot: ayakların bastığı yer; karakter spot'un -Z yönüne bakar.
function CharacterCopy.Place(self: Copy, spot: CFrame)
	local model = self.Model
	model:PivotTo(spot * CFrame.new(0, self.Feet, 0) * self.Root.CFrame:ToObjectSpace(model:GetPivot()))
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
)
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
end

return CharacterCopy
