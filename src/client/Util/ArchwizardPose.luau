--!strict
-- Crimson Archwizard'ın Q hareketi (sadece görsel): asayı çevirip yere vurur, başının üstüne kaldırıp büyüyü okur, geriye
-- gerilip öne savurur. Zamanlar 2 sn'lik CastTime içindir, başka CastTime'a oranlanır. Prop: asanın eldeki dönüşü.
local SkillPose = require(script.Parent.SkillPose)

local KEYS: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.05,
		Prop = 0,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(24, 0, 12),
			LeftUpperArm = Vector3.new(4, 0, -12),
			RightLowerArm = Vector3.new(62, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightHand = Vector3.new(4, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.12,
		Ease = "out",
		Drop = 0.03,
		Prop = -150,
		Angles = {
			LowerTorso = Vector3.new(-4, -24, 0),
			UpperTorso = Vector3.new(-6, -18, 0),
			Head = Vector3.new(4, 34, 0),
			RightUpperArm = Vector3.new(70, 0, 46),
			LeftUpperArm = Vector3.new(-20, 0, -26),
			RightLowerArm = Vector3.new(60, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.32,
		Ease = "smooth",
		Drop = 0.05,
		Prop = -420,
		Angles = {
			LowerTorso = Vector3.new(0, -8, 0),
			UpperTorso = Vector3.new(6, 0, 0),
			Head = Vector3.new(10, 8, 0),
			RightUpperArm = Vector3.new(150, 0, 22),
			LeftUpperArm = Vector3.new(30, 0, -34),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightHand = Vector3.new(-60, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.46,
		Ease = "accelerate",
		Drop = -0.03,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(-10, 6, 0),
			UpperTorso = Vector3.new(-20, 8, 0),
			Head = Vector3.new(16, -10, 0),
			RightUpperArm = Vector3.new(42, 0, 8),
			LeftUpperArm = Vector3.new(40, 0, -40),
			RightLowerArm = Vector3.new(58, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(-30, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.62,
		Ease = "smooth",
		Drop = -0.03,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(-10, 6, 0),
			UpperTorso = Vector3.new(-20, 8, 0),
			Head = Vector3.new(16, -10, 0),
			RightUpperArm = Vector3.new(42, 0, 8),
			LeftUpperArm = Vector3.new(40, 0, -40),
			RightLowerArm = Vector3.new(58, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(-30, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.9,
		Ease = "smooth",
		Drop = 0.05,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(2, -12, 0),
			UpperTorso = Vector3.new(4, -8, 0),
			Head = Vector3.new(14, 14, 0),
			RightUpperArm = Vector3.new(150, 0, 14),
			LeftUpperArm = Vector3.new(78, 0, -16),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(22, 0, 0),
			RightHand = Vector3.new(-76, 0, 0),
			LeftHand = Vector3.new(66, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 1.7,
		Ease = "smooth",
		Drop = 0.05,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(6, -16, 0),
			UpperTorso = Vector3.new(12, -12, 0),
			Head = Vector3.new(16, 20, 0),
			RightUpperArm = Vector3.new(168, 0, 10),
			LeftUpperArm = Vector3.new(92, 0, -24),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(10, 0, 0),
			RightHand = Vector3.new(-80, 0, 0),
			LeftHand = Vector3.new(70, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 1.87,
		Ease = "out",
		Drop = -0.08,
		Prop = -700,
		Angles = {
			LowerTorso = Vector3.new(8, -34, 0),
			UpperTorso = Vector3.new(20, -28, 0),
			Head = Vector3.new(2, 56, 0),
			RightUpperArm = Vector3.new(196, 0, 26),
			LeftUpperArm = Vector3.new(96, 0, -8),
			RightLowerArm = Vector3.new(56, 0, 0),
			LeftLowerArm = Vector3.new(4, 0, 0),
			RightHand = Vector3.new(-60, 0, 0),
			LeftHand = Vector3.new(60, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 1.99,
		Ease = "accelerate",
		Drop = 0.01,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(-14, 26, 0),
			UpperTorso = Vector3.new(-22, 22, 0),
			Head = Vector3.new(26, -42, 0),
			RightUpperArm = Vector3.new(104, 0, -6),
			LeftUpperArm = Vector3.new(-34, 0, -34),
			RightLowerArm = Vector3.new(2, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightHand = Vector3.new(-52, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 2.2,
		Ease = "out",
		Drop = -0.01,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(-12, 24, 0),
			UpperTorso = Vector3.new(-18, 20, 0),
			Head = Vector3.new(28, -38, 0),
			RightUpperArm = Vector3.new(100, 0, -4),
			LeftUpperArm = Vector3.new(-28, 0, -30),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(34, 0, 0),
			RightHand = Vector3.new(-50, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 2.36,
		Ease = "out",
		Drop = -0.08,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(8, 14, 0),
			UpperTorso = Vector3.new(8, 10, 0),
			Head = Vector3.new(6, -20, 0),
			RightUpperArm = Vector3.new(70, 0, 12),
			LeftUpperArm = Vector3.new(86, 0, -10),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(80, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 2.65,
		Ease = "smooth",
		Drop = -0.08,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(8, 14, 0),
			UpperTorso = Vector3.new(8, 10, 0),
			Head = Vector3.new(6, -20, 0),
			RightUpperArm = Vector3.new(70, 0, 12),
			LeftUpperArm = Vector3.new(86, 0, -10),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(80, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 12),
			LeftUpperLeg = Vector3.new(40, 0, -10),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 3,
		Ease = "smooth",
		Drop = 0.05,
		Prop = -720,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(24, 0, 12),
			LeftUpperArm = Vector3.new(4, 0, -12),
			RightLowerArm = Vector3.new(62, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightHand = Vector3.new(4, 0, 0),
			RightUpperLeg = Vector3.new(-12, 0, 7),
			LeftUpperLeg = Vector3.new(22, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(12, 0, 0),
		},
	},
}

local BASE_CAST = 2 -- sn; KEYS bu süreye göre
local FADE_IN = 0.08 -- sn
local FADE_OUT_FROM, FADE_OUT_TO = 2.6, 3 -- sn; yürüme animasyonuna dönüş

local ArchwizardPose = {}

ArchwizardPose.Planted = 0.46 -- sn; asa yere değer, büyü çemberi açılır
ArchwizardPose.Raised = 0.8 -- sn; asa başın üstünde, kristal dolmaya başlar
ArchwizardPose.Cast = BASE_CAST -- sn; asa öne savrulmuş, patlama anı

-- Pozlardaki zaman: age sn, okuma castTime sn sürüyorsa.
function ArchwizardPose.Time(age: number, castTime: number): number
	return if age < castTime then age / castTime * BASE_CAST else BASE_CAST + age - castTime
end

-- Pozun animasyona karşı ağırlığı.
function ArchwizardPose.Weight(time: number): number
	local fadeOut = (FADE_OUT_TO - time) / (FADE_OUT_TO - FADE_OUT_FROM)
	return math.clamp(math.min(time / FADE_IN, fadeOut), 0, 1)
end

function ArchwizardPose.IsOver(time: number): boolean
	return time >= FADE_OUT_TO
end

-- Eklem açılarını out'a yazar; gövdenin alçalmasını ve asanın dönüşünü (derece) döner.
function ArchwizardPose.Sample(time: number, out: { [string]: CFrame }): (number, number)
	return SkillPose.Sample(KEYS, time, out)
end

return ArchwizardPose
