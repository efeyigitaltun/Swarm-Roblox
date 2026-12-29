--!strict
-- Insect Pillar'ın Q hareketi (sadece görsel): kılıcı geri çeker, tek hamlede öne saplar, yana silkeler.
local SkillPose = require(script.Parent.SkillPose)

local KEYS: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(20, 0, 14),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(28, 0, 0),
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
		Drop = -0.30,
		Angles = {
			LowerTorso = Vector3.new(-6, -44, 0),
			UpperTorso = Vector3.new(-6, -26, 0),
			Head = Vector3.new(10, 66, 0),
			RightUpperArm = Vector3.new(-34, 10, 30),
			LeftUpperArm = Vector3.new(96, -30, 0),
			RightLowerArm = Vector3.new(122, 0, 0),
			LeftLowerArm = Vector3.new(14, 0, 0),
			RightUpperLeg = Vector3.new(-6, 0, 14),
			LeftUpperLeg = Vector3.new(58, 0, -12),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(44, 0, 0),
			LeftFoot = Vector3.new(16, 0, 0),
		},
	},
	{
		Time = 0.13,
		Ease = "out",
		Drop = -0.48,
		Angles = {
			LowerTorso = Vector3.new(-26, 34, 0),
			UpperTorso = Vector3.new(-10, 30, 0),
			Head = Vector3.new(30, -58, 0),
			RightUpperArm = Vector3.new(122, -58, 0),
			LeftUpperArm = Vector3.new(-50, 0, -34),
			RightLowerArm = Vector3.new(2, 0, 0),
			LeftLowerArm = Vector3.new(12, 0, 0),
			RightUpperLeg = Vector3.new(92, 0, 10),
			LeftUpperLeg = Vector3.new(-36, 0, -8),
			RightLowerLeg = Vector3.new(-84, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(34, 0, 0),
		},
	},
	{
		Time = 0.17,
		Ease = "out",
		Drop = -0.56,
		Angles = {
			LowerTorso = Vector3.new(-30, 38, 0),
			UpperTorso = Vector3.new(-12, 34, 0),
			Head = Vector3.new(34, -64, 0),
			RightUpperArm = Vector3.new(126, -62, 0),
			LeftUpperArm = Vector3.new(-60, 0, -38),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightUpperLeg = Vector3.new(98, 0, 10),
			LeftUpperLeg = Vector3.new(-40, 0, -8),
			RightLowerLeg = Vector3.new(-92, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(24, 0, 0),
			LeftFoot = Vector3.new(38, 0, 0),
		},
	},
	{
		Time = 0.27,
		Ease = "smooth",
		Drop = -0.48,
		Angles = {
			LowerTorso = Vector3.new(-26, 34, 0),
			UpperTorso = Vector3.new(-10, 30, 0),
			Head = Vector3.new(30, -58, 0),
			RightUpperArm = Vector3.new(122, -58, 0),
			LeftUpperArm = Vector3.new(-50, 0, -34),
			RightLowerArm = Vector3.new(2, 0, 0),
			LeftLowerArm = Vector3.new(12, 0, 0),
			RightUpperLeg = Vector3.new(92, 0, 10),
			LeftUpperLeg = Vector3.new(-36, 0, -8),
			RightLowerLeg = Vector3.new(-84, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(34, 0, 0),
		},
	},
	{
		Time = 0.36,
		Ease = "out",
		Drop = 0.03,
		Angles = {
			LowerTorso = Vector3.new(-6, -10, 0),
			UpperTorso = Vector3.new(-4, -14, 0),
			Head = Vector3.new(8, 20, 0),
			RightUpperArm = Vector3.new(30, 0, 66),
			LeftUpperArm = Vector3.new(-10, 0, -16),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(24, 0, 8),
			LeftUpperLeg = Vector3.new(-14, 0, -8),
			RightLowerLeg = Vector3.new(-28, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(6, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 0.42,
		Ease = "smooth",
		Drop = 0.03,
		Angles = {
			LowerTorso = Vector3.new(-6, -10, 0),
			UpperTorso = Vector3.new(-4, -14, 0),
			Head = Vector3.new(8, 20, 0),
			RightUpperArm = Vector3.new(30, 0, 66),
			LeftUpperArm = Vector3.new(-10, 0, -16),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(24, 0, 8),
			LeftUpperLeg = Vector3.new(-14, 0, -8),
			RightLowerLeg = Vector3.new(-28, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(6, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 0.55,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(20, 0, 14),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(28, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 6),
			LeftUpperLeg = Vector3.new(14, 0, -6),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-18, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
}

local FADE_IN = 0.04 -- sn
local FADE_OUT = { 0.42, 0.55 } -- sn; yürüme animasyonuna dönüş

local InsectPillarPose = {}

InsectPillarPose.Stab = 0.1 -- sn; kılıcın öne vardığı an (hedeflerdeki saplamalar buna uyar)
InsectPillarPose.Turned = 0.3 -- sn; gövde bu ana kadar hedefe dönük kalır

-- Pozun animasyona karşı ağırlığı.
function InsectPillarPose.Weight(time: number): number
	return math.clamp(math.min(time / FADE_IN, (FADE_OUT[2] - time) / (FADE_OUT[2] - FADE_OUT[1])), 0, 1)
end

function InsectPillarPose.IsOver(time: number): boolean
	return time >= FADE_OUT[2]
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function InsectPillarPose.Sample(time: number, out: { [string]: CFrame }): number
	return (SkillPose.Sample(KEYS, time, out))
end

return InsectPillarPose
