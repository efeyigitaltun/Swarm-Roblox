--!strict
-- Kare kare çizilen arayüz animasyonlarının ortak hesapları (CardStage, EvolveScene): bir anın değeri sadece
-- geçen süreden bulunur, bu yüzden animasyon istenen yere atlayabilir. Yıldız havuzu da burada.
local DesignKit = require(script.Parent.DesignKit)

export type Key = { number } -- { an, değer }
export type Star = {
	Label: ImageLabel,
	X: number,
	Y: number,
	Dx: number,
	Dy: number,
	Size: number,
	Start: number,
	Time: number,
	Loop: boolean,
}

local Motion = {}

-- start'ta başlayıp time süren olayın 0..1 ilerlemesi.
function Motion.phase(t: number, start: number, time: number): number
	return math.clamp((t - start) / time, 0, 1)
end

function Motion.lerp(a: number, b: number, p: number): number
	return a + (b - a) * p
end

-- Hedefi biraz aşıp geri gelen yumuşama (pop). strength: ne kadar aşar.
function Motion.back(p: number, strength: number?): number
	local s = strength or 1.7
	local q = p - 1
	return 1 + (s + 1) * q * q * q + s * q * q
end

function Motion.out(p: number): number
	return 1 - (1 - p) * (1 - p)
end

-- Anahtar kareler arasında doğrusal değer.
function Motion.keys(p: number, list: { Key }): number
	local last = list[1]
	for _, key in list do
		if p <= key[1] then
			local span = key[1] - last[1]
			return if span <= 0 then key[2] else last[2] + (key[2] - last[2]) * (p - last[1]) / span
		end
		last = key
	end
	return last[2]
end

function Motion.stars(parent: Instance, count: number, layer: number): { Star }
	local list: { Star } = {}
	for index = 1, count do
		local label = DesignKit.image(parent, "ui_fx_spark", 0, 0, 10)
		label.Name = "Star"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.ZIndex = layer
		label.Visible = false
		list[index] =
			{ Label = label, X = 0, Y = 0, Dx = 0, Dy = 0, Size = 0, Start = math.huge, Time = 1, Loop = false }
	end
	return list
end

-- first'ten başlayarak count yıldızı (x, y)'den çevreye saçılacak şekilde kurar; sıradaki boş yıldızı döner.
function Motion.burst(
	stars: { Star },
	first: number,
	count: number,
	x: number,
	y: number,
	reach: number,
	size: number,
	colors: { Color3 },
	start: number
): number
	for index = 1, count do
		local star = stars[first]
		if star == nil then
			break
		end
		local angle = index / count * math.pi * 2 + (index % 3) * 0.21
		local distance = reach * (0.62 + (index * 7 % 5) * 0.12)
		star.X, star.Y = x, y
		star.Dx, star.Dy = math.cos(angle) * distance, math.sin(angle) * distance
		star.Size = size * (0.6 + (index % 4) * 0.2)
		star.Start, star.Time, star.Loop = start, 0.6 + (index % 3) * 0.14, false
		star.Label.ImageColor3 = colors[index % #colors + 1]
		first += 1
	end
	return first
end

-- Kullanılmayan yıldızları gizler.
function Motion.clearStars(stars: { Star }, first: number)
	for index = first, #stars do
		stars[index].Start = math.huge
		stars[index].Label.Visible = false
	end
end

function Motion.drawStars(stars: { Star }, t: number)
	for _, star in stars do
		local p = (t - star.Start) / star.Time
		if star.Loop and p > 1 then
			p %= 1
		end
		local shown = p >= 0 and p < 1
		star.Label.Visible = shown
		if shown then
			local moved = if star.Loop then p else Motion.out(p)
			local grow = Motion.keys(p, { { 0, 0.3 }, { 0.5, 1.2 }, { 1, 0.2 } })
			star.Label.Position = UDim2.fromOffset(star.X + star.Dx * moved, star.Y + star.Dy * moved)
			star.Label.Size = UDim2.fromOffset(star.Size * grow, star.Size * grow)
			star.Label.Rotation = p * 200
			star.Label.ImageTransparency = math.max((p - 0.6) / 0.4, 0)
		end
	end
end

return Motion
