--!strict
-- Silah efektlerinin hareketi (sadece görsel): büyüme, sönme, dönme, dalgalanma. Değerler Osman'ın Blender
-- sahnelerindeki animasyonlardan (art/silah-modelleri). Listede olmayan efekt sabit durur.
export type Motion = {
	-- { an (sn), en çarpanı, yükseklik çarpanı } listesi. Tek seferlik efekt son anda biter; Hold varsa son boyda kalır.
	Keys: { { number } }?,
	-- Yerde / havada kalan, sunucunun kısa aralıkla yenilediği efekt: aynı yere gelen yenileme yeni parça çizmez.
	Hold: boolean?,
	In: number?, -- sn; açılırken büyüme
	Out: number?, -- sn; biterken küçülme
	Rise: boolean?, -- In / Out sadece yüksekliği değiştirir
	Spin: number?, -- rad/sn (dikey eksende)
	Sway: { Min: number, Max: number, Time: number }?, -- yükseklik bu aralıkta, Time sn'lik turlarla oynar
	Scatter: boolean?, -- her kopya yerine göre başka yöne döner (yan yana aynı görünmesinler)
	Ends: string?, -- doğduğu yerdeki bu efekti bitirir
	Drop: boolean?, -- yükseklik çarpanı yukarıdan aşağı uzatır (tepe yerinde kalır)
	Grow: number?, -- sn; çizgi efekti başından sonuna bu sürede uzar
	-- Her Every sn'de sıradaki açıya atlar (titreme): dikey eksende, çizgi efektinde kendi ekseninde.
	Turns: { Every: number, Angles: { number } }?,
	Fade: number?, -- sn; biterken saydamlaşır
	Sweep: { From: number, To: number, Time: number }?, -- rad, sn; dikey eksende hızlı başlayıp yavaşlayan savrulma
	Bob: number?, -- stud; havada hafifçe inip çıkar
}

local POP = { { 0, 0.35, 0.35 }, { 0.07, 1.14, 1.14 }, { 0.13, 1, 1 }, { 0.2, 0.48, 0.48 }, { 0.27, 0.03, 0.03 } }
local TWIN_FLASH = { { 0, 0.5, 0.5 }, { 0.025, 1.1, 1.1 }, { 0.08, 0.05, 0.05 } }
local MUZZLE = { { 0, 0.4, 0.4 }, { 0.03, 1.1, 1.1 }, { 0.1, 1, 1 }, { 0.24, 0.5, 0.5 } }
local THRUST_HIT = { { 0, 0.35, 0.35 }, { 0.04, 1.08, 1.08 }, { 0.12, 1, 1 }, { 0.24, 0.04, 0.04 } }
local SPEAR_BURST = { { 0, 0.3, 0.3 }, { 0.05, 1, 1 }, { 0.14, 1.08, 1.08 }, { 0.28, 1.2, 1.2 } }
local SPEAR_RING = { { 0, 0.25, 0.25 }, { 0.08, 0.65, 0.65 }, { 0.3, 1, 1 } }
local TWIN_HIT = { { 0, 0.4, 0.4 }, { 0.05, 1.1, 1.1 }, { 0.1, 1, 1 }, { 0.2, 0.05, 0.05 } }
local SPARK = { { 0, 0.35, 0.35 }, { 0.03, 0.75, 0.75 }, { 0.07, 0.35, 0.35 }, { 0.1, 0.03, 0.03 } }
local CHARGE = { { 0, 0.4, 0.4 }, { 0.05, 0.75, 0.75 }, { 0.14, 0.03, 0.03 } }
local FLAMES = { Min = 0.45, Max = 0.85, Time = 0.25 } -- yarım genişliğe oranla

