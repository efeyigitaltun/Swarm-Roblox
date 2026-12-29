--!strict
-- Soul yeteneklerinin karakter hareketi (sadece görsel): poz anahtarlarını örnekler, R15 eklemlerinin Transform'una
-- yazar. Poz tabloları Soul başına ayrı modüldedir (BlastGodPose, ArchwizardPose).
-- Açılar derece (YXZ sırası), eklemin durduğu yere göre; Drop: gövdenin 3 stud yüksekliğindeki kök için alçalması;
-- Prop: eldeki silahın ek dönüşü (derece).
export type Key = { Time: number, Ease: string, Drop: number, Prop: number?, Angles: { [string]: Vector3 } }
export type Joint = { Motor: any, Rest: CFrame, Base: CFrame, Written: CFrame? } -- Motor6D ya da AnimationConstraint (ikisinde de Transform)
export type Joints = { [string]: Joint }

local NAMES = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"LeftUpperArm",
	"RightLowerArm",
	"LeftLowerArm",
	"RightHand",
	"LeftHand",
	"RightUpperLeg",
	"LeftUpperLeg",
	"RightLowerLeg",
	"LeftLowerLeg",
	"RightFoot",
	"LeftFoot",
}
-- Yürürken animasyona bırakılabilen eklemler.
local LOWER = {
	LowerTorso = true,
	RightUpperLeg = true,
	LeftUpperLeg = true,
	RightLowerLeg = true,
	LeftLowerLeg = true,
	RightFoot = true,
	LeftFoot = true,
}

local EASES: { [string]: (number) -> number } = {
	smooth = function(t)
		return t * t * (3 - 2 * t)
	end,
	out = function(t)
		return 1 - (1 - t) ^ 3
	end,
	linear = function(t)
		return t
	end,
	accelerate = function(t)
		return t * t
	end,
}

local SkillPose = {}

-- Eklem açılarını out'a yazar; gövdenin alçalmasını ve silahın dönüşünü döner.
function SkillPose.Sample(keys: { Key }, time: number, out: { [string]: CFrame }): (number, number)
	local index = 2
	while index < #keys and time > keys[index].Time do
		index += 1
	end
	local a, b = keys[index - 1], keys[index]
	local share = EASES[b.Ease](math.clamp((time - a.Time) / (b.Time - a.Time), 0, 1))
	for _, name in NAMES do
		local from, to = a.Angles[name] or Vector3.zero, b.Angles[name] or Vector3.zero
		local angles = from:Lerp(to, share)
		out[name] = CFrame.fromEulerAnglesYXZ(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	end
	local propA, propB = a.Prop or 0, b.Prop or 0
	return a.Drop + (b.Drop - a.Drop) * share, propA + (propB - propA) * share
end

-- Eklemi çevirdiği parçadan bulur (R15: Motor6D ya da AnimationConstraint). R6'da boş döner.
function SkillPose.JointsOf(character: Model): Joints
	local joints: Joints = {}
	for _, object in character:GetDescendants() do
		local limb: Instance?
		local rest = CFrame.identity
		if object:IsA("Motor6D") then
			limb, rest = object.Part1, object.C0.Rotation
		elseif object:IsA("AnimationConstraint") and object.Attachment0 and object.Attachment1 then
			limb, rest = object.Attachment1.Parent, object.Attachment0.CFrame.Rotation
		end
		if limb and limb.Parent == character and table.find(NAMES, limb.Name) then
			joints[limb.Name] = { Motor = object, Rest = rest, Base = (object :: any).Transform }
		end
	end
	return joints
end

-- Kökün yerden yüksekliğinin standart karaktere oranı (Drop bununla çarpılır).
function SkillPose.HeightScale(character: Model, root: BasePart): number
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return if humanoid then (humanoid.HipHeight + root.Size.Y / 2) / 3 else 1
end

-- PreSimulation'da çağrılır: animasyonun o karedeki pozunun üstüne gelir. lowerWeight: bel ve bacakların ağırlığı.
function SkillPose.Write(joints: Joints, pose: { [string]: CFrame }, drop: number, weight: number, lowerWeight: number)
	for name, joint in joints do
		local motor = joint.Motor
		if motor.Transform ~= joint.Written then
			joint.Base = motor.Transform
		end
		local goal = pose[name]
		if name == "LowerTorso" then
			goal = CFrame.new(0, drop, 0) * goal
		end
		-- Poz, bağlı olduğu parçanın eksenlerindedir.
		local share = if (LOWER :: any)[name] then lowerWeight else weight
		motor.Transform = joint.Base:Lerp(joint.Rest:Inverse() * goal * joint.Rest, share)
		joint.Written = motor.Transform
	end
end

function SkillPose.Restore(joints: Joints)
	for _, joint in joints do
		if joint.Written and joint.Motor.Parent and joint.Motor.Transform == joint.Written then
			joint.Motor.Transform = joint.Base
		end
	end
end

return SkillPose
