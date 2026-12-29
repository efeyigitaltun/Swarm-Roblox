--!strict
-- Blast God'ın Q hareketi: R15 pozları ve sıçramanın yükseklik eğrisi (sadece görsel). Çömelir, avuçlarından ateşle
-- fırlar, havada takla atar, iki avucunu yere vurur. Zamanlar 0,8 sn'lik CastTime içindir, başka CastTime'a oranlanır.
-- Açılar derece (YXZ sırası), eklemin durduğu yere göre; Drop: gövdenin 3 stud yüksekliğindeki kök için alçalması.
-- Kaynak pozlar Blender önizlemesiyle aynıdır.
type Key = { Time: number, Ease: string, Drop: number, Angles: { [string]: Vector3 } }

local KEYS: { Key } = {
	{
		Time = 0,
		Ease = "smooth",
		Drop = -0.01,
		Angles = {
			LowerTorso = Vector3.new(0, 18, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(6, -10, 0),
			RightUpperArm = Vector3.new(8, 0, 16),
			LeftUpperArm = Vector3.new(34, 0, -14),
			RightLowerArm = Vector3.new(48, 0, 0),
			LeftLowerArm = Vector3.new(48, 0, 0),
			RightHand = Vector3.new(-6, 0, 0),
			LeftHand = Vector3.new(-6, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 6),
			LeftUpperLeg = Vector3.new(26, 0, -6),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-26, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
	{
		Time = 0.1,
		Ease = "out",
		Drop = -0.69,
		Angles = {
			LowerTorso = Vector3.new(-24, 0, 0),
			UpperTorso = Vector3.new(-34, 0, 0),
			Head = Vector3.new(34, 0, 0),
			RightUpperArm = Vector3.new(-42, 0, 22),
			LeftUpperArm = Vector3.new(-42, 0, -22),
			RightLowerArm = Vector3.new(18, 0, 0),
			LeftLowerArm = Vector3.new(18, 0, 0),
			RightHand = Vector3.new(62, 0, 0),
			LeftHand = Vector3.new(62, 0, 0),
			RightUpperLeg = Vector3.new(92, 0, 12),
			LeftUpperLeg = Vector3.new(92, 0, -12),
			RightLowerLeg = Vector3.new(-112, 0, 0),
			LeftLowerLeg = Vector3.new(-112, 0, 0),
			RightFoot = Vector3.new(38, 0, 0),
			LeftFoot = Vector3.new(38, 0, 0),
		},
	},
	{
		Time = 0.17,
		Ease = "out",
		Drop = 0.00,
		Angles = {
			LowerTorso = Vector3.new(-6, 0, 0),
			UpperTorso = Vector3.new(8, 0, 0),
			Head = Vector3.new(22, 0, 0),
			RightUpperArm = Vector3.new(-22, 0, 16),
			LeftUpperArm = Vector3.new(-22, 0, -16),
			RightLowerArm = Vector3.new(2, 0, 0),
			LeftLowerArm = Vector3.new(2, 0, 0),
			RightHand = Vector3.new(72, 0, 0),
			LeftHand = Vector3.new(72, 0, 0),
			RightUpperLeg = Vector3.new(20, 0, 3),
			LeftUpperLeg = Vector3.new(-14, 0, -3),
			RightLowerLeg = Vector3.new(-34, 0, 0),
			LeftLowerLeg = Vector3.new(-10, 0, 0),
			RightFoot = Vector3.new(-42, 0, 0),
			LeftFoot = Vector3.new(-42, 0, 0),
		},
	},
	{
		Time = 0.34,
		Ease = "smooth",
		Drop = -0.00,
		Angles = {
			LowerTorso = Vector3.new(-130, 0, 0),
			UpperTorso = Vector3.new(-32, 0, 0),
			Head = Vector3.new(-14, 0, 0),
			RightUpperArm = Vector3.new(60, 0, 26),
			LeftUpperArm = Vector3.new(60, 0, -26),
			RightLowerArm = Vector3.new(74, 0, 0),
			LeftLowerArm = Vector3.new(74, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(104, 0, 8),
			LeftUpperLeg = Vector3.new(104, 0, -8),
			RightLowerLeg = Vector3.new(-118, 0, 0),
			LeftLowerLeg = Vector3.new(-118, 0, 0),
			RightFoot = Vector3.new(-20, 0, 0),
			LeftFoot = Vector3.new(-20, 0, 0),
		},
	},
	{
		Time = 0.52,
		Ease = "out",
		Drop = -0.00,
		Angles = {
			LowerTorso = Vector3.new(-352, 0, 0),
			UpperTorso = Vector3.new(20, 0, 0),
			Head = Vector3.new(-22, 0, 0),
			RightUpperArm = Vector3.new(196, 0, 34),
			LeftUpperArm = Vector3.new(196, 0, -34),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(26, 0, 0),
			RightHand = Vector3.new(-64, 0, 0),
			LeftHand = Vector3.new(-64, 0, 0),
			RightUpperLeg = Vector3.new(-4, 0, 10),
			LeftUpperLeg = Vector3.new(38, 0, -10),
			RightLowerLeg = Vector3.new(-62, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(-30, 0, 0),
			LeftFoot = Vector3.new(-30, 0, 0),
		},
	},
	{
		Time = 0.6,
		Ease = "smooth",
		Drop = -0.00,
		Angles = {
			LowerTorso = Vector3.new(-352, 0, 0),
			UpperTorso = Vector3.new(20, 0, 0),
			Head = Vector3.new(-22, 0, 0),
			RightUpperArm = Vector3.new(196, 0, 34),
			LeftUpperArm = Vector3.new(196, 0, -34),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(26, 0, 0),
			RightHand = Vector3.new(-64, 0, 0),
			LeftHand = Vector3.new(-64, 0, 0),
			RightUpperLeg = Vector3.new(-4, 0, 10),
			LeftUpperLeg = Vector3.new(38, 0, -10),
			RightLowerLeg = Vector3.new(-62, 0, 0),
			LeftLowerLeg = Vector3.new(-84, 0, 0),
			RightFoot = Vector3.new(-30, 0, 0),
			LeftFoot = Vector3.new(-30, 0, 0),
		},
	},
	{
		Time = 0.69,
		Ease = "accelerate",
		Drop = -0.00,
		Angles = {
			LowerTorso = Vector3.new(-398, 0, 0),
			UpperTorso = Vector3.new(-10, 0, 0),
			Head = Vector3.new(40, 0, 0),
			RightUpperArm = Vector3.new(318, 0, 30),
			LeftUpperArm = Vector3.new(318, 0, -30),
			RightLowerArm = Vector3.new(8, 0, 0),
			LeftLowerArm = Vector3.new(8, 0, 0),
			RightHand = Vector3.new(-20, 0, 0),
			LeftHand = Vector3.new(-20, 0, 0),
			RightUpperLeg = Vector3.new(20, 0, 10),
			LeftUpperLeg = Vector3.new(84, 0, -10),
			RightLowerLeg = Vector3.new(-52, 0, 0),
			LeftLowerLeg = Vector3.new(-104, 0, 0),
			RightFoot = Vector3.new(-18, 0, 0),
			LeftFoot = Vector3.new(-18, 0, 0),
		},
	},
	{
		Time = 0.735,
		Ease = "out",
		Drop = -0.66,
		Angles = {
			LowerTorso = Vector3.new(-388, 0, 0),
			UpperTorso = Vector3.new(-52, 0, 0),
			Head = Vector3.new(50, 0, 0),
			RightUpperArm = Vector3.new(440, 0, 16),
			LeftUpperArm = Vector3.new(440, 0, -16),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(6, 0, 0),
			RightHand = Vector3.new(84, 0, 0),
			LeftHand = Vector3.new(84, 0, 0),
			RightUpperLeg = Vector3.new(74, 0, 30),
			LeftUpperLeg = Vector3.new(118, 0, -34),
			RightLowerLeg = Vector3.new(-122, 0, 0),
			LeftLowerLeg = Vector3.new(-132, 0, 0),
			RightFoot = Vector3.new(48, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 0.79,
		Ease = "out",
		Drop = -0.83,
		Angles = {
			LowerTorso = Vector3.new(-392, 0, 0),
			UpperTorso = Vector3.new(-56, 0, 0),
			Head = Vector3.new(40, 0, 0),
			RightUpperArm = Vector3.new(436, 0, 24),
			LeftUpperArm = Vector3.new(436, 0, -24),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(26, 0, 0),
			RightHand = Vector3.new(76, 0, 0),
			LeftHand = Vector3.new(76, 0, 0),
			RightUpperLeg = Vector3.new(80, 0, 32),
			LeftUpperLeg = Vector3.new(124, 0, -36),
			RightLowerLeg = Vector3.new(-136, 0, 0),
			LeftLowerLeg = Vector3.new(-144, 0, 0),
			RightFoot = Vector3.new(56, 0, 0),
			LeftFoot = Vector3.new(36, 0, 0),
		},
	},
	{
		Time = 0.9,
		Ease = "smooth",
		Drop = -0.83,
		Angles = {
			LowerTorso = Vector3.new(-392, 0, 0),
			UpperTorso = Vector3.new(-56, 0, 0),
			Head = Vector3.new(40, 0, 0),
			RightUpperArm = Vector3.new(436, 0, 24),
			LeftUpperArm = Vector3.new(436, 0, -24),
			RightLowerArm = Vector3.new(26, 0, 0),
			LeftLowerArm = Vector3.new(26, 0, 0),
			RightHand = Vector3.new(76, 0, 0),
			LeftHand = Vector3.new(76, 0, 0),
			RightUpperLeg = Vector3.new(80, 0, 32),
			LeftUpperLeg = Vector3.new(124, 0, -36),
			RightLowerLeg = Vector3.new(-136, 0, 0),
			LeftLowerLeg = Vector3.new(-144, 0, 0),
			RightFoot = Vector3.new(56, 0, 0),
			LeftFoot = Vector3.new(36, 0, 0),
		},
	},
	{
		Time = 1.06,
		Ease = "smooth",
		Drop = -0.66,
		Angles = {
			LowerTorso = Vector3.new(-388, 0, 0),
			UpperTorso = Vector3.new(-52, 0, 0),
			Head = Vector3.new(50, 0, 0),
			RightUpperArm = Vector3.new(440, 0, 16),
			LeftUpperArm = Vector3.new(440, 0, -16),
			RightLowerArm = Vector3.new(6, 0, 0),
			LeftLowerArm = Vector3.new(6, 0, 0),
			RightHand = Vector3.new(84, 0, 0),
			LeftHand = Vector3.new(84, 0, 0),
			RightUpperLeg = Vector3.new(74, 0, 30),
			LeftUpperLeg = Vector3.new(118, 0, -34),
			RightLowerLeg = Vector3.new(-122, 0, 0),
			LeftLowerLeg = Vector3.new(-132, 0, 0),
			RightFoot = Vector3.new(48, 0, 0),
			LeftFoot = Vector3.new(28, 0, 0),
		},
	},
	{
		Time = 1.28,
		Ease = "smooth",
		Drop = -0.12,
		Angles = {
			LowerTorso = Vector3.new(-368, 8, 0),
			UpperTorso = Vector3.new(-18, 0, 0),
			Head = Vector3.new(20, 0, 0),
			RightUpperArm = Vector3.new(374, 0, 30),
			LeftUpperArm = Vector3.new(374, 0, -30),
			RightLowerArm = Vector3.new(40, 0, 0),
			LeftLowerArm = Vector3.new(40, 0, 0),
			RightHand = Vector3.new(20, 0, 0),
			LeftHand = Vector3.new(20, 0, 0),
			RightUpperLeg = Vector3.new(16, 0, 16),
			LeftUpperLeg = Vector3.new(48, 0, -14),
			RightLowerLeg = Vector3.new(-56, 0, 0),
			LeftLowerLeg = Vector3.new(-56, 0, 0),
			RightFoot = Vector3.new(32, 0, 0),
			LeftFoot = Vector3.new(12, 0, 0),
		},
	},
	{
		Time = 1.5,
		Ease = "smooth",
		Drop = -0.01,
		Angles = {
			LowerTorso = Vector3.new(-360, 18, 0),
			UpperTorso = Vector3.new(-10, -6, 0),
			Head = Vector3.new(6, -10, 0),
			RightUpperArm = Vector3.new(368, 0, 16),
			LeftUpperArm = Vector3.new(394, 0, -14),
			RightLowerArm = Vector3.new(48, 0, 0),
			LeftLowerArm = Vector3.new(48, 0, 0),
			RightHand = Vector3.new(-6, 0, 0),
			LeftHand = Vector3.new(-6, 0, 0),
			RightUpperLeg = Vector3.new(-14, 0, 6),
			LeftUpperLeg = Vector3.new(26, 0, -6),
			RightLowerLeg = Vector3.new(-26, 0, 0),
			LeftLowerLeg = Vector3.new(-26, 0, 0),
			RightFoot = Vector3.new(16, 0, 0),
			LeftFoot = Vector3.new(4, 0, 0),
		},
	},
}

local BASE_CAST = 0.8 -- sn; KEYS bu süreye göre
local CROUCH, RISEN, HANG, LANDED = 0.13, 0.5, 0.66, 0.92 -- sıçramanın payları; avuçlar patlamadan hemen önce yere değer
local SAG = 0.04 -- havada asılıyken yüksekliğin kaybolan payı
local FADE_IN = 0.05 -- sn
local FADE_OUT_FROM, FADE_OUT_TO = 0.92, 1.28 -- sn; yürüme animasyonuna dönüş

local EASES: { [string]: (number) -> number } = {
	smooth = function(t)
		return t * t * (3 - 2 * t)
	end,
	out = function(t)
		return 1 - (1 - t) ^ 3
	end,
	accelerate = function(t)
		return t * t
	end,
}

local BlastGodPose = {}

BlastGodPose.Joints = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"LeftUpperArm",
	"RightLowerArm",
	"LeftLowerArm",
	"RightHand",
	"LeftHand",
	"RightUpperLeg",
	"LeftUpperLeg",
	"RightLowerLeg",
	"LeftLowerLeg",
	"RightFoot",
	"LeftFoot",
}

-- Pozlardaki zaman: age sn, sıçrama castTime sn sürüyorsa.
function BlastGodPose.Time(age: number, castTime: number): number
	return if age < castTime then age / castTime * BASE_CAST else BASE_CAST + age - castTime
end

-- Yüksekliğin payı (0..1); alpha: sıçramanın geçen payı.
function BlastGodPose.Height(alpha: number): number
	if alpha <= CROUCH or alpha >= LANDED then
		return 0
	elseif alpha < RISEN then
		return 1 - (1 - (alpha - CROUCH) / (RISEN - CROUCH)) ^ 3
	elseif alpha < HANG then
		return 1 - SAG * ((alpha - RISEN) / (HANG - RISEN)) ^ 2
	end
	return (1 - SAG) * (1 - ((alpha - HANG) / (LANDED - HANG)) ^ 2.2)
end

-- Pozun animasyona karşı ağırlığı; 0 olunca hareket bitmiştir.
function BlastGodPose.Weight(time: number): number
	local fadeOut = (FADE_OUT_TO - time) / (FADE_OUT_TO - FADE_OUT_FROM)
	return math.clamp(math.min(time / FADE_IN, fadeOut), 0, 1)
end

function BlastGodPose.IsOver(time: number): boolean
	return time >= FADE_OUT_TO
end

-- Eklem açılarını out'a yazar (CFrame), gövdenin alçalmasını döner.
function BlastGodPose.Sample(time: number, out: { [string]: CFrame }): number
	local index = 2
	while index < #KEYS and time > KEYS[index].Time do
		index += 1
	end
	local a, b = KEYS[index - 1], KEYS[index]
	local share = EASES[b.Ease](math.clamp((time - a.Time) / (b.Time - a.Time), 0, 1))
	for _, name in BlastGodPose.Joints do
		local from, to = a.Angles[name] or Vector3.zero, b.Angles[name] or Vector3.zero
		local angles = from:Lerp(to, share)
		out[name] = CFrame.fromEulerAnglesYXZ(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
	end
	return a.Drop + (b.Drop - a.Drop) * share
end

return BlastGodPose