local MOTIONS: { [string]: Motion } = {
	-- Oyuncunun önünden savrulur; bir vuruş sağdan sola, sıradaki soldan sağa.
	ArcSlash = {
		Keys = { { 0, 0.35, 1 }, { 0.05, 1, 1 }, { 0.34, 1, 1 } },
		Sweep = { From = math.rad(25), To = math.rad(165), Time = 0.2 },
		Fade = 0.14,
	},
	MoonSlash = {
		Keys = { { 0, 0.4, 1 }, { 0.07, 0.95, 1 }, { 0.17, 1, 1 }, { 0.24, 0.8, 1 }, { 0.32, 0.1, 0.5 } },
		Spin = 6,
	},
	-- Gökten iner, çakar, bir an kesilir, her çakışta başka yöne döner, incelir.
	Lightning = {
		Keys = {
			{ 0, 0.7, 0.05 },
			{ 0.05, 1.4, 1 },
			{ 0.09, 0.9, 1 },
			{ 0.1, 0.03, 1 },
			{ 0.115, 0.03, 1 },
			{ 0.13, 1.2, 1 },
			{ 0.2, 0.9, 1 },
			{ 0.34, 0.04, 1 },
		},
		Drop = true,
		Turns = { Every = 0.06, Angles = { 0, 2.1, 4, 0.9 } },
	},
	-- Aynı modelin ince ikinci çakması.
	LightningAfter = {
		Keys = { { 0, 0.2, 1 }, { 0.02, 0.75, 1 }, { 0.08, 0.5, 1 }, { 0.2, 0.03, 1 } },
	},
	LightningArc = {
		Keys = { { 0, 0.6, 0.6 }, { 0.06, 1.2, 1.2 }, { 0.12, 0.7, 0.7 }, { 0.17, 1, 1 }, { 0.3, 0.04, 0.04 } },
		Grow = 0.06,
		Turns = { Every = 0.05, Angles = { 0, math.pi } },
	},
	LightningContact = {
		Keys = { { 0, 0.5, 0.5 }, { 0.03, 1.15, 1.15 }, { 0.13, 0.9, 0.9 }, { 0.24, 0.05, 0.05 } },
		Spin = 6,
	},
	LightningRing = {
		Keys = { { 0, 0.05, 1 }, { 0.05, 0.33, 1 }, { 0.1, 0.58, 1 }, { 0.2, 0.88, 1 }, { 0.4, 1, 1 } },
		Fade = 0.28,
	},
	LightningSparks = {
		Keys = { { 0, 0.1, 0.1 }, { 0.12, 0.45, 0.85 }, { 0.2, 0.68, 1 }, { 0.4, 1, 0.1 } },
		Fade = 0.15,
	},
	StormCloud = { Hold = true, In = 0.3, Out = 0.15, Bob = 0.15 },
	AquaWave = { Hold = true, In = 0.18, Out = 0.2, Rise = true, Sway = { Min = 0.94, Max = 1.1, Time = 0.4 } },
	AquaWake = { Keys = { { 0, 0.9, 1 }, { 0.12, 1, 1 }, { 0.5, 1.06, 1 } }, Fade = 0.4 },
	-- Yerden kabarır, sonunda çöker; genişliği değişmez. Köpük ve damlalar: Util/EffectLayers.
	TsunamiWave = { Hold = true, In = 0.25, Out = 0.3, Rise = true, Sway = { Min = 0.94, Max = 1.08, Time = 0.5 } },
	TsunamiWake = { Keys = { { 0, 0.94, 1 }, { 0.15, 1, 1 }, { 0.65, 1.04, 1 } }, Fade = 0.5 },
	SandTornado = { Hold = true, In = 0.35, Out = 0.15, Spin = -9, Sway = { Min = 1.03, Max = 1.13, Time = 0.8 } },
	DesertStorm = { Hold = true, In = 0.35, Out = 0.15, Spin = -9, Sway = { Min = 1.03, Max = 1.13, Time = 0.8 } },
	-- Fırlayan baltanın arkasından uzar (ProjectileRenderer LINE_DELAYS).
	FireTrail = { Hold = true, In = 0.1, Out = 0.15, Grow = 0.24 },
	FireTongues = { Hold = true, In = 0.1, Out = 0.15, Grow = 0.24, Sway = FLAMES },
	-- Pride Axe: alev fışkırır, sonra çizgi yandıkça alçak alev olarak kalır.
	FireBurst = {
		Hold = true,
		Keys = { { 0, 0.6, 0.05 }, { 0.07, 1, 1.7 }, { 0.15, 1, 1.45 }, { 0.3, 0.95, 0.7 }, { 0.42, 0.9, 0.47 } },
		Out = 0.2,
		Sway = { Min = 0.8, Max = 1.2, Time = 0.35 },
	},
	IceTrail = { Hold = true, In = 0.15, Out = 0.15, Scatter = true },
	IceImpact = {
		Keys = { { 0, 0.22, 0.22 }, { 0.07, 1.37, 1.37 }, { 0.13, 0.8, 0.8 }, { 0.2, 0.1, 0.1 } },
	},
	BloodStar = { Hold = true, In = 0.3, Out = 0.06, Spin = 6 }, -- düşmanın gövdesinde, onunla kayar
	-- Gövdede patlar, savrulup dağılır.
	BloodNova = {
		Keys = { { 0, 0.3, 0.3 }, { 0.05, 0.95, 0.95 }, { 0.1, 1.08, 1.08 }, { 0.2, 1.15, 1.1 }, { 0.34, 1.25, 0.95 } },
		Scatter = true,
		Spin = 1.5,
		Fade = 0.16,
	},
	LavaBurst = {
		Keys = {
			{ 0, 0.22, 0.24 },
			{ 0.07, 0.82, 1.17 },
			{ 0.13, 1, 1 },
			{ 0.2, 0.99, 0.68 },
			{ 0.27, 0.88, 0.31 },
			{ 0.33, 0.07, 0.02 },
		},
		Spin = 2,
	},
	LavaPool = { Hold = true, In = 0.1, Out = 0.12 },
	ArrowEcho = { Keys = POP },
	LightImpact = { Keys = POP },
	LightCharge = { Keys = CHARGE },
	EchoCharge = { Keys = CHARGE },
	BloodSpark = { Keys = SPARK },
	TwinFlash = { Keys = TWIN_FLASH },
	TwinFlashRed = { Keys = TWIN_FLASH },
	TwinHit = { Keys = TWIN_HIT },
	TwinHitRed = { Keys = TWIN_HIT },
	HornetHit = { Keys = TWIN_HIT },
	SpearBurst = { Keys = SPEAR_BURST, Fade = 0.12 },
	SpearBurstGold = { Keys = SPEAR_BURST, Fade = 0.12 },
	SpearRing = { Keys = SPEAR_RING, Fade = 0.2 },
	SpearRingGold = { Keys = SPEAR_RING, Fade = 0.2 },
	EnumaMuzzle = { Keys = MUZZLE, Fade = 0.08 },
	ElishMuzzle = { Keys = MUZZLE, Fade = 0.1 },
	EnumaHit = { Keys = THRUST_HIT },
	ElishHit = { Keys = THRUST_HIT },
	-- Kanayan düşmanın altında; sunucu yeniledikçe yeniden sıçrar.
	Bleed = {
		Keys = { { 0, 0.7, 0.35 }, { 0.08, 1.05, 0.9 }, { 0.2, 1, 1.45 }, { 0.38, 1, 0.5 }, { 0.5, 0.85, 0.3 } },
		Scatter = true,
		Fade = 0.12,
	},
	-- Zehirli düşmanın altında; sunucu yeniledikçe yeniden kabarır.
	PoisonMark = {
		Keys = { { 0, 0.7, 0.2 }, { 0.1, 1.05, 0.75 }, { 0.3, 1, 1.1 }, { 0.5, 0.95, 0.8 }, { 0.62, 0.8, 0.3 } },
		Scatter = true,
		Fade = 0.15,
	},
	RaikoBlast = {
		Keys = { { 0, 0.2, 0.3 }, { 0.05, 0.85, 1.15 }, { 0.12, 1, 1 }, { 0.24, 1, 0.55 }, { 0.36, 0.9, 0.05 } },
	},
}

