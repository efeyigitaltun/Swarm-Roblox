--!strict
-- Half-Cold Half-Hot'un Q hareketi (sadece görsel): ayağını yere vurup sol eliyle buzu yayar, eğilip sağ yumruğunda
-- alevi biriktirir, yumruğunu yukarı savurup ateşi yerden çıkarır. Zamanlar 1,5 sn'lik FreezeTime içindir (ateş o anda gelir), başka süreye oranlanır.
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
		Time = 0.72,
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
		Time = 1,
		Ease = "out",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-26, -26, 0),
			UpperTorso = Vector3.new(-34, -22, 0),
			Head = Vector3.new(44, 36, 0),
			RightUpperArm = Vector3.new(30, 0, 16),
			LeftUpperArm = Vector3.new(-30, 0, -40),
			RightLowerArm = Vector3.new(22, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-20, 0, 16),
			LeftUpperLeg = Vector3.new(84, 0, -12),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(46, 0, 0),
			LeftFoot = Vector3.new(26, 0, 0),
		},
	},
	{
		Time = 1.42,
		Ease = "smooth",
		Drop = -0.43,
		Angles = {
			LowerTorso = Vector3.new(-26, -26, 0),
			UpperTorso = Vector3.new(-34, -22, 0),
			Head = Vector3.new(44, 36, 0),
			RightUpperArm = Vector3.new(30, 0, 16),
			LeftUpperArm = Vector3.new(-30, 0, -40),
			RightLowerArm = Vector3.new(22, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-20, 0, 16),
			LeftUpperLeg = Vector3.new(84, 0, -12),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(46, 0, 0),
			LeftFoot = Vector3.new(26, 0, 0),
		},
	},
	{
		Time = 1.51,
		Ease = "accelerate",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(6, 30, 0),
			UpperTorso = Vector3.new(12, 26, 0),
			Head = Vector3.new(4, -44, 0),
			RightUpperArm = Vector3.new(150, 0, 4),
			LeftUpperArm = Vector3.new(-44, 0, -34),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(60, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-26, 0, 10),
			LeftUpperLeg = Vector3.new(14, 0, -10),
			RightLowerLeg = Vector3.new(-6, 0, 0),
			LeftLowerLeg = Vector3.new(-24, 0, 0),
			RightFoot = Vector3.new(24, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 1.64,
		Ease = "out",
		Drop = 0.04,
		Angles = {
			LowerTorso = Vector3.new(10, 34, 0),
			UpperTorso = Vector3.new(16, 28, 0),
			Head = Vector3.new(4, -50, 0),
			RightUpperArm = Vector3.new(174, 0, 10),
			LeftUpperArm = Vector3.new(-36, 0, -34),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(60, 0, 0),
			RightHand = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(-24, 0, 10),
			LeftUpperLeg = Vector3.new(10, 0, -10),
			RightLowerLeg = Vector3.new(-4, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 1.84,
		Ease = "smooth",
		Drop = 0.04,
		Angles = {
			LowerTorso = Vector3.new(10, 34, 0),
			UpperTorso = Vector3.new(16, 28, 0),
			Head = Vector3.new(4, -50, 0),
			RightUpperArm = Vector3.new(174, 0, 10),
			LeftUpperArm = Vector3.new(-36, 0, -34),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(60, 0, 0),
			RightHand = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(-24, 0, 10),
			LeftUpperLeg = Vector3.new(10, 0, -10),
			RightLowerLeg = Vector3.new(-4, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 2.15,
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
local FADE_OUT_FROM, FADE_OUT_TO = 1.82, 2.15 -- sn; yürüme animasyonuna dönüş

local HalfColdPose = {}

HalfColdPose.Stomp = 0.23 -- sn; ayak yere değer
HalfColdPose.Windup = 0.75 -- sn; sağ yumrukta alev büyür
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
