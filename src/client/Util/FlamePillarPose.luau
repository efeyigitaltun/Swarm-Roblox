--!strict
-- Flame Pillar'ın hareketleri (sadece görsel). Q: kılıcı omzunun üstünde atılır, varırken çapraz indirir. Ulti: kılıcı
-- kaldırıp iki elle öne uzatır; alev sürdükçe öyle tutar, göğsü yavaşça sağa sola döner. Yürürken bacaklar serbesttir.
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
		Time = 0.05,
		Ease = "out",
		Drop = -0.30,
		Angles = {
			LowerTorso = Vector3.new(-30, -26, 0),
			UpperTorso = Vector3.new(-6, -32, 0),
			Head = Vector3.new(30, 54, 0),
			RightUpperArm = Vector3.new(150, 0, 34),
			LeftUpperArm = Vector3.new(50, 0, -10),
			RightLowerArm = Vector3.new(50, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-34, 0, 10),
			LeftUpperLeg = Vector3.new(80, 0, -8),
			RightLowerLeg = Vector3.new(-30, 0, 0),
			LeftLowerLeg = Vector3.new(-76, 0, 0),
			RightFoot = Vector3.new(40, 0, 0),
			LeftFoot = Vector3.new(20, 0, 0),
		},
	},
	{
		Time = 0.1,
		Ease = "smooth",
		Drop = -0.30,
		Angles = {
			LowerTorso = Vector3.new(-30, -26, 0),
			UpperTorso = Vector3.new(-6, -32, 0),
			Head = Vector3.new(30, 54, 0),
			RightUpperArm = Vector3.new(150, 0, 34),
			LeftUpperArm = Vector3.new(50, 0, -10),
			RightLowerArm = Vector3.new(50, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightUpperLeg = Vector3.new(-34, 0, 10),
			LeftUpperLeg = Vector3.new(80, 0, -8),
			RightLowerLeg = Vector3.new(-30, 0, 0),
			LeftLowerLeg = Vector3.new(-76, 0, 0),
			RightFoot = Vector3.new(40, 0, 0),
			LeftFoot = Vector3.new(20, 0, 0),
		},
	},
	{
		Time = 0.18,
		Ease = "out",
		Drop = -0.36,
		Angles = {
			LowerTorso = Vector3.new(-26, 26, 0),
			UpperTorso = Vector3.new(-18, 34, 0),
			Head = Vector3.new(32, -52, 0),
			RightUpperArm = Vector3.new(58, 46, 0),
			LeftUpperArm = Vector3.new(-40, 0, -26),
			RightLowerArm = Vector3.new(10, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-34, 0, 10),
			LeftUpperLeg = Vector3.new(80, 0, -8),
			RightLowerLeg = Vector3.new(-30, 0, 0),
			LeftLowerLeg = Vector3.new(-76, 0, 0),
			RightFoot = Vector3.new(40, 0, 0),
			LeftFoot = Vector3.new(20, 0, 0),
		},
	},
	{
		Time = 0.34,
		Ease = "smooth",
		Drop = -0.36,
		Angles = {
			LowerTorso = Vector3.new(-26, 26, 0),
			UpperTorso = Vector3.new(-18, 34, 0),
			Head = Vector3.new(32, -52, 0),
			RightUpperArm = Vector3.new(58, 46, 0),
			LeftUpperArm = Vector3.new(-40, 0, -26),
			RightLowerArm = Vector3.new(10, 0, 0),
			LeftLowerArm = Vector3.new(30, 0, 0),
			RightUpperLeg = Vector3.new(-34, 0, 10),
			LeftUpperLeg = Vector3.new(80, 0, -8),
			RightLowerLeg = Vector3.new(-30, 0, 0),
			LeftLowerLeg = Vector3.new(-76, 0, 0),
			RightFoot = Vector3.new(40, 0, 0),
			LeftFoot = Vector3.new(20, 0, 0),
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

local RAISE: { SkillPose.Key } = {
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
		Time = 0.13,
		Ease = "out",
		Drop = -0.14,
		Angles = {
			LowerTorso = Vector3.new(6, -14, 0),
			UpperTorso = Vector3.new(10, -8, 0),
			Head = Vector3.new(4, 18, 0),
			RightUpperArm = Vector3.new(95, 49, -33),
			LeftUpperArm = Vector3.new(44, -20, 99),
			RightLowerArm = Vector3.new(53, 0, 0),
			LeftLowerArm = Vector3.new(108, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.2,
		Ease = "smooth",
		Drop = -0.14,
		Angles = {
			LowerTorso = Vector3.new(6, -14, 0),
			UpperTorso = Vector3.new(10, -8, 0),
			Head = Vector3.new(4, 18, 0),
			RightUpperArm = Vector3.new(95, 49, -33),
			LeftUpperArm = Vector3.new(44, -20, 99),
			RightLowerArm = Vector3.new(53, 0, 0),
			LeftLowerArm = Vector3.new(108, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.3,
		Ease = "out",
		Drop = -0.15,
		Angles = {
			LowerTorso = Vector3.new(-8, -20, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(14, 24, 0),
			RightUpperArm = Vector3.new(36, -4, -70),
			LeftUpperArm = Vector3.new(9, -43, 50),
			RightLowerArm = Vector3.new(19, 0, 0),
			LeftLowerArm = Vector3.new(75, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
}

local HOLD: { SkillPose.Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = -0.15,
		Angles = {
			LowerTorso = Vector3.new(-8, -20, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(14, 24, 0),
			RightUpperArm = Vector3.new(36, -4, -70),
			LeftUpperArm = Vector3.new(9, -43, 50),
			RightLowerArm = Vector3.new(19, 0, 0),
			LeftLowerArm = Vector3.new(75, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 0.5,
		Ease = "smooth",
		Drop = -0.15,
		Angles = {
			LowerTorso = Vector3.new(-8, -20, 0),
			UpperTorso = Vector3.new(-10, -15, 0),
			Head = Vector3.new(14, 33, 0),
			RightUpperArm = Vector3.new(36, -4, -70),
			LeftUpperArm = Vector3.new(9, -43, 50),
			RightLowerArm = Vector3.new(19, 0, 0),
			LeftLowerArm = Vector3.new(75, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 1.5,
		Ease = "smooth",
		Drop = -0.15,
		Angles = {
			LowerTorso = Vector3.new(-8, -20, 0),
			UpperTorso = Vector3.new(-10, 3, 0),
			Head = Vector3.new(14, 15, 0),
			RightUpperArm = Vector3.new(37, -7, -71),
			LeftUpperArm = Vector3.new(8, -33, 58),
			RightLowerArm = Vector3.new(16, 0, 0),
			LeftLowerArm = Vector3.new(72, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 2,
		Ease = "smooth",
		Drop = -0.15,
		Angles = {
			LowerTorso = Vector3.new(-8, -20, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(14, 24, 0),
			RightUpperArm = Vector3.new(36, -4, -70),
			LeftUpperArm = Vector3.new(9, -43, 50),
			RightLowerArm = Vector3.new(19, 0, 0),
			LeftLowerArm = Vector3.new(75, 0, 0),
			RightUpperLeg = Vector3.new(-22, 0, 12),
			LeftUpperLeg = Vector3.new(48, 0, -10),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(34, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
}

local FADE_IN = 0.04 -- sn
local FADE_OUT = 0.16 -- sn; yürüme animasyonuna dönüş

local FlamePillarPose = {}

FlamePillarPose.SkillTime = 0.55 -- sn
FlamePillarPose.SkillCut = 0.11 -- sn; kılıcın inmeye başladığı an
FlamePillarPose.Aimed = 0.3 -- sn; ultide kılıcın öne uzandığı an
FlamePillarPose.Lower = 0.35 -- sn; alev bitince kılıcı indirme

-- Pozun animasyona karşı ağırlığı. ending: ultide alev biteli geçen süre (sürüyorsa nil).
function FlamePillarPose.Weight(time: number, ultimate: boolean, ending: number?): number
	local left = if ultimate then FlamePillarPose.Lower - (ending or 0) else FlamePillarPose.SkillTime - time
	return math.clamp(math.min(time / FADE_IN, left / (if ultimate then FlamePillarPose.Lower else FADE_OUT)), 0, 1)
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function FlamePillarPose.Sample(time: number, ultimate: boolean, out: { [string]: CFrame }): number
	if not ultimate then
		return (SkillPose.Sample(SKILL, time, out))
	elseif time < FlamePillarPose.Aimed then
		return (SkillPose.Sample(RAISE, time, out))
	end
	return (SkillPose.Sample(HOLD, (time - FlamePillarPose.Aimed) % HOLD[#HOLD].Time, out))
end

return FlamePillarPose
