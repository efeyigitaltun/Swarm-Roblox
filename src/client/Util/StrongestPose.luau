--!strict
-- Humanity's Strongest'ın Q hareketi (sadece görsel): öne uçar, hedefin önünde iki tam tur dönerek dört kez keser, çömelerek
-- iner. Zamanlar sunucununkiyle aynıdır (soul_humanitys_strongest: uçuş 0,25 sn, kesikler 0,1 sn arayla).
local SkillPose = require(script.Parent.SkillPose)

local KEYS: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(0, -8, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 10, 0),
			RightUpperArm = Vector3.new(20, 0, 16),
			LeftUpperArm = Vector3.new(14, 0, -16),
			RightLowerArm = Vector3.new(30, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.05,
		Ease = "out",
		Drop = -0.27,
		Angles = {
			LowerTorso = Vector3.new(-26, 0, 0),
			UpperTorso = Vector3.new(-24, 0, 0),
			Head = Vector3.new(40, 0, 0),
			RightUpperArm = Vector3.new(-34, 0, 34),
			LeftUpperArm = Vector3.new(-34, 0, -34),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 8),
			LeftUpperLeg = Vector3.new(66, 0, -8),
			RightLowerLeg = Vector3.new(-44, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(40, 0, 0),
			LeftFoot = Vector3.new(26, 0, 0),
		},
	},
	{
		Time = 0.11,
		Ease = "out",
		Drop = 0.86,
		Angles = {
			LowerTorso = Vector3.new(-58, 0, 0),
			UpperTorso = Vector3.new(-10, 0, 0),
			Head = Vector3.new(56, 0, 0),
			RightUpperArm = Vector3.new(-52, 0, 30),
			LeftUpperArm = Vector3.new(-52, 0, -30),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(6, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 5),
			LeftUpperLeg = Vector3.new(30, 0, -5),
			RightLowerLeg = Vector3.new(-20, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(-30, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.19,
		Ease = "smooth",
		Drop = 1.43,
		Angles = {
			LowerTorso = Vector3.new(-58, 0, 0),
			UpperTorso = Vector3.new(-10, 0, 0),
			Head = Vector3.new(56, 0, 0),
			RightUpperArm = Vector3.new(-52, 0, 30),
			LeftUpperArm = Vector3.new(-52, 0, -30),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(6, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 5),
			LeftUpperLeg = Vector3.new(30, 0, -5),
			RightLowerLeg = Vector3.new(-20, 0, 0),
			LeftLowerLeg = Vector3.new(-70, 0, 0),
			RightFoot = Vector3.new(-30, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.25,
		Ease = "smooth",
		Drop = 1.80,
		Angles = {
			LowerTorso = Vector3.new(-20, -70, -14),
			UpperTorso = Vector3.new(-6, -24, 0),
			Head = Vector3.new(16, 50, 0),
			RightUpperArm = Vector3.new(40, 0, 96),
			LeftUpperArm = Vector3.new(70, 0, 10),
			RightLowerArm = Vector3.new(30, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightUpperLeg = Vector3.new(20, 0, 10),
			LeftUpperLeg = Vector3.new(50, 0, -8),
			RightLowerLeg = Vector3.new(-70, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(-20, 0, 0),
			LeftFoot = Vector3.new(-20, 0, 0),
		},
	},
	{
		Time = 0.35,
		Ease = "linear",
		Drop = 1.80,
		Angles = {
			LowerTorso = Vector3.new(-10, 110, 18),
			UpperTorso = Vector3.new(-4, 14, 0),
			Head = Vector3.new(6, -24, 0),
			RightUpperArm = Vector3.new(30, 0, 84),
			LeftUpperArm = Vector3.new(-24, 0, -84),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightUpperLeg = Vector3.new(34, 0, 10),
			LeftUpperLeg = Vector3.new(6, 0, -10),
			RightLowerLeg = Vector3.new(-76, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(-24, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.45,
		Ease = "linear",
		Drop = 1.80,
		Angles = {
			LowerTorso = Vector3.new(-10, 290, -18),
			UpperTorso = Vector3.new(-4, 14, 0),
			Head = Vector3.new(6, -24, 0),
			RightUpperArm = Vector3.new(30, 0, 84),
			LeftUpperArm = Vector3.new(-24, 0, -84),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightUpperLeg = Vector3.new(34, 0, 10),
			LeftUpperLeg = Vector3.new(6, 0, -10),
			RightLowerLeg = Vector3.new(-76, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(-24, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.55,
		Ease = "linear",
		Drop = 1.80,
		Angles = {
			LowerTorso = Vector3.new(-10, 470, 18),
			UpperTorso = Vector3.new(-4, 14, 0),
			Head = Vector3.new(6, -24, 0),
			RightUpperArm = Vector3.new(30, 0, 84),
			LeftUpperArm = Vector3.new(-24, 0, -84),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightUpperLeg = Vector3.new(34, 0, 10),
			LeftUpperLeg = Vector3.new(6, 0, -10),
			RightLowerLeg = Vector3.new(-76, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(-24, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.65,
		Ease = "linear",
		Drop = 1.05,
		Angles = {
			LowerTorso = Vector3.new(-10, 640, -18),
			UpperTorso = Vector3.new(-4, 14, 0),
			Head = Vector3.new(6, -24, 0),
			RightUpperArm = Vector3.new(30, 0, 84),
			LeftUpperArm = Vector3.new(-24, 0, -84),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightUpperLeg = Vector3.new(34, 0, 10),
			LeftUpperLeg = Vector3.new(6, 0, -10),
			RightLowerLeg = Vector3.new(-76, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(-24, 0, 0),
			LeftFoot = Vector3.new(-24, 0, 0),
		},
	},
	{
		Time = 0.74,
		Ease = "out",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-16, 704, 0),
			UpperTorso = Vector3.new(-22, -14, 0),
			Head = Vector3.new(30, 16, 0),
			RightUpperArm = Vector3.new(-40, 0, 44),
			LeftUpperArm = Vector3.new(-40, 0, -44),
			RightLowerArm = Vector3.new(12, 0, 0),
			LeftLowerArm = Vector3.new(12, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(78, 0, -14),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-86, 0, 0),
			RightFoot = Vector3.new(46, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 0.8,
		Ease = "smooth",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-16, 704, 0),
			UpperTorso = Vector3.new(-22, -14, 0),
			Head = Vector3.new(30, 16, 0),
			RightUpperArm = Vector3.new(-40, 0, 44),
			LeftUpperArm = Vector3.new(-40, 0, -44),
			RightLowerArm = Vector3.new(12, 0, 0),
			LeftLowerArm = Vector3.new(12, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(78, 0, -14),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-86, 0, 0),
			RightFoot = Vector3.new(46, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 0.95,
		Ease = "smooth",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(0, 712, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 10, 0),
			RightUpperArm = Vector3.new(20, 0, 16),
			LeftUpperArm = Vector3.new(14, 0, -16),
			RightLowerArm = Vector3.new(30, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
}

local FADE_IN = 0.04 -- sn
local FADE_OUT = { 0.8, 0.95 } -- sn; yürüme animasyonuna dönüş

local StrongestPose = {}

StrongestPose.SpinFrom, StrongestPose.SpinTo = 0.25, 0.68 -- sn
StrongestPose.Grounded = 0.72 -- sn; ayaklar yere değer

-- Pozun animasyona karşı ağırlığı.
function StrongestPose.Weight(time: number): number
	return math.clamp(math.min(time / FADE_IN, (FADE_OUT[2] - time) / (FADE_OUT[2] - FADE_OUT[1])), 0, 1)
end

function StrongestPose.IsOver(time: number): boolean
	return time >= FADE_OUT[2]
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner (artı: havada).
function StrongestPose.Sample(time: number, out: { [string]: CFrame }): number
	return (SkillPose.Sample(KEYS, time, out))
end

return StrongestPose
