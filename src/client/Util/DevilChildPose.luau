--!strict
-- Devil Child'ın Q hareketi (sadece görsel): kollarını yerden yukarı savurur (eller çıkar), yumruklarını sıkıp aşağı çeker
-- (eller tutar), sonra açıp bırakır. Zamanlar 1,5 sn'lik FreezeTime içindir, başka süreye oranlanır.
local SkillPose = require(script.Parent.SkillPose)

local KEYS: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			UpperTorso = Vector3.new(-3, 0, 0),
			RightUpperArm = Vector3.new(10, 0, 10),
			LeftUpperArm = Vector3.new(10, 0, -10),
			RightLowerArm = Vector3.new(24, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 8),
			LeftUpperLeg = Vector3.new(18, 0, -8),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.05,
		Ease = "out",
		Drop = -0.03,
		Angles = {
			UpperTorso = Vector3.new(-22, 0, 0),
			Head = Vector3.new(16, 0, 0),
			RightUpperArm = Vector3.new(24, 0, 30),
			LeftUpperArm = Vector3.new(24, 0, -30),
			RightLowerArm = Vector3.new(14, 0, 0),
			LeftLowerArm = Vector3.new(14, 0, 0),
			RightHand = Vector3.new(-30, 0, 0),
			LeftHand = Vector3.new(-30, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(28, 0, -14),
			RightLowerLeg = Vector3.new(-24, 0, 0),
			LeftLowerLeg = Vector3.new(-38, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.17,
		Ease = "out",
		Drop = 0.07,
		Angles = {
			UpperTorso = Vector3.new(12, 0, 0),
			Head = Vector3.new(10, 0, 0),
			RightUpperArm = Vector3.new(146, 0, 26),
			LeftUpperArm = Vector3.new(146, 0, -26),
			RightLowerArm = Vector3.new(22, 0, 0),
			LeftLowerArm = Vector3.new(22, 0, 0),
			RightHand = Vector3.new(-46, 0, 0),
			LeftHand = Vector3.new(-46, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 8),
			LeftUpperLeg = Vector3.new(18, 0, -8),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 0.32,
		Ease = "accelerate",
		Drop = -0.03,
		Angles = {
			UpperTorso = Vector3.new(-14, 0, 0),
			Head = Vector3.new(12, 0, 0),
			RightUpperArm = Vector3.new(62, 0, 38),
			LeftUpperArm = Vector3.new(62, 0, -38),
			RightLowerArm = Vector3.new(98, 0, 0),
			LeftLowerArm = Vector3.new(98, 0, 0),
			RightHand = Vector3.new(14, 0, 0),
			LeftHand = Vector3.new(14, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(28, 0, -14),
			RightLowerLeg = Vector3.new(-24, 0, 0),
			LeftLowerLeg = Vector3.new(-38, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "out",
		Drop = -0.03,
		Angles = {
			UpperTorso = Vector3.new(-18, 0, 0),
			Head = Vector3.new(16, 0, 0),
			RightUpperArm = Vector3.new(56, 0, 30),
			LeftUpperArm = Vector3.new(56, 0, -30),
			RightLowerArm = Vector3.new(108, 0, 0),
			LeftLowerArm = Vector3.new(108, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(28, 0, -14),
			RightLowerLeg = Vector3.new(-24, 0, 0),
			LeftLowerLeg = Vector3.new(-38, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 1.45,
		Ease = "smooth",
		Drop = -0.03,
		Angles = {
			UpperTorso = Vector3.new(-18, 0, 0),
			Head = Vector3.new(16, 0, 0),
			RightUpperArm = Vector3.new(56, 0, 30),
			LeftUpperArm = Vector3.new(56, 0, -30),
			RightLowerArm = Vector3.new(108, 0, 0),
			LeftLowerArm = Vector3.new(108, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 16),
			LeftUpperLeg = Vector3.new(28, 0, -14),
			RightLowerLeg = Vector3.new(-24, 0, 0),
			LeftLowerLeg = Vector3.new(-38, 0, 0),
			RightFoot = Vector3.new(22, 0, 0),
			LeftFoot = Vector3.new(10, 0, 0),
		},
	},
	{
		Time = 1.62,
		Ease = "out",
		Drop = 0.07,
		Angles = {
			UpperTorso = Vector3.new(8, 0, 0),
			Head = Vector3.new(8, 0, 0),
			RightUpperArm = Vector3.new(58, 0, 74),
			LeftUpperArm = Vector3.new(58, 0, -74),
			RightLowerArm = Vector3.new(16, 0, 0),
			LeftLowerArm = Vector3.new(16, 0, 0),
			RightHand = Vector3.new(-34, 0, 0),
			LeftHand = Vector3.new(-34, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 8),
			LeftUpperLeg = Vector3.new(18, 0, -8),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
	{
		Time = 2,
		Ease = "smooth",
		Drop = 0.07,
		Angles = {
			UpperTorso = Vector3.new(-3, 0, 0),
			RightUpperArm = Vector3.new(10, 0, 10),
			LeftUpperArm = Vector3.new(10, 0, -10),
			RightLowerArm = Vector3.new(24, 0, 0),
			LeftLowerArm = Vector3.new(24, 0, 0),
			RightUpperLeg = Vector3.new(-10, 0, 8),
			LeftUpperLeg = Vector3.new(18, 0, -8),
			RightLowerLeg = Vector3.new(-12, 0, 0),
			LeftLowerLeg = Vector3.new(-20, 0, 0),
			RightFoot = Vector3.new(10, 0, 0),
			LeftFoot = Vector3.new(2, 0, 0),
		},
	},
}

local GRIPPED = 0.5 -- sn; buraya kadar gerçek zaman, tutma süresi bundan sonrasını uzatır
local RELEASE = 1.5 -- sn; KEYS bu tutma süresine göre
local FADE_IN = 0.05 -- sn
local FADE_OUT_FROM, FADE_OUT_TO = 1.65, 2 -- sn; yürüme animasyonuna dönüş

local DevilChildPose = {}

-- Pozlardaki zaman: age sn, tutma holdTime sn sürüyorsa.
function DevilChildPose.Time(age: number, holdTime: number): number
	if age <= GRIPPED then
		return age
	elseif age < holdTime then
		return GRIPPED + (age - GRIPPED) / (holdTime - GRIPPED) * (RELEASE - GRIPPED)
	end
	return RELEASE + age - math.max(holdTime, GRIPPED)
end

-- Pozun animasyona karşı ağırlığı.
function DevilChildPose.Weight(time: number): number
	local fadeOut = (FADE_OUT_TO - time) / (FADE_OUT_TO - FADE_OUT_FROM)
	return math.clamp(math.min(time / FADE_IN, fadeOut), 0, 1)
end

function DevilChildPose.IsOver(time: number): boolean
	return time >= FADE_OUT_TO
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function DevilChildPose.Sample(time: number, out: { [string]: CFrame }): number
	return (SkillPose.Sample(KEYS, time, out))
end

return DevilChildPose
