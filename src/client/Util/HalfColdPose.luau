--!strict
-- Half-Cold Half-Hot'un Q hareketi (sadece görsel): ayağını yere vurup buzu yayar, ayakta beklerken sağ elinde alev
-- büyür, sonra sağ koluyla ateşi savurur. Oyuncu kilitlenmez; gövde dik kalır, beklerken yürüyebilir. Zamanlar 1,5 sn'lik FreezeTime içindir (ateş o anda gelir), başka süreye oranlanır.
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
		Drop = 0.03,
		Angles = {
			LowerTorso = Vector3.new(6, -6, 0),
			UpperTorso = Vector3.new(6, -8, 0),
			Head = Vector3.new(-2, 12, 0),
			RightUpperArm = Vector3.new(-10, 0, 26),
			LeftUpperArm = Vector3.new(40, 0, -30),
			RightLowerArm = Vector3.new(44, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightUpperLeg = Vector3.new(-4, 0, 5),
			LeftUpperLeg = Vector3.new(86, 0, -5),
			RightLowerLeg = Vector3.new(-4, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(2, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 0.16,
		Ease = "smooth",
		Drop = 0.03,
		Angles = {
			LowerTorso = Vector3.new(6, -6, 0),
			UpperTorso = Vector3.new(6, -8, 0),
			Head = Vector3.new(-2, 12, 0),
			RightUpperArm = Vector3.new(-10, 0, 26),
			LeftUpperArm = Vector3.new(40, 0, -30),
			RightLowerArm = Vector3.new(44, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightUpperLeg = Vector3.new(-4, 0, 5),
			LeftUpperLeg = Vector3.new(86, 0, -5),
			RightLowerLeg = Vector3.new(-4, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(2, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 0.23,
		Ease = "accelerate",
		Drop = -0.05,
		Angles = {
			LowerTorso = Vector3.new(-8, 6, 0),
			UpperTorso = Vector3.new(-8, 10, 0),
			Head = Vector3.new(12, -12, 0),
			RightUpperArm = Vector3.new(-26, 0, 30),
			LeftUpperArm = Vector3.new(52, 0, -12),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(6, 0, 0),
			LeftHand = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 8),
			LeftUpperLeg = Vector3.new(38, 0, -7),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-34, 0, 0),
			RightFoot = Vector3.new(26, 0, 0),
			LeftFoot = Vector3.new(6, 0, 0),
		},
	},
	{
		Time = 0.42,
		Ease = "out",
		Drop = -0.03,
		Angles = {
			LowerTorso = Vector3.new(-4, 4, 0),
			UpperTorso = Vector3.new(-4, 6, 0),
			Head = Vector3.new(6, -8, 0),
			RightUpperArm = Vector3.new(0, 0, 24),
			LeftUpperArm = Vector3.new(46, 0, -14),
			RightLowerArm = Vector3.new(60, 0, 0),
			LeftLowerArm = Vector3.new(12, 0, 0),
			LeftHand = Vector3.new(34, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 8),
			LeftUpperLeg = Vector3.new(28, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-28, 0, 0),
			RightFoot = Vector3.new(20, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 0.72,
		Ease = "smooth",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(0, -12, 0),
			UpperTorso = Vector3.new(0, -12, 0),
			Head = Vector3.new(2, 20, 0),
			RightUpperArm = Vector3.new(34, 0, 34),
			LeftUpperArm = Vector3.new(16, 0, -16),
			RightLowerArm = Vector3.new(88, 0, 0),
			LeftLowerArm = Vector3.new(44, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 1.2,
		Ease = "smooth",
		Drop = 0.06,
		Angles = {
			LowerTorso = Vector3.new(0, -12, 0),
			UpperTorso = Vector3.new(0, -12, 0),
			Head = Vector3.new(2, 20, 0),
			RightUpperArm = Vector3.new(34, 0, 34),
			LeftUpperArm = Vector3.new(16, 0, -16),
			RightLowerArm = Vector3.new(88, 0, 0),
			LeftLowerArm = Vector3.new(44, 0, 0),
			RightHand = Vector3.new(-10, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 7),
			LeftUpperLeg = Vector3.new(20, 0, -7),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 1.38,
		Ease = "out",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -26, 0),
			UpperTorso = Vector3.new(2, -26, 0),
			Head = Vector3.new(2, 46, 0),
			RightUpperArm = Vector3.new(30, 0, 86),
			LeftUpperArm = Vector3.new(40, 0, -14),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 8),
			LeftUpperLeg = Vector3.new(22, 0, -8),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(18, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 1.44,
		Ease = "smooth",
		Drop = 0.01,
		Angles = {
			LowerTorso = Vector3.new(0, -26, 0),
			UpperTorso = Vector3.new(2, -26, 0),
			Head = Vector3.new(2, 46, 0),
			RightUpperArm = Vector3.new(30, 0, 86),
			LeftUpperArm = Vector3.new(40, 0, -14),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(-16, 0, 8),
			LeftUpperLeg = Vector3.new(22, 0, -8),
			RightLowerLeg = Vector3.new(-14, 0, 0),
			LeftLowerLeg = Vector3.new(-22, 0, 0),
			RightFoot = Vector3.new(18, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 1.52,
		Ease = "accelerate",
		Drop = -0.03,
		Angles = {
			LowerTorso = Vector3.new(-4, 22, 0),
			UpperTorso = Vector3.new(-4, 22, 0),
			Head = Vector3.new(6, -38, 0),
			RightUpperArm = Vector3.new(92, 0, -8),
			LeftUpperArm = Vector3.new(-24, 0, -26),
			RightLowerArm = Vector3.new(4, 0, 0),
			LeftLowerArm = Vector3.new(50, 0, 0),
			RightHand = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-24, 0, 9),
			LeftUpperLeg = Vector3.new(30, 0, -8),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-32, 0, 0),
			RightFoot = Vector3.new(24, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 1.66,
		Ease = "out",
		Drop = -0.01,
		Angles = {
			LowerTorso = Vector3.new(-2, 30, 0),
			UpperTorso = Vector3.new(-2, 28, 0),
			Head = Vector3.new(4, -50, 0),
			RightUpperArm = Vector3.new(100, 0, -40),
			LeftUpperArm = Vector3.new(-20, 0, -26),
			RightLowerArm = Vector3.new(20, 0, 0),
			LeftLowerArm = Vector3.new(54, 0, 0),
			RightHand = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 9),
			LeftUpperLeg = Vector3.new(24, 0, -8),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-26, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 1.8,
		Ease = "smooth",
		Drop = -0.01,
		Angles = {
			LowerTorso = Vector3.new(-2, 30, 0),
			UpperTorso = Vector3.new(-2, 28, 0),
			Head = Vector3.new(4, -50, 0),
			RightUpperArm = Vector3.new(100, 0, -40),
			LeftUpperArm = Vector3.new(-20, 0, -26),
			RightLowerArm = Vector3.new(20, 0, 0),
			LeftLowerArm = Vector3.new(54, 0, 0),
			RightHand = Vector3.new(10, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 9),
			LeftUpperLeg = Vector3.new(24, 0, -8),
			RightLowerLeg = Vector3.new(-10, 0, 0),
			LeftLowerLeg = Vector3.new(-26, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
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

local PLANTED = 0.42 -- sn; buraya kadar gerçek zaman, donma süresi bundan sonrasını uzatır
local FIRE = 1.5 -- sn; KEYS bu donma süresine göre
local FADE_IN = 0.05 -- sn
local FADE_OUT_FROM, FADE_OUT_TO = 1.78, 2.1 -- sn; yürüme animasyonuna dönüş

local HalfColdPose = {}

HalfColdPose.Stomp = 0.23 -- sn; ayak yere değer
HalfColdPose.Windup = 0.6 -- sn; sağ elde alev büyür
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