local HOLD_LIFE = 0.5 -- sunucu 0.2-0.25 sn'de bir yeniler; gecikmede küçülüp büyümesin diye daha uzun

local EffectMotion = {}

function EffectMotion.Get(name: string): Motion?
	return MOTIONS[name]
end

-- Efektin süresi (sn); kalıcı efektte yenilenmezse bu kadar sonra biter.
function EffectMotion.Life(motion: Motion): number
	local keys = motion.Keys
	return if keys and not motion.Hold then keys[#keys][1] else HOLD_LIFE
end

local function keyScale(keys: { { number } }, age: number): (number, number)
	for k = 2, #keys do
		local b = keys[k]
		if age <= b[1] then
			local a = keys[k - 1]
			local t = (age - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
		end
	end
	local last = keys[#keys]
	return last[2], last[3]
end

-- (en, yükseklik) çarpanı. age: doğduğundan beri, left: bitmesine kalan süre, clock: ortak görsel saat.
function EffectMotion.Scale(motion: Motion, age: number, left: number, clock: number): (number, number)
	local wide, tall = 1, 1
	if motion.Keys then
		wide, tall = keyScale(motion.Keys, age)
		if not motion.Hold then
			return wide, tall
		end
	end
	local size = 1
	if motion.In then
		size = math.min(size, 0.15 + 0.85 * age / motion.In)
	end
	if motion.Out then
		size = math.min(size, left / motion.Out)
	end
	size = math.max(size, 0.02)
	if motion.Rise then
		tall *= size
		size = 1
	end
	local sway = motion.Sway
	if sway then
		local wave = 0.5 + 0.5 * math.sin(clock * 2 * math.pi / sway.Time)
		return size * wide, size * tall * (sway.Min + (sway.Max - sway.Min) * wave)
	end
	return size * wide, size * tall
end

-- Savrulma açısı (rad).
function EffectMotion.Sweep(motion: Motion, age: number): number
	local sweep = motion.Sweep
	if sweep == nil then
		return 0
	end
	local share = 1 - (1 - math.clamp(age / sweep.Time, 0, 1)) ^ 2.4
	return sweep.From + (sweep.To - sweep.From) * share
end

-- Titreme açısı (rad).
function EffectMotion.Turn(motion: Motion, age: number): number
	local turns = motion.Turns
	return if turns then turns.Angles[math.min(math.floor(age / turns.Every), #turns.Angles - 1) + 1] else 0
end

return EffectMotion
