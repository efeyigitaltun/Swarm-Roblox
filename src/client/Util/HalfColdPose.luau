--!strict
-- Half-Cold Half-Hot'un Q hareketi (sadece görsel): ayağını yere vurup sol eliyle buzu yayar, gerilir, sağ koluyla ateşi
-- savurur. Zamanlar 1,5 sn'lik FreezeTime içindir (ateş o anda gelir), başka süreye oranlanır.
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
			RightUpperArm = Vector3.new(20, 0, 14),
			LeftUpperArm = Vector3.new(14, 0, -14),
			RightLowerArm = Vector3.new(46, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.1,
		Ease = "out",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(10, -14, 0),
			UpperTorso = Vector3.new(14, -14, 0),
			Head = Vector3.new(-6, 24, 0),
			RightUpperArm = Vector3.new(-24, 0, 32),
			LeftUpperArm = Vector3.new(168, 0, -24),
			RightLowerArm = Vector3.new(44, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			LeftHand = Vector3.new(-40, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 5),
			LeftUpperLeg = Vector3.new(98, 0, -6),
			RightLowerLeg = Vector3.new(-6, 0, 0),
			LeftLowerLeg = Vector3.new(-92, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.17,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			LowerTorso = Vector3.new(10, -14, 0),
			UpperTorso = Vector3.new(14, -14, 0),
			Head = Vector3.new(-6, 24, 0),
			RightUpperArm = Vector3.new(-24, 0, 32),
			LeftUpperArm = Vector3.new(168, 0, -24),
			RightLowerArm = Vector3.new(44, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			LeftHand = Vector3.new(-40, 0, 0),
			RightUpperLeg = Vector3.new(-8, 0, 5),
			LeftUpperLeg = Vector3.new(98, 0, -6),
			RightLowerLeg = Vector3.new(-6, 0, 0),
			LeftLowerLeg = Vector3.new(-92, 0, 0),
			RightFoot = Vector3.new(8, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.23,
		Ease = "accelerate",
		Drop = -0.31,
		Angles = {
			LowerTorso = Vector3.new(-20, 8, 0),
			UpperTorso = Vector3.new(-26, 16, 0),
			Head = Vector3.new(34, -20, 0),
			RightUpperArm = Vector3.new(-46, 0, 40),
			LeftUpperArm = Vector3.new(58, 0, -4),
			RightLowerArm = Vector3.new(50, 0, 0),
			LeftLowerArm = Vector3.new(4, 0, 0),
			LeftHand = Vector3.new(70, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 14),
			LeftUpperLeg = Vector3.new(74, 0, -10),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-62, 0, 0),
			RightFoot = Vector3.new(30, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "out",
		Drop = -0.21,
		Angles = {
			LowerTorso = Vector3.new(-14, 4, 0),
			UpperTorso = Vector3.new(-20, 10, 0),
			Head = Vector3.new(28, -12, 0),
			RightUpperArm = Vector3.new(-30, 0, 36),
			LeftUpperArm = Vector3.new(66, 0, -8),
			RightLowerArm = Vector3.new(66, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			LeftHand = Vector3.new(62, 0, 0),
			RightUpperLeg = Vector3.new(-20, 0, 13),
			LeftUpperLeg = Vector3.new(60, 0, -10),
			RightLowerLeg = Vector3.new(-28, 0, 0),
			LeftLowerLeg = Vector3.new(-52, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 1,
		Ease = "smooth",
		Drop = -0.21,
		Angles = {
			LowerTorso = Vector3.new(-14, 4, 0),
			UpperTorso = Vector3.new(-20, 10, 0),
			Head = Vector3.new(28, -12, 0),
			RightUpperArm = Vector3.new(-30, 0, 36),
			LeftUpperArm = Vector3.new(66, 0, -8),
			RightLowerArm = Vector3.new(66, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			LeftHand = Vector3.new(62, 0, 0),
			RightUpperLeg = Vector3.new(-20, 0, 13),
			LeftUpperLeg = Vector3.new(60, 0, -10),
			RightLowerLeg = Vector3.new(-28, 0, 0),
			LeftLowerLeg = Vector3.new(-52, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 1.26,
		Ease = "out",
		Drop = -0.11,
		Angles = {
			LowerTorso = Vector3.new(-4, -38, 0),
			UpperTorso = Vector3.new(-4, -30, 0),
			Head = Vector3.new(6, 62, 0),
			RightUpperArm = Vector3.new(-58, 0, 46),
			LeftUpperArm = Vector3.new(82, 0, -10),
			RightLowerArm = Vector3.new(38, 0, 0),
			LeftLowerArm = Vector3.new(34, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 14),
			LeftUpperLeg = Vector3.new(42, 0, -10),
			RightLowerLeg = Vector3.new(-36, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(30, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 1.42,
		Ease = "smooth",
		Drop = -0.11,
		Angles = {
			LowerTorso = Vector3.new(-4, -38, 0),
			UpperTorso = Vector3.new(-4, -30, 0),
			Head = Vector3.new(6, 62, 0),
			RightUpperArm = Vector3.new(-58, 0, 46),
			LeftUpperArm = Vector3.new(82, 0, -10),
			RightLowerArm = Vector3.new(38, 0, 0),
			LeftLowerArm = Vector3.new(34, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 14),
			LeftUpperLeg = Vector3.new(42, 0, -10),
			RightLowerLeg = Vector3.new(-36, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(30, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 1.51,
		Ease = "accelerate",
		Drop = -0.22,
		Angles = {
			LowerTorso = Vector3.new(-10, 34, 0),
			UpperTorso = Vector3.new(-12, 30, 0),
			Head = Vector3.new(16, -54, 0),
			RightUpperArm = Vector3.new(98, 0, -10),
			LeftUpperArm = Vector3.new(-40, 0, -34),
			RightLowerArm = Vector3.new(4, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightHand = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-34, 0, 12),
			LeftUpperLeg = Vector3.new(56, 0, -10),
			RightLowerLeg = Vector3.new(-16, 0, 0),
			LeftLowerLeg = Vector3.new(-60, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 1.66,
		Ease = "out",
		Drop = -0.13,
		Angles = {
			LowerTorso = Vector3.new(-4, 44, 0),
			UpperTorso = Vector3.new(-2, 36, 0),
			Head = Vector3.new(6, -66, 0),
			RightUpperArm = Vector3.new(138, 0, -26),
			LeftUpperArm = Vector3.new(-30, 0, -34),
			RightLowerArm = Vector3.new(20, 0, 0),
			LeftLowerArm = Vector3.new(56, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(44, 0, -10),
			RightLowerLeg = Vector3.new(-16, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(32, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 1.78,
		Ease = "smooth",
		Drop = -0.13,
		Angles = {
			LowerTorso = Vector3.new(-4, 44, 0),
			UpperTorso = Vector3.new(-2, 36, 0),
			Head = Vector3.new(6, -66, 0),
			RightUpperArm = Vector3.new(138, 0, -26),
			LeftUpperArm = Vector3.new(-30, 0, -34),
			RightLowerArm = Vector3.new(20, 0, 0),
			LeftLowerArm = Vector3.new(56, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-30, 0, 12),
			LeftUpperLeg = Vector3.new(44, 0, -10),
			RightLowerLeg = Vector3.new(-16, 0, 0),
			LeftLowerLeg = Vector3.new(-46, 0, 0),
			RightFoot = Vector3.new(32, 0, 0),
			LeftFoot = Vector3.new(8, 0, 0),
		},
	},
	{
		Time = 2.1,
		Ease = "smooth",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(0, -8, 0),
			UpperTorso = Vector3.new(-3, -4, 0),
			Head = Vector3.new(3, 10, 0),
			RightUpperArm = Vector3.new(20, 0, 14),
			LeftUpperArm = Vector3.new(14, 0, -14),
			RightLowerArm = Vector3.new(46, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
}

local PLANTED = 0.5 -- sn; buraya kadar gerçek zaman, donma süresi bundan sonrasını uzatır
local FIRE = 1.5 -- sn; KEYS bu donma süresine göre
local FADE_IN = 0.05 -- sn
local FADE_OUT_FROM, FADE_OUT_TO = 1.76, 2.1 -- sn; yürüme animasyonuna dönüş

local HalfColdPose = {}

HalfColdPose.Stomp = 0.23 -- sn; ayak yere değer
HalfColdPose.Windup = 1.05 -- sn; sağ kol gerilir, alev büyür
HalfColdPose.Fire = FIRE

-- Pozlardaki zaman: age sn, donma freezeTime sn sürüyorsa.
function HalfColdPose.Time(age: number, freezeTime: number): number
	if age <= PLANTED then
		return age
	elseif age < freezeTime then
		return PLANTED + (age - PLANTED) / (freezeTime - PLANTED) * (FIRE - PLANTED)
	end
	return FIRE + age - math.max(freezeTime, PLANTED)
end

-- Pozun animasyona karşı ağırlığı.
function HalfColdPose.Weight(time: number): number
	local fadeOut = (FADE_OUT_TO - time) / (FADE_OUT_TO - FADE_OUT_FROM)
	return math.clamp(math.min(time / FADE_IN, fadeOut), 0, 1)
end

function HalfColdPose.IsOver(time: number): boolean
	return time >= FADE_OUT_TO
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function HalfColdPose.Sample(time: number, out: { [string]: CFrame }): number
	return (SkillPose.Sample(KEYS, time, out))
end

return HalfColdPose
