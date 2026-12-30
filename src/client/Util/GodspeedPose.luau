--!strict
-- Godspeed Assassin'in hareketleri (sadece görsel). Q: sağ pençeyi geriye toplar, tek hamlede öne fırlatır. Ulti: kollarını
-- kavuşturup çömelir, yıldırım inince açar; sonra dururken alçak av duruşu, koşarken öne yatıp kollar geride.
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
			RightUpperArm = Vector3.new(20, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(30, 0, 0),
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
		Time = 0.07,
		Ease = "out",
		Drop = -0.31,
		Angles = {
			LowerTorso = Vector3.new(-6, -30, 0),
			UpperTorso = Vector3.new(-6, -34, 0),
			Head = Vector3.new(8, 60, 0),
			RightUpperArm = Vector3.new(-38, 0, 34),
			LeftUpperArm = Vector3.new(82, 0, 8),
			RightLowerArm = Vector3.new(96, 0, 0),
			LeftLowerArm = Vector3.new(20, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
	{
		Time = 0.13,
		Ease = "out",
		Drop = -0.24,
		Angles = {
			LowerTorso = Vector3.new(-16, 24, 0),
			UpperTorso = Vector3.new(-14, 34, 0),
			Head = Vector3.new(24, -52, 0),
			RightUpperArm = Vector3.new(118, 42, 0),
			LeftUpperArm = Vector3.new(-52, 0, -30),
			RightLowerArm = Vector3.new(3, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightHand = Vector3.new(12, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
	{
		Time = 0.36,
		Ease = "smooth",
		Drop = -0.28,
		Angles = {
			LowerTorso = Vector3.new(-13, 22, 0),
			UpperTorso = Vector3.new(-10, 30, 0),
			Head = Vector3.new(20, -46, 0),
			RightUpperArm = Vector3.new(112, 40, 0),
			LeftUpperArm = Vector3.new(-44, 0, -32),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(32, 0, 0),
			RightHand = Vector3.new(26, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
	{
		Time = 0.58,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(20, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(30, 0, 0),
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

local RISE: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -10, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 12, 0),
			RightUpperArm = Vector3.new(20, 0, 12),
			LeftUpperArm = Vector3.new(12, 0, -12),
			RightLowerArm = Vector3.new(30, 0, 0),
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
		Time = 0.12,
		Ease = "out",
		Drop = -0.37,
		Angles = {
			LowerTorso = Vector3.new(-26, 0, 0),
			UpperTorso = Vector3.new(-26, 0, 0),
			Head = Vector3.new(20, 0, 0),
			RightUpperArm = Vector3.new(74, 34, -6),
			LeftUpperArm = Vector3.new(74, -34, 6),
			RightLowerArm = Vector3.new(92, 0, 0),
			LeftLowerArm = Vector3.new(92, 0, 0),
			RightUpperLeg = Vector3.new(66, 0, 14),
			LeftUpperLeg = Vector3.new(74, 0, -14),
			RightLowerLeg = Vector3.new(-98, 0, 0),
			LeftLowerLeg = Vector3.new(-104, 0, 0),
			RightFoot = Vector3.new(32, 0, 0),
			LeftFoot = Vector3.new(30, 0, 0),
		},
	},
	{
		Time = 0.34,
		Ease = "smooth",
		Drop = -0.37,
		Angles = {
			LowerTorso = Vector3.new(-26, 0, 0),
			UpperTorso = Vector3.new(-26, 0, 0),
			Head = Vector3.new(20, 0, 0),
			RightUpperArm = Vector3.new(74, 34, -6),
			LeftUpperArm = Vector3.new(74, -34, 6),
			RightLowerArm = Vector3.new(92, 0, 0),
			LeftLowerArm = Vector3.new(92, 0, 0),
			RightUpperLeg = Vector3.new(66, 0, 14),
			LeftUpperLeg = Vector3.new(74, 0, -14),
			RightLowerLeg = Vector3.new(-98, 0, 0),
			LeftLowerLeg = Vector3.new(-104, 0, 0),
			RightFoot = Vector3.new(32, 0, 0),
			LeftFoot = Vector3.new(30, 0, 0),
		},
	},
	{
		Time = 0.42,
		Ease = "out",
		Drop = -0.03,
		Angles = {
			LowerTorso = Vector3.new(6, 0, 0),
			UpperTorso = Vector3.new(16, 0, 0),
			Head = Vector3.new(14, 0, 0),
			RightUpperArm = Vector3.new(-24, 0, 62),
			LeftUpperArm = Vector3.new(-24, 0, -62),
			RightLowerArm = Vector3.new(22, 0, 0),
			LeftLowerArm = Vector3.new(22, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 16),
			LeftUpperLeg = Vector3.new(22, 0, -16),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-34, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 0.62,
		Ease = "smooth",
		Drop = -0.03,
		Angles = {
			LowerTorso = Vector3.new(6, 0, 0),
			UpperTorso = Vector3.new(16, 0, 0),
			Head = Vector3.new(14, 0, 0),
			RightUpperArm = Vector3.new(-24, 0, 62),
			LeftUpperArm = Vector3.new(-24, 0, -62),
			RightLowerArm = Vector3.new(22, 0, 0),
			LeftLowerArm = Vector3.new(22, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 16),
			LeftUpperLeg = Vector3.new(22, 0, -16),
			RightLowerLeg = Vector3.new(-22, 0, 0),
			LeftLowerLeg = Vector3.new(-34, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 0.85,
		Ease = "smooth",
		Drop = -0.26,
		Angles = {
			LowerTorso = Vector3.new(-14, -18, 0),
			UpperTorso = Vector3.new(-18, -10, 0),
			Head = Vector3.new(28, 26, 0),
			RightUpperArm = Vector3.new(2, 0, 40),
			LeftUpperArm = Vector3.new(58, 0, -18),
			RightLowerArm = Vector3.new(56, 0, 0),
			LeftLowerArm = Vector3.new(62, 0, 0),
			RightHand = Vector3.new(14, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
}

local STANCE: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = -0.26,
		Angles = {
			LowerTorso = Vector3.new(-14, -18, 0),
			UpperTorso = Vector3.new(-18, -10, 0),
			Head = Vector3.new(28, 26, 0),
			RightUpperArm = Vector3.new(2, 0, 40),
			LeftUpperArm = Vector3.new(58, 0, -18),
			RightLowerArm = Vector3.new(56, 0, 0),
			LeftLowerArm = Vector3.new(62, 0, 0),
			RightHand = Vector3.new(14, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
	{
		Time = 0.8,
		Ease = "smooth",
		Drop = -0.23,
		Angles = {
			LowerTorso = Vector3.new(-17, -16, 0),
			UpperTorso = Vector3.new(-21, -9, 0),
			Head = Vector3.new(33, 23, 0),
			RightUpperArm = Vector3.new(-4, 0, 44),
			LeftUpperArm = Vector3.new(52, 0, -22),
			RightLowerArm = Vector3.new(60, 0, 0),
			LeftLowerArm = Vector3.new(66, 0, 0),
			RightHand = Vector3.new(18, 0, 0),
			LeftHand = Vector3.new(24, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
	{
		Time = 1.6,
		Ease = "smooth",
		Drop = -0.26,
		Angles = {
			LowerTorso = Vector3.new(-14, -18, 0),
			UpperTorso = Vector3.new(-18, -10, 0),
			Head = Vector3.new(28, 26, 0),
			RightUpperArm = Vector3.new(2, 0, 40),
			LeftUpperArm = Vector3.new(58, 0, -18),
			RightLowerArm = Vector3.new(56, 0, 0),
			LeftLowerArm = Vector3.new(62, 0, 0),
			RightHand = Vector3.new(14, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(62, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(18, 0, 0),
		},
	},
}

local SPRINT: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-12, 0, 0),
			UpperTorso = Vector3.new(-26, 5, 0),
			Head = Vector3.new(36, -4, 0),
			RightUpperArm = Vector3.new(-58, 0, 16),
			LeftUpperArm = Vector3.new(-50, 0, -20),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(20, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			LeftHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-44, 0, 3),
			LeftUpperLeg = Vector3.new(78, 0, -3),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.2,
		Ease = "smooth",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-12, 0, 0),
			UpperTorso = Vector3.new(-26, -5, 0),
			Head = Vector3.new(36, 4, 0),
			RightUpperArm = Vector3.new(-50, 0, 20),
			LeftUpperArm = Vector3.new(-58, 0, -16),
			RightLowerArm = Vector3.new(20, 0, 0),
			LeftLowerArm = Vector3.new(14, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			LeftHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-44, 0, 3),
			LeftUpperLeg = Vector3.new(78, 0, -3),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.4,
		Ease = "smooth",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-12, 0, 0),
			UpperTorso = Vector3.new(-26, 5, 0),
			Head = Vector3.new(36, -4, 0),
			RightUpperArm = Vector3.new(-58, 0, 16),
			LeftUpperArm = Vector3.new(-50, 0, -20),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(20, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			LeftHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-44, 0, 3),
			LeftUpperLeg = Vector3.new(78, 0, -3),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
}

local FADE_IN, FADE_OUT = 0.04, 0.18 -- sn

local GodspeedPose = {}

GodspeedPose.SkillTime = 0.58 -- sn
GodspeedPose.Throw = 0.1 -- sn; Q'da şimşeğin elden çıktığı an
GodspeedPose.Strike = 0.34 -- sn; ultide yıldırımın indiği an
GodspeedPose.Free = 0.55 -- sn; ultide bacakların yürümeye bırakıldığı an
GodspeedPose.Risen = 0.85 -- sn; ulti girişinin bittiği an

local under: { [string]: CFrame } = {}

function GodspeedPose.SkillWeight(time: number): number
	return math.clamp(math.min(time / FADE_IN, (GodspeedPose.SkillTime - time) / FADE_OUT), 0, 1)
end

-- left: ultinin bitmesine kalan süre.
function GodspeedPose.UltimateWeight(time: number, left: number): number
	return math.clamp(math.min(time / FADE_IN, left / FADE_OUT), 0, 1)
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function GodspeedPose.Skill(time: number, out: { [string]: CFrame }): number
	return (SkillPose.Sample(SKILL, time, out))
end

-- run: koşma payı (0 duruyor, 1 koşuyor).
function GodspeedPose.Ultimate(time: number, run: number, out: { [string]: CFrame }): number
	local drop = SkillPose.Sample(RISE, time, out)
	local share = math.clamp((time - GodspeedPose.Free) / (GodspeedPose.Risen - GodspeedPose.Free), 0, 1)
	if share <= 0 then
		return drop
	end
	if time > GodspeedPose.Risen then
		drop = SkillPose.Sample(STANCE, (time - GodspeedPose.Risen) % STANCE[#STANCE].Time, out)
	end
	if run > 0.01 then
		local low = SkillPose.Sample(SPRINT, time % SPRINT[#SPRINT].Time, under)
		for name, joint in under do
			out[name] = out[name]:Lerp(joint, run * share)
		end
		drop += (low - drop) * run * share
	end
	return drop
end

return GodspeedPose
