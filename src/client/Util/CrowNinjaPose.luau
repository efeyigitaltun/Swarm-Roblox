--!strict
-- Crow Ninja'nın hareketleri (sadece görsel). Q: elini bir gözüne götürür, bakar, elini öne açar. Ulti: başını eğip elini
-- gözüne götürür, sonra doğrulup kollarını iki yana açar.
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
		Drop = -0.16,
		Angles = {
			LowerTorso = Vector3.new(-10, -18, 0),
			UpperTorso = Vector3.new(-12, -10, 0),
			Head = Vector3.new(4, 24, 0),
			RightUpperArm = Vector3.new(89, 34, -27),
			LeftUpperArm = Vector3.new(42, -24, -26),
			RightLowerArm = Vector3.new(76, 0, 0),
			LeftLowerArm = Vector3.new(92, 0, 0),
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
		Drop = -0.22,
		Angles = {
			LowerTorso = Vector3.new(-4, 14, 0),
			UpperTorso = Vector3.new(-4, 18, 0),
			Head = Vector3.new(10, -28, 0),
			RightUpperArm = Vector3.new(84, -30, 36),
			LeftUpperArm = Vector3.new(10, 0, -34),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(60, 0, 0),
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
		Drop = -0.22,
		Angles = {
			LowerTorso = Vector3.new(-4, 14, 0),
			UpperTorso = Vector3.new(-4, 18, 0),
			Head = Vector3.new(10, -28, 0),
			RightUpperArm = Vector3.new(84, -30, 36),
			LeftUpperArm = Vector3.new(10, 0, -34),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(60, 0, 0),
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
			LowerTorso = Vector3.new(-6, 0, 0),
			UpperTorso = Vector3.new(-22, 0, 0),
			Head = Vector3.new(-22, 0, 0),
			RightUpperArm = Vector3.new(87, 34, -27),
			LeftUpperArm = Vector3.new(26, 0, -20),
			RightLowerArm = Vector3.new(80, 0, 0),
			LeftLowerArm = Vector3.new(70, 0, 0),
			RightUpperLeg = Vector3.new(4, 0, 20),
			LeftUpperLeg = Vector3.new(4, 0, -20),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-12, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.36,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(-6, 0, 0),
			UpperTorso = Vector3.new(-22, 0, 0),
			Head = Vector3.new(-22, 0, 0),
			RightUpperArm = Vector3.new(87, 34, -27),
			LeftUpperArm = Vector3.new(26, 0, -20),
			RightLowerArm = Vector3.new(80, 0, 0),
			LeftLowerArm = Vector3.new(70, 0, 0),
			RightUpperLeg = Vector3.new(4, 0, 20),
			LeftUpperLeg = Vector3.new(4, 0, -20),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-12, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "out",
		Drop = 0.08,
		Angles = {
			LowerTorso = Vector3.new(4, 0, 0),
			UpperTorso = Vector3.new(12, 0, 0),
			Head = Vector3.new(16, 0, 0),
			RightUpperArm = Vector3.new(28, 0, 84),
			LeftUpperArm = Vector3.new(28, 0, -84),
			RightLowerArm = Vector3.new(24, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightUpperLeg = Vector3.new(4, 0, 20),
			LeftUpperLeg = Vector3.new(4, 0, -20),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-12, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.95,
		Ease = "smooth",
		Drop = 0.08,
		Angles = {
			LowerTorso = Vector3.new(5, 0, 0),
			UpperTorso = Vector3.new(14, 0, 0),
			Head = Vector3.new(20, 0, 0),
			RightUpperArm = Vector3.new(24, 0, 92),
			LeftUpperArm = Vector3.new(24, 0, -92),
			RightLowerArm = Vector3.new(18, 0, 0),
			LeftLowerArm = Vector3.new(18, 0, 0),
			RightUpperLeg = Vector3.new(4, 0, 20),
			LeftUpperLeg = Vector3.new(4, 0, -20),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-12, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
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
