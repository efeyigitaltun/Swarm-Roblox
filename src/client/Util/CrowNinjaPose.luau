--!strict
-- Crow Ninja'nın hareketleri (sadece görsel). Q: elini bir gözüne götürüp başını öne atarak keskin bir bakış atar. Ulti:
-- olduğu yerde durur, eğik başını kaldırıp tek gözünü açar ve öyle bekler.
local SkillPose = require(script.Parent.SkillPose)

local SKILL: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(14, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(34, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 6),
			LeftUpperLeg = Vector3.new(14, 0, -6),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 0.08,
		Ease = "out",
		Drop = -0.19,
		Angles = {
			LowerTorso = Vector3.new(-8, -16, 0),
			UpperTorso = Vector3.new(-10, -8, 0),
			Head = Vector3.new(-6, 18, 0),
			RightUpperArm = Vector3.new(87, 34, -27),
			LeftUpperArm = Vector3.new(38, -20, -26),
			RightLowerArm = Vector3.new(76, 0, 0),
			LeftLowerArm = Vector3.new(88, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 12),
			LeftUpperLeg = Vector3.new(52, 0, -12),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.17,
		Ease = "smooth",
		Drop = -0.13,
		Angles = {
			LowerTorso = Vector3.new(-12, -18, 0),
			UpperTorso = Vector3.new(-14, -10, 0),
			Head = Vector3.new(14, 24, 0),
			RightUpperArm = Vector3.new(82, 40, -22),
			LeftUpperArm = Vector3.new(46, -24, -26),
			RightLowerArm = Vector3.new(84, 0, 0),
			LeftLowerArm = Vector3.new(84, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 12),
			LeftUpperLeg = Vector3.new(52, 0, -12),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.26,
		Ease = "out",
		Drop = -0.17,
		Angles = {
			LowerTorso = Vector3.new(-9, -12, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(12, 16, 0),
			RightUpperArm = Vector3.new(40, 14, 4),
			LeftUpperArm = Vector3.new(40, -18, -26),
			RightLowerArm = Vector3.new(70, 0, 0),
			LeftLowerArm = Vector3.new(80, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 12),
			LeftUpperLeg = Vector3.new(52, 0, -12),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.36,
		Ease = "smooth",
		Drop = -0.17,
		Angles = {
			LowerTorso = Vector3.new(-9, -12, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(12, 16, 0),
			RightUpperArm = Vector3.new(40, 14, 4),
			LeftUpperArm = Vector3.new(40, -18, -26),
			RightLowerArm = Vector3.new(70, 0, 0),
			LeftLowerArm = Vector3.new(80, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 12),
			LeftUpperLeg = Vector3.new(52, 0, -12),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(14, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(34, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 6),
			LeftUpperLeg = Vector3.new(14, 0, -6),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
}

local ULTIMATE: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(14, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(34, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 6),
			LeftUpperLeg = Vector3.new(14, 0, -6),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 0.14,
		Ease = "out",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(-3, -8, 0),
			UpperTorso = Vector3.new(-10, -4, 0),
			Head = Vector3.new(-26, 8, 0),
			RightUpperArm = Vector3.new(6, 0, 10),
			LeftUpperArm = Vector3.new(44, -14, -18),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(78, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 10),
			LeftUpperLeg = Vector3.new(8, 0, -10),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-10, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.36,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(-3, -8, 0),
			UpperTorso = Vector3.new(-10, -4, 0),
			Head = Vector3.new(-26, 8, 0),
			RightUpperArm = Vector3.new(6, 0, 10),
			LeftUpperArm = Vector3.new(44, -14, -18),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(78, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 10),
			LeftUpperLeg = Vector3.new(8, 0, -10),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-10, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "out",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(2, -10, 0),
			UpperTorso = Vector3.new(6, -4, 0),
			Head = Vector3.new(18, 10, 0),
			RightUpperArm = Vector3.new(-10, 0, 20),
			LeftUpperArm = Vector3.new(52, -16, -20),
			RightLowerArm = Vector3.new(12, 0, 0),
			LeftLowerArm = Vector3.new(66, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 10),
			LeftUpperLeg = Vector3.new(8, 0, -10),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-10, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.95,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(3, -10, 0),
			UpperTorso = Vector3.new(8, -4, 0),
			Head = Vector3.new(22, 10, 0),
			RightUpperArm = Vector3.new(-12, 0, 24),
			LeftUpperArm = Vector3.new(54, -16, -20),
			RightLowerArm = Vector3.new(10, 0, 0),
			LeftLowerArm = Vector3.new(62, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 10),
			LeftUpperLeg = Vector3.new(8, 0, -10),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-10, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 1.2,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(14, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(34, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 6),
			LeftUpperLeg = Vector3.new(14, 0, -6),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
}

local FADE_IN = 0.05 -- sn
local FADE_OUT = 0.14 -- sn; yürüme animasyonuna dönüş

local CrowNinjaPose = {}

CrowNinjaPose.SkillTime = 0.5 -- sn
CrowNinjaPose.UltimateTime = 1.2
CrowNinjaPose.SkillOpen = 0.17 -- sn; gözün açıldığı an
CrowNinjaPose.UltimateOpen = 0.4

-- Pozun animasyona karşı ağırlığı.
function CrowNinjaPose.Weight(time: number, ultimate: boolean): number
	local last = if ultimate then CrowNinjaPose.UltimateTime else CrowNinjaPose.SkillTime
	return math.clamp(math.min(time / FADE_IN, (last - time) / FADE_OUT), 0, 1)
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function CrowNinjaPose.Sample(time: number, ultimate: boolean, out: { [string]: CFrame }): number
	return (SkillPose.Sample(if ultimate then ULTIMATE else SKILL, time, out))
end

return CrowNinjaPose
