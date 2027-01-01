--!strict
-- Soul görsellerinin pürüzsüz şekilleri (sadece istemci, açılışta bir kez): tüylü kanat (katman katman, sağ ve sol),
-- tek tüy, hilal, damla, halka, su birikintisi, mürekkep gibi akan alev, çatallı şimşek. Osman'ın modellerinden gelen şekiller (Crow Ninja ultisi) CrowNinjaShapes'te, Flame Pillar ejderhası FlamePillarShapes'tedir. Havuz ortaktır: Soul modülü Init'inde Reserve ile
-- kaç parça istediğini söyler, sonra Take / Give / Place kullanır; Init bütün Reserve'lerden sonra bir kez çağrılır. Şekiller burada hesaplanır ve EditableMesh ile MeshPart'a çevrilir (yüklenmiş asset gerekmez).
-- Lobi haritası belleği doldurduğu için önce burası biter: LobbyMapController haritayı WaitReady'den sonra kurar.
-- İstemcide aynı anda en fazla sekiz kadar boş EditableMesh açılabilir (lobi haritası da kullanır): her şekil kurulunca
-- sabit içeriğe çevrilir (bütçeden yer yemez) ve düzenlenebilir mesh silinir. Kurulamayan şekil (bellek, ya da Game Settings > Security'deki
-- mesh izni) yerine SoulVfxKit'in düz parçası verilir (karşılığı yoksa Take nil döner).
local AssetService = game:GetService("AssetService")

local CrowNinjaShapes = require(script.Parent.CrowNinjaShapes)
local FlamePillarShapes = require(script.Parent.FlamePillarShapes)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

export type Kind =
	"WingDark"
	| "WingMid"
	| "WingLight"
	| "WingGlow"
	| "Feather"
	| "FeatherGlow"
	| "Crescent"
	| "Edge"
	| "Drop"
	| "Ring"
	| "Puddle"
	| "Blaze"
	| "Fire"
	| "FlameArc"
	| "DragonHead"
	| "DragonBright"
	| "DragonGlow"
	| "DragonJaw"
	| "DragonJawGlow"
	| "DragonBody"
	| "DragonRidge"
	| "BoltA"
	| "BoltAGlow"
	| "BoltB"
	| "BoltBGlow"
	| "BoltC"
	| "BoltCGlow"
	| "Bead"
	| "Slit"
	| "Coil"
	| "CoilRim"
	| "Sweep"
	| "SweepRim"
	| "Funnel"
	| "Puff"
	| "StreamA"
	| "StreamAGlow"
	| "StreamB"
	| "StreamBGlow"
	| "Trail"
	| "TrailGlow"
	| "Tatter"
	| "KatanaCore"
	| "KatanaGlow"
	| "Hose"
	| "Lick"
	| "Crown"
	| "Pyre"
	| "BlazeArc"
	| "BlazeArcInk"
	| "CrownInk"
	| "PyreInk"
	| "Wall"
	| "WallInk"
	| "Blade"
	| "BladeInk"
	| "Lash"
	| "LashInk"
	| "LashGlow"
	| "LashShine"
	| "LashGrain"
	| "LashWisp"
	| "LashSpark"
	| "LashGold"
	| "Twinkle"
	| "Heart"
	| "Swirl"
	| "RayA"
	| "RayAGlow"
	| "RayB"
	| "RayBGlow"
	| "BowA"
	| "BowAGlow"
	| "BowB"
	| "BowBGlow"
	| "Crow"
	| "Quill"
	| "Flash"
	| "Seal"
	| "EyeOuter"
	| "EyeOuterDark"
	| "EyeArms"
	| "EyeArmsDark"
	| "EyePupil"
	| "EyePupilDark"
	| "MistLow"
	| "MistHigh"
-- Köşeler kendi kutusunun ortasına göredir; Offset ortanın şeklin köküne göre yeridir.
export type Shape = { Points: { Vector3 }, Triangles: { { number } }, Offset: Vector3, Size: Vector3 }
type Template = { Part: MeshPart, Offset: Vector3, Size: Vector3 }
export type Shot = { Kind: Kind, Part: BasePart, Mesh: boolean, Left: boolean } -- havuzdan alınmış parça

-- Kanat: menteşe kökte, sağ kanat +X'e, baş +Y'ye, sırt +Z'ye. Tüylerin boyu yönüne göre: üstte uzun, ortada girintili,
-- altta ikinci bir dilim; siluet kelebek kanadına benzer. { derece, stud }
local REACH = {
	{ -86, 1.2 },
	{ -66, 2.1 },
	{ -48, 2.4 },
	{ -30, 2.05 },
	{ -12, 1.35 },
	{ 6, 1.75 },
	{ 28, 2.7 },
	{ 48, 3.1 },
	{ 66, 2.85 },
}
-- Tüy sıraları: katman, tüy sayısı, boy payı, genişlik (stud), kanat yüzeyinden yükseklik.
local ROWS: { { Kind: string, Count: number, Long: number, Wide: number, Lift: number } } = {
	{ Kind = "WingDark", Count = 15, Long = 1, Wide = 0.58, Lift = 0 },
	{ Kind = "WingMid", Count = 13, Long = 0.62, Wide = 0.46, Lift = 0.07 },
	{ Kind = "WingLight", Count = 13, Long = 0.36, Wide = 0.3, Lift = 0.12 },
	{ Kind = "WingLight", Count = 12, Long = 0.2, Wide = 0.24, Lift = 0.16 },
}

local MESH_TRIES, MESH_WAIT = 20, 0.5 -- deneme, sn
local BUILDERS = 4 -- aynı anda kurulan şekil

local SoulMesh = {}

local function close(points: { Vector3 }, triangles: { { number } }): Shape
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	local middle = (low + high) / 2
	for k, point in points do
		points[k] = point - middle
	end
	return { Points = points, Triangles = triangles, Offset = middle, Size = high - low }
end

-- Halka halka örülen yüzey: point(satır payı 0..1, açı) köşenin yeri. wrap: son satır ilkine bağlanır.
local function weave(rows: number, sides: number, wrap: boolean, point: (number, number) -> Vector3): Shape
	local points, triangles = {}, {}
	local last = if wrap then rows - 1 else rows
	for r = 0, last do
		for s = 0, sides - 1 do
			table.insert(points, point(r / rows, 2 * math.pi * s / sides))
		end
	end
	for r = 0, rows - 1 do
		local above = if wrap then (r + 1) % rows else r + 1
		for s = 0, sides - 1 do
			local after = (s + 1) % sides
			local p, q = r * sides + s + 1, r * sides + after + 1
			local u, v = above * sides + s + 1, above * sides + after + 1
			table.insert(triangles, { p, q, v })
			table.insert(triangles, { p, v, u })
		end
	end
	return close(points, triangles)
end

local function reachAt(angle: number): number
	local index = 1
	while index < #REACH - 1 and angle > REACH[index + 1][1] do
		index += 1
	end
	local low, high = REACH[index], REACH[index + 1]
	local share = math.clamp((angle - low[1]) / (high[1] - low[1]), 0, 1)
	share = share * share * (3 - 2 * share)
	return low[2] + (high[2] - low[2]) * share
end

-- Tüyün yarı genişliği: dibi dar, ucu yuvarlak.
local function vane(share: number): number
	return math.min(0.25 + share * 1.9, 1) * math.sqrt(math.max(1 - math.max((share - 0.68) / 0.32, 0) ^ 2, 0.0025))
end

-- Dibi base'de, uzunluğu along yönünde ince tüy; across: genişlik yönü, out: yüzeyin dışı. İki yüzü ayrı köşelidir.
local function addFeather(
	points: { Vector3 },
	triangles: { { number } },
	base: Vector3,
	along: Vector3,
	across: Vector3,
	out: Vector3,
	long: number,
	wide: number,
	flip: boolean,
	coarse: boolean?
)
	local ROWS_ALONG, HALF = if coarse then 4 else 9, if coarse then 1 else 2
	for face = 1, -1, -2 do
		local first = #points
		for r = 0, ROWS_ALONG do
			local share = r / ROWS_ALONG
			for c = -HALF, HALF do
				local s = c / HALF
				-- Ortası (sap) kabarık, bir kenarı yanındakinin üstüne kalkık; ucu hafif kıvrık.
				local rise = 0.035 * (1 - s * s) * face + 0.03 * s + 0.09 * share * share
				local bend = 0.07 * long * share * share
				table.insert(
					points,
					base + along * long * share + across * (s * vane(share) * wide / 2 - bend) + out * rise
				)
			end
		end
		local columns = 2 * HALF + 1
		for r = 0, ROWS_ALONG - 1 do
			for c = 1, columns - 1 do
				local p = first + r * columns + c
				local q, u = p + 1, p + columns
				local v = u + 1
				if (face > 0) == flip then
					table.insert(triangles, { p, q, v })
					table.insert(triangles, { p, v, u })
				else
					table.insert(triangles, { p, v, q })
					table.insert(triangles, { p, u, v })
				end
			end
		end
	end
end

-- Tüyün sapı: ince parlak çizgi, tüyün iki yüzünden de görünür.
local function addShaft(
	points: { Vector3 },
	triangles: { { number } },
	base: Vector3,
	along: Vector3,
	across: Vector3,
	out: Vector3,
	long: number,
	thick: number,
	flip: boolean
)
	local STEPS, first = 6, #points
	for r = 0, STEPS do
		local share = 0.12 + 0.8 * r / STEPS
		local slim = thick * (1 - 0.8 * r / STEPS)
		local at = base + along * long * share - across * (0.07 * long * share * share) + out * (0.09 * share * share)
		for _, corner in { across * slim, out * 0.046, -across * slim, -out * 0.046 } do
			table.insert(points, at + corner)
		end
	end
	for r = 0, STEPS - 1 do
		for s = 0, 3 do
			local p, q = first + r * 4 + s + 1, first + r * 4 + (s + 1) % 4 + 1
			local v, u = q + 4, p + 4
			table.insert(triangles, if flip then { p, v, q } else { p, q, v })
			table.insert(triangles, if flip then { p, u, v } else { p, v, u })
		end
	end
end

-- kind: katman, side: 1 sağ, -1 sol kanat.
function SoulMesh.WingShape(kind: string, side: number): Shape
	local points, triangles = {}, {}
	for index, row in ROWS do
		local glow = kind == "WingGlow" and index <= 2
		if row.Kind ~= kind and not glow then
			continue
		end
		for face = 1, (if index == 1 then 1 else -1), -2 do
			for k = 0, row.Count - 1 do
				local share = k / (row.Count - 1)
				local angle = -84 + 148 * share
				local turn = math.rad(angle)
				-- Dipler kolun üstünde: menteşeden yukarı-dışa giden kavis.
				local arm = Vector3.new(0.12 + 0.75 * share ^ 1.3, -0.35 + 1.45 * share, 0)
				local along = Vector3.new(math.cos(turn), math.sin(turn), 0)
				local across = Vector3.new(-along.Y, along.X, 0)
				-- Kanat dışa doğru hafifçe arkaya kavislenir.
				local lift = face * row.Lift + 0.014 * k - 0.1
				local base = Vector3.new(arm.X * side, arm.Y, lift + 0.12 * arm.X)
				along = Vector3.new(along.X * side, along.Y, 0.1).Unit
				across = Vector3.new(across.X * side, across.Y, 0)
				local long = reachAt(angle) * row.Long
				if glow then
					addShaft(points, triangles, base, along, across, Vector3.zAxis, long, 0.013, side < 0)
				else
					addFeather(points, triangles, base, along, across, Vector3.zAxis, long, row.Wide, side < 0)
				end
			end
		end
	end
	return close(points, triangles)
end

-- Tek tüy: dibi kökte, ucu +Y'de, boyu 1.
function SoulMesh.FeatherShape(): Shape
	local points, triangles = {}, {}
	addFeather(points, triangles, Vector3.zero, Vector3.yAxis, Vector3.xAxis, Vector3.zAxis, 1, 0.26, true)
	return close(points, triangles)
end

function SoulMesh.FeatherGlowShape(): Shape
	local points, triangles = {}, {}
	addShaft(points, triangles, Vector3.zero, Vector3.yAxis, Vector3.xAxis, Vector3.zAxis, 1, 0.018, true)
	return close(points, triangles)
end

-- XZ düzleminde hilal: dış yarıçapı 1, ortası -Z'de, uçları sivri. thick: en kalın yerinin yarısı (verilmezse 0,11).
function SoulMesh.CrescentShape(thick: number?): Shape
	return weave(36, 4, false, function(share, turn)
		local around = (share - 0.5) * math.rad(170)
		local wide = (thick or 0.11) * math.max(math.sin(math.pi * share), 0.01) ^ 0.8
		local radius = 1 - wide + wide * math.cos(turn)
		return Vector3.new(math.sin(around) * radius, 0.2 * wide * math.sin(turn), -math.cos(around) * radius)
	end)
end

-- Sivri ucu +Y'de, boyu 1.
function SoulMesh.DropShape(): Shape
	return weave(14, 10, false, function(share, turn)
		local wide = if share < 0.3
			then 0.25 * math.sqrt(1 - (1 - share / 0.3) ^ 2)
			else 0.25 * ((1 - share) / 0.7) ^ 1.5
		wide = math.max(wide, 0.002)
		return Vector3.new(math.sin(turn) * wide, share - 0.5, math.cos(turn) * wide)
	end)
end

-- Mürekkep gibi akan alev: yukarı doğru kıvrılan, incelip kalınlaşan yumuşak teller. Dibi sık ve dolu, tepesi seyrek;
-- bazı teller kopup havada damla olur. Dibi kökte, boyu ~1, çapı ~1.
function SoulMesh.BlazeShape(seed: number, count: number, wide: number, steps: number?, sides: number?): Shape
	local STEPS, SIDES = steps or 11, sides or 4
	local random = Random.new(seed)
	local points, triangles = {}, {}
	for k = 1, count do
		local out = math.sqrt((k - 0.5) / count) * 0.44
		local around = k * 2.4 + seed
		local drop = k % 4 == 0
		local tall = if drop then random:NextNumber(0.16, 0.3) else (1 - 0.7 * out) * random:NextNumber(0.5, 1)
		local bottom = if drop then random:NextNumber(0.45, 0.75) else -0.02
		local half = wide * random:NextNumber(0.6, 1) * (if drop then 0.45 else 1)
		local base = Vector3.new(math.cos(around) * out, bottom, math.sin(around) * out)
		local turn = random:NextNumber(0, math.pi)
		local across, face =
			Vector3.new(math.cos(turn), 0, math.sin(turn)), Vector3.new(-math.sin(turn), 0, math.cos(turn))
		local phase, pinch = random:NextNumber(0, 6.28), random:NextNumber(0, 6.28)
		local first = #points
		for step = 0, STEPS do
			local share = step / STEPS
			local y = tall * share
			-- Kalınlık: dipte dolu, yukarıda boğum boğum, ucu sivri; damlanın iki ucu da sivri.
			local body = if drop
				then math.sin(math.pi * share) ^ 0.8
				else (1 - share) ^ 0.55 * (0.8 + 1.5 * (1 - share) ^ 5)
			local size = half * body * (1 + 0.6 * math.min(share * 1.6, 1) * math.sin(y * 21 + pinch)) + 0.0012
			local sway = (0.02 + 0.055 * y) * math.sin(y * 9 + phase) + 0.02 * share * math.sin(y * 23 + pinch)
			local at = base + Vector3.yAxis * y + across * sway + face * sway * 0.5
			for side = 0, SIDES - 1 do
				local angle = 2 * math.pi * side / SIDES
				table.insert(points, at + across * math.cos(angle) * size + face * math.sin(angle) * size * 0.55)
			end
		end
		for step = 0, STEPS - 1 do
			for side = 0, SIDES - 1 do
				local a, b = first + step * SIDES + side + 1, first + step * SIDES + (side + 1) % SIDES + 1
				table.insert(triangles, { a, b, b + SIDES })
				table.insert(triangles, { a, b + SIDES, a + SIDES })
			end
		end
	end
	return close(points, triangles)
end

-- Çapı 1 olan pürüzsüz küre; eksenleri ayrı ayrı büyütülebilir (Ball parçası büyütülemez).
function SoulMesh.BeadShape(): Shape
	return weave(10, 16, false, function(share, turn)
		local wide = math.max(math.sin(math.pi * share), 0.002) / 2
		return Vector3.new(math.sin(turn) * wide, -math.cos(math.pi * share) / 2, math.cos(turn) * wide)
	end)
end

-- İnce kılıç kesiği: iki ucu iğne gibi sivri, hafifçe +X'e kavisli. Boyu Y'de 1 (ortası kökte), kalınlığı 1.
function SoulMesh.SlitShape(): Shape
	return weave(16, 6, false, function(share, turn)
		local wide = math.max(math.sin(math.pi * share), 0.004) ^ 1.7 / 2
		local bow = 0.5 * math.sin(math.pi * share)
		return Vector3.new(math.sin(turn) * wide + bow, share - 0.5, math.cos(turn) * wide)
	end)
end

-- Ayrı parçaları tek şekilde toplar.
local function join(pieces: { Shape }): Shape
	local points, triangles = {}, {}
	for _, piece in pieces do
		local first = #points
		for _, point in piece.Points do
			table.insert(points, point + piece.Offset)
		end
		for _, triangle in piece.Triangles do
			table.insert(triangles, { triangle[1] + first, triangle[2] + first, triangle[3] + first })
		end
	end
	return close(points, triangles)
end

-- Yukarı süzülen aura kolu: kökte (y = 0) toplanan ipeksi teller kıvrılarak yükselir, açılıp +X'e savrulur; uç y = 1.
-- count: tel sayısı, thick: telin en geniş yerinin yarısı. Az ve kalın telli kopyası hâledir.
function SoulMesh.StreamShape(seed: number, count: number, thick: number): Shape
	local random = Random.new(seed)
	local pieces = {}
	for k = 1, count do
		local phase = k * 6.283 / count + random:NextNumber(-0.4, 0.4)
		local low, high = random:NextNumber(0, 0.12), random:NextNumber(0.78, 1)
		local wide = thick * random:NextNumber(0.7, 1.2)
		table.insert(
			pieces,
			weave(30, 4, false, function(share, turn)
				local y = low + (high - low) * share
				local apart = 0.05 + 0.13 * y
				local size = wide * math.max(math.sin(math.pi * share ^ 0.8), 0.004) ^ 0.6
				local x = 0.3 * math.sin(y * 6 + seed) * (0.25 + y) + 0.75 * y ^ 2.4 + apart * math.cos(phase + y * 5)
				local z = 0.22 * math.cos(y * 5 + seed) * y + apart * math.sin(phase + y * 5)
				-- Yassı kuşak: geniş yüzü yukarı çıktıkça döner.
				local face = phase + y * 3
				local across = size * math.cos(turn)
				local through = -0.22 * size * math.sin(turn)
				return Vector3.new(
					x + math.cos(face) * across - math.sin(face) * through,
					y,
					z + math.sin(face) * across + math.cos(face) * through
				)
			end)
		)
	end
	return join(pieces)
end

-- Yol boyunca akan dalgalı teller: boyu +Y'de 0'dan 1'e, genişliği yaklaşık 1.
function SoulMesh.TrailShape(seed: number, count: number, thick: number): Shape
	local random = Random.new(seed)
	local pieces = {}
	for k = 1, count do
		local phase, waves = random:NextNumber(0, 6.28), random:NextNumber(9, 14)
		local low, high = random:NextNumber(0, 0.1), random:NextNumber(0.88, 1)
		table.insert(
			pieces,
			weave(44, 4, false, function(share, turn)
				local y = low + (high - low) * share
				local size = thick * math.max(math.sin(math.pi * share), 0.004) ^ 0.5
				local angle = phase + y * waves
				local out = 0.16 + 0.1 * math.sin(y * 7 + k)
				return Vector3.new(
					math.cos(angle) * out + size * math.cos(turn),
					y,
					math.sin(angle) * out - 0.35 * size * math.sin(turn)
				)
			end)
		)
	end
	return join(pieces)
end

-- Hızdan geriye çekilen parça: y = 0'da çapı 1 olan kılıf, arkaya doğru sivri uçlara yırtılır; en uzun uç y = 1.
function SoulMesh.TatterShape(): Shape
	local SIDES = 18
	local random = Random.new(5)
	local long: { number } = {}
	for side = 1, SIDES do
		long[side] = if side % 2 == 0 then random:NextNumber(0.55, 1) else random:NextNumber(0.2, 0.42)
	end
	return weave(12, SIDES, false, function(share, turn)
		-- Dıştan uca gider, içten döner.
		local outside = share <= 0.6
		local along = if outside then share / 0.6 else (1 - share) / 0.4
		local radius = 0.5 * (1 - 0.4 * along) * (if outside then 1 else math.max(along, 0.004) ^ 0.5)
		local side = math.round(turn / (2 * math.pi) * SIDES) % SIDES + 1
		return Vector3.new(math.sin(turn) * radius, along * long[side], math.cos(turn) * radius)
	end)
end

-- Alev dilinin yarı genişliği: dibi dolgun, ucu iğne gibi (en geniş yeri 1).
local function flameWidth(share: number): number
	return math.max((share + 0.06) ^ 0.55 * (1 - share) ^ 1.15 * 2.05, 0.004)
end

-- Tek alev dili: kökten yükselir, S çizip ucunu +X'e kıvırır. Boyu 1, genişliği yaklaşık 0,4.
function SoulMesh.LickShape(): Shape
	return weave(18, 8, false, function(share, turn)
		local wide = 0.19 * flameWidth(share)
		local bend = 0.13 * math.sin(share * 5.2) + 0.3 * share ^ 2.6
		return Vector3.new(bend + wide * math.cos(turn), share, -0.42 * wide * math.sin(turn))
	end)
end

-- Bedeni saran alev halesi: çember üstünde (yarıçap 1) count dil, uçları -Y dönüşüne doğru sarılır; boyu 1.
function SoulMesh.CrownShape(seed: number, count: number, rim: number): Shape
	local random = Random.new(seed)
	local pieces = {}
	for k = 1, count do
		local from = k * 2 * math.pi / count + random:NextNumber(-0.12, 0.12)
		local tall = if k % 2 == 0 then random:NextNumber(0.78, 1) else random:NextNumber(0.42, 0.66)
		local wrap = random:NextNumber(0.75, 1.15)
		table.insert(
			pieces,
			weave(16, 6, false, function(share, turn)
				local wide = 0.4 * flameWidth(share) + rim
				local angle = from - wrap * share ^ 1.25 - 0.1 * math.sin(share * 5) + wide * math.cos(turn)
				local radius = 1 + 0.12 * share ^ 2 - (0.16 * wide + 0.6 * rim) * math.sin(turn)
				-- Dil sarıldıkça genişliği yükselişine dik kalsın diye arka kenarı biraz alçalır.
				local high = tall * share + 0.12 * wide * math.cos(turn) * share
				return Vector3.new(math.sin(angle) * radius, high, math.cos(angle) * radius)
			end)
		)
	end
	return join(pieces)
end

-- Aynı şeklin çizgi film konturu: biraz şişkin (rim) kurulur, yüzleri içe çevrilir; sadece arkadaki yüzler görünür.
local function inkOf(shape: Shape): Shape
	for _, triangle in shape.Triangles do
		triangle[2], triangle[3] = triangle[3], triangle[2]
	end
	return shape
end

-- Ateş izinin bir parçası: Z boyunca 1 uzun, 1 yüksek alev sırtı. Dilleri +Z'ye (geriye) yatar ve bir sonraki parçanın
-- üstüne taşar; uç uca eklenen parçalar tek alev gibi görünür.
function SoulMesh.WallShape(rim: number): Shape
	local TONGUES = {
		{ At = -0.42, Tall = 0.62, Wide = 0.25, Side = 0.1 },
		{ At = -0.18, Tall = 1, Wide = 0.34, Side = -0.08 },
		{ At = 0.08, Tall = 0.48, Wide = 0.24, Side = 0.16 },
		{ At = 0.3, Tall = 0.76, Wide = 0.28, Side = -0.12 },
	}
	local pieces = {
		weave(10, 8, false, function(share, turn)
			local round = math.max(math.sin(math.pi * share), 0.02) ^ 0.2
			local high = math.max(math.sin(turn), -0.1) * (0.3 * round + rim)
			return Vector3.new(math.cos(turn) * (0.34 * round + rim), high, 1.3 * share - 0.65)
		end),
	}
	for k, tongue in TONGUES do
		table.insert(
			pieces,
			weave(14, 7, false, function(share, turn)
				local wide = tongue.Wide * flameWidth(share) + rim
				local back = 0.75 * share ^ 1.6 + 0.09 * math.sin(share * 5.5 + k)
				return Vector3.new(
					tongue.Side * (1 + 0.8 * math.sin(share * 4 + k)) + math.cos(turn) * wide * 0.8,
					tongue.Tall * share,
					tongue.At + back - math.sin(turn) * wide
				)
			end)
		)
	end
	return join(pieces)
end

-- Kıvrılan namlunun bir dilimi: +Y boyunca 1 uzun, X'te 1 geniş, ince baklava kesitli.
function SoulMesh.BladeShape(rim: number): Shape
	return weave(4, 4, false, function(share, turn)
		local x, z = math.sin(turn) * (0.5 + rim), math.cos(turn) * (0.11 + rim * 0.6)
		return Vector3.new(x, share - 0.5, z)
	end)
end

-- Kırbaç savurmasının izi: XZ düzleminde (yarıçapı 1, ortası -Z'de) başı dolgun, kuyruğu uzayıp incelen kurdele;
-- içinde iki ince tel. Baş +Y dönüşünün ucundadır (solda). spread: genişliğin katı, tall: kalınlığının
-- genişliğine oranı (parıltı gövdeden geniş ama ince: sadece kenarlardan taşar).
local LASH_STRANDS = {
	{ Radius = 1, Wide = 0.06, From = -1.75, To = 1.35 },
	{ Radius = 0.87, Wide = 0.028, From = -1.3, To = 1.05 },
	{ Radius = 0.78, Wide = 0.016, From = -0.7, To = 0.95 },
}

-- Kurdelenin orta çizgisi (açı, yarıçap, yükseklik) ve o yerdeki yarı genişliği.
local function lashLine(index: number, share: number): (number, number, number, number)
	local strand = LASH_STRANDS[index]
	-- Kuyruk (0) iğne gibi başlar, başa doğru kalınlaşır, uçta kapanır.
	local size = share ^ 0.9 * math.min((1 - share) / 0.16, 1) ^ 0.6
	local around = strand.From + (strand.To - strand.From) * share
	local radius = strand.Radius * (0.86 + 0.14 * math.sin(math.pi * (0.15 + 0.7 * share)))
	return around, radius, 0.03 * math.sin(share * 7 + index * 2), strand.Wide * math.max(size, 0.01)
end

function SoulMesh.LashShape(rim: number, spread: number, tall: number): Shape
	local pieces = {}
	for k = 1, #LASH_STRANDS do
		table.insert(
			pieces,
			weave(if k == 1 then 48 else 30, 6, false, function(share, turn)
				local around, radius, high, wide = lashLine(k, share)
				wide = wide * spread + rim
				radius += wide * math.cos(turn)
				high -= tall * wide * math.sin(turn)
				return Vector3.new(-math.sin(around) * radius, high, -math.cos(around) * radius)
			end)
		)
	end
	return join(pieces)
end

-- Kurdelenin üstündeki fırça çizgileri. Strand: hangi kurdele, Side: enine yeri (kurdelenin yarı genişliği 1), Wide: kalınlığı, From / To: kuyruktan
-- başa payı, Lift: kurdelenin yüzünden yüksekliği.
type Stroke = { Strand: number, Side: number, Wide: number, From: number, To: number, Lift: number }
local function lashStrokes(strokes: { Stroke }): Shape
	local pieces = {}
	for k, stroke in strokes do
		table.insert(
			pieces,
			weave(40, 5, false, function(share, turn)
				local around, radius, high, wide =
					lashLine(stroke.Strand, stroke.From + (stroke.To - stroke.From) * share)
				-- Kuru fırça: kalınlığı titrer, yer yer kıl gibi incelir, iki ucu sivridir.
				local rough = 0.66 + 0.26 * math.sin(share * 17 + k * 2.3) + 0.18 * math.sin(share * 39 + k * 1.7)
				local thin = wide * stroke.Wide * math.max(rough, 0.1) * math.max(math.sin(math.pi * share), 0.01) ^ 0.6
				radius += wide * (stroke.Side + 0.08 * math.sin(share * 9 + k)) + thin * math.cos(turn)
				high -= (wide * (0.36 + stroke.Lift)) * math.sin(turn)
				return Vector3.new(-math.sin(around) * radius, high, -math.cos(around) * radius)
			end)
		)
	end
	return join(pieces)
end

-- Beyaz öz: yan yana akan, ayrı yerlerde başlayıp biten parlak çizgiler.
function SoulMesh.LashShineShape(): Shape
	return lashStrokes({
		{ Strand = 1, Side = 0.08, Wide = 0.44, From = 0.26, To = 0.995, Lift = 0.03 },
		{ Strand = 1, Side = 0.66, Wide = 0.13, From = 0.4, To = 0.95, Lift = 0.03 },
		{ Strand = 1, Side = -0.5, Wide = 0.15, From = 0.45, To = 0.97, Lift = 0.03 },
		{ Strand = 1, Side = 0.42, Wide = 0.06, From = 0.08, To = 0.5, Lift = 0.03 },
		{ Strand = 2, Side = 0.1, Wide = 0.4, From = 0.25, To = 0.99, Lift = 0.03 },
		{ Strand = 3, Side = 0.1, Wide = 0.4, From = 0.3, To = 0.99, Lift = 0.03 },
	})
end

-- Koyu fırça damarları.
function SoulMesh.LashGrainShape(): Shape
	return lashStrokes({
		{ Strand = 1, Side = 0.86, Wide = 0.3, From = 0.2, To = 0.97, Lift = 0.07 },
		{ Strand = 1, Side = -0.86, Wide = 0.34, From = 0.26, To = 0.97, Lift = 0.07 },
		{ Strand = 1, Side = 0.4, Wide = 0.13, From = 0.34, To = 0.9, Lift = 0.07 },
		{ Strand = 1, Side = -0.27, Wide = 0.12, From = 0.42, To = 0.98, Lift = 0.07 },
		{ Strand = 1, Side = -0.7, Wide = 0.08, From = 0.1, To = 0.6, Lift = 0.07 },
		{ Strand = 2, Side = 0.75, Wide = 0.32, From = 0.25, To = 0.96, Lift = 0.07 },
		{ Strand = 2, Side = -0.72, Wide = 0.3, From = 0.35, To = 0.98, Lift = 0.07 },
	})
end

-- Kurdelenin dışından kopan ince teller: kuyruktan başa boyları ve yarıçapları ayrı.
function SoulMesh.LashWispShape(seed: number, count: number): Shape
	local random = Random.new(seed)
	local pieces = {}
	for k = 1, count do
		local from = random:NextNumber(-1.9, 0.5)
		local long = random:NextNumber(0.35, 1.1)
		local off = random:NextNumber(0.03, 0.13) * (if k % 3 == 0 then -1 else 1)
		local wide = random:NextNumber(0.003, 0.0075)
		local lift, bend = random:NextNumber(-0.05, 0.08), random:NextNumber(0.02, 0.09)
		table.insert(
			pieces,
			weave(14, 4, false, function(share, turn)
				local around = from + long * share
				local _, radius = lashLine(1, math.clamp((around + 1.75) / 3.1, 0, 1))
				local thin = wide * math.max(math.sin(math.pi * share ^ 0.7), 0.02)
				radius += off + bend * share ^ 2 + thin * math.cos(turn)
				return Vector3.new(
					-math.sin(around) * radius,
					lift * (0.4 + share) - thin * math.sin(turn),
					-math.cos(around) * radius
				)
			end)
		)
	end
	return join(pieces)
end

-- Savurmanın çevresindeki ışıltı tozu: kurdele boyunca kümelenen minik, uzunca elmaslar.
function SoulMesh.LashSparkShape(seed: number, count: number): Shape
	local random = Random.new(seed)
	local pieces = {}
	for _ = 1, count do
		local around, radius, high = lashLine(1, random:NextNumber(0.15, 1))
		radius += random:NextNumber(-1, 1) * random:NextNumber(0.05, 0.24)
		high += random:NextNumber(-0.08, 0.14)
		local size = 0.0022 + 0.0045 * random:NextNumber(0, 1) ^ 2.5
		local long = size * random:NextNumber(1, 3.6)
		table.insert(
			pieces,
			weave(2, 4, false, function(share, turn)
				local wide = size * math.max(math.sin(math.pi * share), 0.02)
				local along = around + (share - 0.5) * 2 * long / radius
				local out = radius + wide * math.cos(turn)
				return Vector3.new(-math.sin(along) * out, high - wide * math.sin(turn), -math.cos(along) * out)
			end)
		)
	end
	return join(pieces)
end

-- Dört kollu ışık yıldızı: XY düzleminde, uzun kolu 1.
function SoulMesh.TwinkleShape(): Shape
	return weave(2, 8, false, function(share, turn)
		local corner = math.round(turn / (math.pi / 4))
		local out = if corner % 2 == 1 then 0.09 elseif corner % 4 == 0 then 1 else 0.55
		out *= if share == 0.5 then 1 else 0.02
		return Vector3.new(math.sin(turn) * out, math.cos(turn) * out, (0.5 - share) * 0.12)
	end)
end

-- Kalp: XY düzleminde 1 geniş, yastık gibi şişkin; sivri ucu -Y'de.
function SoulMesh.HeartShape(): Shape
	return weave(6, 26, false, function(share, turn)
		local size = math.max(math.sin(math.pi * share), 0.01) ^ 0.45
		local x = 16 * math.sin(turn) ^ 3
		local y = 13 * math.cos(turn) - 5 * math.cos(2 * turn) - 2 * math.cos(3 * turn) - math.cos(4 * turn)
		return Vector3.new(x / 32 * size, (y + 2) / 32 * size, (0.5 - share) * 0.36)
	end)
end

-- Yerden yükselen alev: ortada uzun, çevresinde kısa beş dil; boyu 1, genişliği yaklaşık 1.
function SoulMesh.PyreShape(rim: number): Shape
	local TONGUES = {
		{ At = Vector3.new(0, 0, 0), Tall = 1, Wide = 0.24, Turn = 0.4, Hook = 0.16 },
		{ At = Vector3.new(0.24, 0, 0.08), Tall = 0.7, Wide = 0.19, Turn = 0, Hook = 0.2 },
		{ At = Vector3.new(-0.23, 0, 0.1), Tall = 0.62, Wide = 0.19, Turn = 2.7, Hook = 0.2 },
		{ At = Vector3.new(0.03, 0, -0.24), Tall = 0.52, Wide = 0.18, Turn = 1.6, Hook = 0.18 },
		{ At = Vector3.new(-0.06, 0, 0.27), Tall = 0.42, Wide = 0.17, Turn = 4.5, Hook = 0.18 },
	}
	local pieces = {}
	for k, tongue in TONGUES do
		local out = Vector3.new(math.cos(tongue.Turn), 0, math.sin(tongue.Turn))
		table.insert(
			pieces,
			weave(14, 7, false, function(share, turn)
				local wide = tongue.Wide * flameWidth(share) + rim
				local bend = tongue.Hook * (0.5 * math.sin(share * 5 + k) * share + share ^ 2.2)
				return tongue.At
					+ out * bend
					+ Vector3.new(math.cos(turn) * wide, tongue.Tall * share, -math.sin(turn) * wide)
			end)
		)
	end
	return join(pieces)
end

-- Bacağı saran kor: uzvun kutusuna oturan kılıf (dibi y = 0, genişliği 1); üst kenarı yukarı akan dillere ayrılır, en uzunu y = 1.
function SoulMesh.HoseShape(): Shape
	local SIDES = 32
	return weave(16, SIDES, false, function(share, turn)
		local a, b = math.sin(turn), math.cos(turn)
		local square = 0.5 / (a ^ 4 + b ^ 4) ^ 0.25
		local tongue = (0.5 + 0.5 * math.cos(turn * 6 + 0.8)) ^ 1.6
		local tall = 0.5 + tongue * (0.32 + 0.18 * math.sin(turn * 2 + 1))
		-- Dıştan tepeye çıkar, içten geri döner; dibi kapalıdır.
		local outside = share <= 0.7
		local along = if outside then share / 0.7 else (1 - share) / 0.3
		local radius = square * math.min(along / 0.06, 1) * (if outside then 1 else 0.9 * along ^ 0.3)
		return Vector3.new(a * radius, along * tall, b * radius)
	end)
end

-- Alevli hilal: XZ düzleminde Crescent gibi (yarıçapı 1, ortası -Z'de); dış kenarından geriye kıvrılan diller kopar.
function SoulMesh.BlazeArcShape(flame: number, rim: number): Shape
	local TONGUES = 11
	local pieces = {
		weave(40, 6, false, function(share, turn)
			local around = (share - 0.5) * math.rad(176)
			local wide = 0.1 * math.max(math.sin(math.pi * share), 0.01) ^ 0.7 + rim
			local radius = 0.97 + wide * math.cos(turn)
			return Vector3.new(math.sin(around) * radius, 0.4 * wide * math.sin(turn), -math.cos(around) * radius)
		end),
	}
	for k = 1, TONGUES do
		local place = k / (TONGUES + 1)
		local size = math.sin(math.pi * place) ^ 0.6 * (if k % 2 == 0 then 1 else 0.66)
		local from = (place - 0.5) * math.rad(160)
		table.insert(
			pieces,
			weave(14, 6, false, function(share, turn)
				local wide = 0.12 * size * flameWidth(share) + rim
				-- Dil önce hilal boyunca akar, sonra dışa kıvrılır.
				local angle = from + 0.62 * size * share ^ 0.9
				local radius = 0.98 + flame * size * share ^ 1.9 + wide * math.cos(turn)
				local high = 0.45 * wide * math.sin(turn) + 0.05 * size * math.sin(share * 4 + k * 2)
				return Vector3.new(math.sin(angle) * radius, high, -math.cos(angle) * radius)
			end)
		)
	end
	return join(pieces)
end

-- Katananın namlusuna oturan ışık (assets/SoulWeapons/HunterBlade ölçüsünde: kök kabzada, namlu +Y, sırtı +Z).
-- thick, wide: yarı kalınlık ve genişlik; flame: sırtından uca doğru yatan alev dişlerinin boyu.
function SoulMesh.KatanaShape(thick: number, wide: number, flame: number): Shape
	local FROM, LONG, BEND = 0.66, 4.05, math.rad(11)
	return weave(48, 6, false, function(share, turn)
		local bend = BEND * share
		local size = math.min(math.min(share / 0.05, 1), ((1 - share) / 0.14) ^ 0.7)
		size = math.max(size, 0.004)
		-- Dişler uca doğru yatık: yavaş yükselir, birden iner; uca doğru büyür.
		local tooth = (share * 8) % 1
		local lick = flame * (0.35 + 0.65 * share) * tooth ^ 1.6
		local back = math.cos(turn)
		local z = wide * back + (if back > 0.4 then lick else 0)
		return Vector3.new(
			thick * math.sin(turn) * size,
			FROM + LONG * share + (if back > 0.4 then lick * 0.8 * size else 0),
			LONG * share * math.sin(bend) * 0.5 + z * size
		)
	end)
end

-- Hortumun hava halkası: bir turdan biraz uzun, yükselerek dolanan yassı kuşak; yarıçapı 1, uçları sivri.
-- tall: kuşağın yarı boyu, thick: yarı kalınlığı. Daha uzun ve ince kopyası arkadan taşıp kenar rengi olur.
function SoulMesh.CoilShape(tall: number, thick: number): Shape
	return weave(44, 4, false, function(share, turn)
		local angle = share * 7.5
		local size = math.min(math.max(math.sin(math.pi * share), 0.004) * 1.7, 1)
		local high = tall * size * math.cos(turn)
		-- Kuşak yukarı doğru dışa açılır.
		local radius = 1 + thick * size * math.sin(turn) + 0.07 * high
		return Vector3.new(math.sin(angle) * radius, high + 0.9 * (share - 0.5), math.cos(angle) * radius)
	end)
end

-- Hortumdan kopup açılan geniş yay: içte yarıçapı 0,3, dışta 1; boyu (y) 0'dan 1'e yükselir.
function SoulMesh.SweepShape(tall: number, thick: number): Shape
	return weave(36, 4, false, function(share, turn)
		local angle = share * 4.2
		local size = math.max(math.sin(math.pi * share ^ 0.8), 0.004) ^ 0.7
		local radius = 0.3 + 0.7 * share ^ 0.8 + thick * size * math.sin(turn)
		local high = share + 0.25 * math.sin(math.pi * share) + tall * size * math.cos(turn)
		return Vector3.new(math.sin(angle) * radius, high, math.cos(angle) * radius)
	end)
end

-- Hortumun koyu gövdesi: çapı ve boyu 1, dibi dar, ağzı içeri çukur.
function SoulMesh.FunnelShape(): Shape
	return weave(16, 20, false, function(share, turn)
		local y = math.min(share / 0.7, 1)
		local radius = 0.07 + 0.43 * y ^ 1.4
		if share > 0.7 then
			local inside = (share - 0.7) / 0.3
			radius *= math.max(1 - inside, 0.002)
			y = 1 - 0.45 * inside
		end
		return Vector3.new(math.sin(turn) * radius, y, math.cos(turn) * radius)
	end)
end

-- Toz bulutu: üst üste binen toplar; genişliği yaklaşık 2, tabanı y = 0 civarı.
function SoulMesh.PuffShape(): Shape
	local BALLS = {
		{ Vector3.new(0, 0.45, 0), 0.55 },
		{ Vector3.new(0.6, 0.3, 0.1), 0.4 },
		{ Vector3.new(-0.62, 0.32, -0.05), 0.42 },
		{ Vector3.new(0.25, 0.75, -0.1), 0.38 },
		{ Vector3.new(-0.3, 0.7, 0.12), 0.34 },
		{ Vector3.new(0.1, 0.3, 0.45), 0.36 },
	}
	local pieces = {}
	for _, ball in BALLS do
		local middle, radius = ball[1] :: Vector3, ball[2] :: number
		local piece = weave(7, 9, false, function(share, turn)
			local out = math.max(math.sin(math.pi * share), 0.004)
			return Vector3.new(math.sin(turn) * out, -math.cos(math.pi * share), math.cos(turn) * out) * radius
		end)
		piece.Offset += middle
		table.insert(pieces, piece)
	end
	return join(pieces)
end

-- Yerde içeri dolanan ince çizgi: dışta yarıçapı 1, içeride 0,4; +Y çevresinde artı yönde döndürülür.
function SoulMesh.SwirlShape(): Shape
	return weave(30, 4, false, function(share, turn)
		local angle = share * 1.9
		local wide = 0.017 * math.max(math.sin(math.pi * share), 0.01) ^ 0.8
		local radius = 1 - 0.6 * share + wide * math.cos(turn)
		return Vector3.new(math.sin(angle) * radius, -0.3 * wide * math.sin(turn), math.cos(angle) * radius)
	end)
end

-- Dallı şimşek: kökte kalın, uca doğru incelir; yan dalları da dallanır. Kök y = 0, uç y = 1; üç eksen aynı oranda büyütülür.
function SoulMesh.RayShape(seed: number, thick: number): Shape
	local SIDES = 4
	local random = Random.new(seed)
	local points, triangles = {}, {}
	local function branch(from: Vector3, way: Vector3, long: number, size: number, depth: number)
		local nodes = if depth == 0 then 13 elseif depth == 1 then 6 else 3
		local line, at, lean = { from }, from, way
		for _ = 1, nodes do
			-- Yönü her düğümde kırılır, sonra ana yönüne döner.
			local kink = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.3, 0.3), random:NextNumber(-1, 1))
			lean = (way + kink * 0.62).Unit
			at += lean * (long / nodes)
			table.insert(line, at)
		end
		local first = #points
		for k, spot in line do
			local wide = size * (1 - (k - 1) / nodes) ^ 0.8 + 0.0012
			for side = 0, SIDES - 1 do
				local angle = 2 * math.pi * side / SIDES
				table.insert(points, spot + Vector3.new(math.sin(angle) * wide, 0, math.cos(angle) * wide))
			end
		end
		for k = 0, nodes - 1 do
			for side = 0, SIDES - 1 do
				local a, b = first + k * SIDES + side + 1, first + k * SIDES + (side + 1) % SIDES + 1
				table.insert(triangles, { a, b, b + SIDES })
				table.insert(triangles, { a, b + SIDES, a + SIDES })
			end
		end
		if depth == 2 then
			return
		end
		local forks = if depth == 0 then 6 else 2
		for k = 1, forks do
			local node = if depth == 0 then 1 + k * 2 - random:NextInteger(0, 1) else k * 2
			local angle = random:NextNumber(0, 6.28)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(0.5, 0.95)
			local left = 1 - (node - 1) / nodes
			branch(
				line[node],
				(way + out).Unit,
				long * random:NextNumber(0.3, 0.5) * (0.4 + 0.6 * left),
				size * 0.6 * left ^ 0.8,
				depth + 1
			)
		end
	end
	branch(Vector3.zero, Vector3.yAxis, 1, thick, 0)
	return close(points, triangles)
end

-- Şimşek: kırık bir ana dal ve ondan ayrılıp sivrilen kollar. Dibi kökte, ucu +Y'de, boyu 1; X ve Z yana açılmadır (-0,5..0,5).
-- thick: ana dalın yarı kalınlığı. bowed: çizgi +Z'ye 1 birim yay gibi kabarır (iki elin arasını saran şimşek), kırıkları küçüktür. Aynı seed'in ince (öz) ve kalın (hâle) hâli üst üste oturur.
function SoulMesh.BoltShape(seed: number, thick: number, bowed: boolean?): Shape
	local NODES, SIDES = if bowed then 18 else 11, 5
	local small = if bowed then 0.42 else 1
	local random = Random.new(seed)
	local points, triangles = {}, {}
	local function tube(line: { Vector3 }, sizeAt: (number) -> number)
		local first = #points
		for k, at in line do
			local size = sizeAt((k - 1) / (#line - 1))
			for side = 0, SIDES - 1 do
				local angle = 2 * math.pi * side / SIDES
				table.insert(points, at + Vector3.new(math.sin(angle) * size, 0, math.cos(angle) * size))
			end
		end
		for k = 0, #line - 2 do
			for side = 0, SIDES - 1 do
				local a, b = first + k * SIDES + side + 1, first + k * SIDES + (side + 1) % SIDES + 1
				table.insert(triangles, { a, b, b + SIDES })
				table.insert(triangles, { a, b + SIDES, a + SIDES })
			end
		end
	end
	local main = {}
	local around = random:NextNumber(0, 6.28)
	for k = 0, NODES do
		local share = k / NODES
		-- Uçlarda sıfırlanan, boyu ve arası düzensiz kırıklar; düğümlerin çoğu öncekinin karşısına düşer.
		around += random:NextNumber(1.2, 4.4)
		local out = random:NextNumber(0.03, 0.36) * math.min(math.sin(math.pi * share) * 2, 1) * small
		local slip = if k == 0 or k == NODES then 0 else random:NextNumber(-0.036, 0.036) * small
		local bow = if bowed then math.sin(math.pi * share) ^ 0.7 else 0
		table.insert(main, Vector3.new(math.cos(around) * out, share + slip, math.sin(around) * out + bow))
	end
	tube(main, function(share)
		return thick * (0.35 + 0.65 * math.min(math.sin(math.pi * share) * 2.5, 1))
	end)
	for k = 1, 4 do
		local at = main[k * (if bowed then 4 else 2) + random:NextInteger(0, 1)]
		local angle = random:NextNumber(0, 6.28)
		local way = Vector3.new(math.cos(angle) * 0.4, random:NextNumber(0.1, 0.17), math.sin(angle) * 0.4)
			* (if bowed then 0.7 else 1)
		local line = { at }
		for step = 1, 4 do
			local kink = Vector3.new(random:NextNumber(-0.07, 0.07), 0, random:NextNumber(-0.07, 0.07))
			table.insert(line, at + way * (step / 4) + kink)
		end
		tube(line, function(share)
			return thick * 0.62 * (1 - share) + 0.0015
		end)
	end
	return close(points, triangles)
end

-- Modelden aktarılmış şekil: köşeler ve üçgenler metin olarak saklanır.
function SoulMesh.ModelShape(data: CrowNinjaShapes.Data): Shape
	local points, triangles = {}, {}
	local numbers = string.split(data.Points, ",")
	for k = 1, #numbers, 3 do
		table.insert(
			points,
			Vector3.new(tonumber(numbers[k]), tonumber(numbers[k + 1]), tonumber(numbers[k + 2])) / data.Unit
		)
	end
	local corners = string.split(data.Triangles, ",")
	for k = 1, #corners, 3 do
		table.insert(
			triangles,
			{ tonumber(corners[k]) or 1, tonumber(corners[k + 1]) or 1, tonumber(corners[k + 2]) or 1 }
		)
	end
	return close(points, triangles)
end

-- XZ düzleminde, çapı 1; dış kenarı keskin.
function SoulMesh.RingShape(): Shape
	return weave(56, 4, true, function(share, turn)
		local around = 2 * math.pi * share
		local radius = 0.465 + 0.035 * math.cos(turn)
		return Vector3.new(math.cos(around) * radius, 0.012 * math.sin(turn), math.sin(around) * radius)
	end)
end

-- Yerdeki sıvı: kenarı dalgalı, ortası hafif kabarık; çapı ~1.
function SoulMesh.PuddleShape(): Shape
	return weave(5, 40, false, function(share, turn)
		local edge = 0.42 + 0.05 * math.sin(turn * 3 + 0.6) + 0.035 * math.sin(turn * 5 + 2) + 0.02 * math.sin(turn * 9)
		local radius = edge * math.max(1 - share, 0.002)
		return Vector3.new(math.sin(turn) * radius, 0.05 * (1 - (1 - share) ^ 4), math.cos(turn) * radius)
	end)
end

local starved = false -- bir şekil bütün denemelerde kurulamadıysa sonrakiler uzun beklemez

-- Bekler: bellek geçici olarak dolu olabilir.
local function newMesh(): EditableMesh
	for _ = 1, if starved then 1 else MESH_TRIES do
		local mesh = AssetService:CreateEditableMesh()
		if mesh then
			return mesh
		end
		task.wait(MESH_WAIT)
	end
	starved = true
	error("EditableMesh belleği yetmedi")
end

-- Düzenlenebilir mesh'in sabit içeriği; olmazsa az bellekli sabit boyutlu kopyası.
local function settle(mesh: EditableMesh): Content
	local editable = Content.fromObject(mesh)
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(editable)
	end)
	if ok and result == Enum.CreateContentResult.Success then
		return content
	end
	return Content.fromObject(AssetService:CreateEditableMeshAsync(editable, { FixedSize = true }))
end

-- Bekler (açılışta ayrı thread'de çağrılır); kurulamazsa hata verir.
local function newTemplate(shape: Shape): Template
	local mesh = newMesh()
	local ok, result = pcall(function(): Content
		local ids = {}
		for k, point in shape.Points do
			ids[k] = mesh:AddVertex(point)
		end
		for _, triangle in shape.Triangles do
			mesh:AddTriangle(ids[triangle[1]], ids[triangle[2]], ids[triangle[3]])
		end
		return settle(mesh)
	end)
	mesh:Destroy()
	if not ok then
		error(result)
	end
	local part = AssetService:CreateMeshPartAsync(result, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Size = shape.Size
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return { Part = part, Offset = shape.Offset, Size = shape.Size }
end

-- Ortak havuz ---------------------------------------------------------------------------------------
type Look = { Shape: () -> Shape, Left: (() -> Shape)? }

local function wing(kind: string): Look
	return {
		Shape = function()
			return SoulMesh.WingShape(kind, 1)
		end,
		Left = function()
			return SoulMesh.WingShape(kind, -1)
		end,
	}
end

local function model(name: string): Look
	return {
		Shape = function()
			return SoulMesh.ModelShape(CrowNinjaShapes[name] or FlamePillarShapes[name])
		end,
	}
end

local function ray(seed: number, thick: number): Look
	return {
		Shape = function()
			return SoulMesh.RayShape(seed, thick)
		end,
	}
end

local function bolt(seed: number, thick: number, bowed: boolean?): Look
	return {
		Shape = function()
			return SoulMesh.BoltShape(seed, thick, bowed)
		end,
	}
end

local BOLT_CORE, BOLT_GLOW = 0.045, 0.13 -- genişliğe oranı
local BOW_CORE, BOW_GLOW = 0.02, 0.06
local RAY_CORE, RAY_GLOW = 0.013, 0.034 -- boyuna oranı

local LOOKS: { [Kind]: Look } = {
	WingDark = wing("WingDark"),
	WingMid = wing("WingMid"),
	WingLight = wing("WingLight"),
	WingGlow = wing("WingGlow"),
	Feather = { Shape = SoulMesh.FeatherShape },
	FeatherGlow = { Shape = SoulMesh.FeatherGlowShape },
	Crescent = {
		Shape = function()
			return SoulMesh.CrescentShape()
		end,
	},
	Edge = {
		Shape = function()
			return SoulMesh.CrescentShape(0.035)
		end,
	},
	Drop = { Shape = SoulMesh.DropShape },
	Ring = { Shape = SoulMesh.RingShape },
	Puddle = { Shape = SoulMesh.PuddleShape },
	Blaze = {
		Shape = function()
			return SoulMesh.BlazeShape(3, 28, 0.062)
		end,
	},
	Fire = {
		Shape = function()
			return SoulMesh.BlazeShape(11, 13, 0.13, 12, 5)
		end,
	},
	FlameArc = model("FlameArc"),
	DragonHead = model("DragonHead"),
	DragonBright = model("DragonBright"),
	DragonGlow = model("DragonGlow"),
	DragonJaw = model("DragonJaw"),
	DragonJawGlow = model("DragonJawGlow"),
	DragonBody = model("DragonBody"),
	DragonRidge = model("DragonRidge"),
	BoltA = bolt(4, BOLT_CORE),
	BoltAGlow = bolt(4, BOLT_GLOW),
	BoltB = bolt(17, BOLT_CORE),
	BoltBGlow = bolt(17, BOLT_GLOW),
	BoltC = bolt(31, BOLT_CORE),
	BoltCGlow = bolt(31, BOLT_GLOW),
	Bead = { Shape = SoulMesh.BeadShape },
	Slit = { Shape = SoulMesh.SlitShape },
	Coil = {
		Shape = function()
			return SoulMesh.CoilShape(0.5, 0.075)
		end,
	},
	CoilRim = {
		Shape = function()
			return SoulMesh.CoilShape(0.74, 0.045)
		end,
	},
	Sweep = {
		Shape = function()
			return SoulMesh.SweepShape(0.09, 0.022)
		end,
	},
	SweepRim = {
		Shape = function()
			return SoulMesh.SweepShape(0.135, 0.013)
		end,
	},
	Funnel = { Shape = SoulMesh.FunnelShape },
	Puff = { Shape = SoulMesh.PuffShape },
	StreamA = {
		Shape = function()
			return SoulMesh.StreamShape(4, 5, 0.026)
		end,
	},
	StreamAGlow = {
		Shape = function()
			return SoulMesh.StreamShape(4, 3, 0.085)
		end,
	},
	StreamB = {
		Shape = function()
			return SoulMesh.StreamShape(13, 5, 0.026)
		end,
	},
	StreamBGlow = {
		Shape = function()
			return SoulMesh.StreamShape(13, 3, 0.085)
		end,
	},
	Trail = {
		Shape = function()
			return SoulMesh.TrailShape(6, 4, 0.05)
		end,
	},
	TrailGlow = {
		Shape = function()
			return SoulMesh.TrailShape(6, 2, 0.2)
		end,
	},
	Tatter = { Shape = SoulMesh.TatterShape },
	Hose = { Shape = SoulMesh.HoseShape },
	Lick = { Shape = SoulMesh.LickShape },
	Crown = {
		Shape = function()
			return SoulMesh.CrownShape(5, 9, 0)
		end,
	},
	CrownInk = {
		Shape = function()
			return inkOf(SoulMesh.CrownShape(5, 9, 0.035))
		end,
	},
	Pyre = {
		Shape = function()
			return SoulMesh.PyreShape(0)
		end,
	},
	PyreInk = {
		Shape = function()
			return inkOf(SoulMesh.PyreShape(0.035))
		end,
	},
	BlazeArc = {
		Shape = function()
			return SoulMesh.BlazeArcShape(0.34, 0)
		end,
	},
	BlazeArcInk = {
		Shape = function()
			return inkOf(SoulMesh.BlazeArcShape(0.34, 0.02))
		end,
	},
	Wall = {
		Shape = function()
			return SoulMesh.WallShape(0)
		end,
	},
	WallInk = {
		Shape = function()
			return inkOf(SoulMesh.WallShape(0.04))
		end,
	},
	Blade = {
		Shape = function()
			return SoulMesh.BladeShape(0)
		end,
	},
	BladeInk = {
		Shape = function()
			return inkOf(SoulMesh.BladeShape(0.22))
		end,
	},
	Lash = {
		Shape = function()
			return SoulMesh.LashShape(0, 1, 0.35)
		end,
	},
	LashInk = {
		Shape = function()
			return inkOf(SoulMesh.LashShape(0.009, 1, 0.35))
		end,
	},
	LashGlow = {
		Shape = function()
			return SoulMesh.LashShape(0, 1.9, 0.07)
		end,
	},
	LashShine = { Shape = SoulMesh.LashShineShape },
	LashGrain = { Shape = SoulMesh.LashGrainShape },
	LashWisp = {
		Shape = function()
			return SoulMesh.LashWispShape(3, 10)
		end,
	},
	LashSpark = {
		Shape = function()
			return SoulMesh.LashSparkShape(5, 110)
		end,
	},
	LashGold = {
		Shape = function()
			return SoulMesh.LashSparkShape(8, 34)
		end,
	},
	Twinkle = { Shape = SoulMesh.TwinkleShape },
	Heart = { Shape = SoulMesh.HeartShape },
	KatanaCore = {
		Shape = function()
			return SoulMesh.KatanaShape(0.05, 0.12, 0)
		end,
	},
	KatanaGlow = {
		Shape = function()
			return SoulMesh.KatanaShape(0.1, 0.17, 0.2)
		end,
	},
	Swirl = { Shape = SoulMesh.SwirlShape },
	RayA = ray(5, RAY_CORE),
	RayAGlow = ray(5, RAY_GLOW),
	RayB = ray(12, RAY_CORE),
	RayBGlow = ray(12, RAY_GLOW),
	BowA = bolt(9, BOW_CORE, true),
	BowAGlow = bolt(9, BOW_GLOW, true),
	BowB = bolt(23, BOW_CORE, true),
	BowBGlow = bolt(23, BOW_GLOW, true),
	Crow = model("Crow"),
	Quill = model("Quill"),
	Flash = model("Flash"),
	Seal = model("Seal"),
	EyeOuter = model("EyeOuter"),
	EyeOuterDark = model("EyeOuterDark"),
	EyeArms = model("EyeArms"),
	EyeArmsDark = model("EyeArmsDark"),
	EyePupil = model("EyePupil"),
	EyePupilDark = model("EyePupilDark"),
	MistLow = model("MistLow"),
	MistHigh = model("MistHigh"),
}
local FALLBACK: { [Kind]: SoulVfxKit.Kind } = { Feather = "Spike", Drop = "Spike", Puddle = "Block", Crow = "Block" }

type Side = { Templates: { [Kind]: Template }, Free: { [Kind]: { BasePart } } }
local right: Side = { Templates = {}, Free = {} }
local left: Side = { Templates = {}, Free = {} }
local wanted: { [Kind]: number } = {}
local ready = false

-- Init'ten önce: kind'dan count parça daha (solu olanlardan her yana count).
function SoulMesh.Reserve(kind: Kind, count: number)
	wanted[kind] = (wanted[kind] or 0) + count
end

function SoulMesh.Take(kind: Kind, color: Color3, neon: boolean, isLeft: boolean?): Shot?
	local side = if isLeft then left else right
	if side.Templates[kind] then
		local part = table.remove(side.Free[kind])
		if part == nil then
			return nil
		end
		SoulVfxKit.Unpark(part)
		part.Color, part.Transparency = color, 0
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		return { Kind = kind, Part = part, Mesh = true, Left = isLeft == true }
	end
	local plain = FALLBACK[kind]
	local part = if plain then SoulVfxKit.Take(plain, color, neon) else nil
	return if part then { Kind = kind, Part = part, Mesh = false, Left = false } else nil
end

function SoulMesh.Give(shot: Shot?)
	if shot == nil then
		return
	elseif shot.Mesh then
		table.insert((if shot.Left then left else right).Free[shot.Kind], shot.Part)
		SoulVfxKit.Park(shot.Part)
	else
		SoulVfxKit.Give(FALLBACK[shot.Kind], shot.Part)
	end
end

function SoulMesh.GiveAll(list: { Shot })
	for _, shot in list do
		SoulMesh.Give(shot)
	end
	table.clear(list)
end

-- Şekli frame'in köküne oturtur; scale: birim şeklin eksen eksen katı.
function SoulMesh.Place(shot: Shot, frame: CFrame, scale: Vector3): CFrame
	local template = (if shot.Left then left else right).Templates[shot.Kind]
	if shot.Mesh and template then
		SoulVfxKit.Fit(shot.Part, template.Size * scale)
		return frame * CFrame.new(template.Offset * scale)
	end
	if shot.Kind == "Puddle" then
		SoulVfxKit.Fit(shot.Part, Vector3.new(scale.X * 0.7, 0.08, scale.Z * 0.7))
		return frame
	elseif shot.Kind == "Crow" then
		SoulVfxKit.Fit(shot.Part, Vector3.new(scale.X * 1.3, scale.Y * 0.05, scale.Z * 0.4))
		return frame
	end
	local size = Vector3.new(scale.X * 0.25, scale.Y, scale.Z * 0.25)
	SoulVfxKit.Fit(shot.Part, size)
	return SoulVfxKit.SpikeCFrame(frame.Position, frame.Rotation, size)
end

-- Dibi from'da, +Y'si along yönünde; yassı yüzü hint'e bakar.
function SoulMesh.Aim(from: Vector3, along: Vector3, hint: Vector3): CFrame
	local y = if along.Magnitude > 0.01 then along.Unit else Vector3.yAxis
	local flat = hint - y * hint:Dot(y)
	local z = if flat.Magnitude > 0.01 then flat.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(from, y:Cross(z), y, z)
end

local function build(side: Side, kind: Kind, shape: () -> Shape, parent: Instance, park: CFrame)
	local ok, result = pcall(function(): Template
		return newTemplate(shape())
	end)
	if not ok then
		warn(`[SoulMesh] {kind} kurulamadı, düz parça kullanılıyor: {result}`)
		return
	end
	local list = {} :: { BasePart }
	for _ = 1, wanted[kind] do
		local part = result.Part:Clone()
		part.Name = kind
		part.CFrame = park
		part.Parent = parent
		table.insert(list, part)
	end
	side.Free[kind] = list
	side.Templates[kind] = result
end

-- Mesh kurulumu bekler; o sırada açılış durmaz, gelen efektler düz parçayla çizilir. Aynı anda BUILDERS şekil kurulur.
function SoulMesh.Init(parent: Instance, park: CFrame)
	local jobs: { () -> () } = {}
	for kind in wanted do
		local look = LOOKS[kind]
		table.insert(jobs, function()
			build(right, kind, look.Shape, parent, park)
		end)
		local mirrored = look.Left
		if mirrored then
			table.insert(jobs, function()
				build(left, kind, mirrored, parent, park)
			end)
		end
	end
	local started, working = os.clock(), BUILDERS
	for _ = 1, BUILDERS do
		task.spawn(function()
			local job = table.remove(jobs)
			while job do
				job()
				job = table.remove(jobs)
			end
			working -= 1
			if working == 0 then
				ready = true
				parent:SetAttribute("SoulMeshSeconds", os.clock() - started) -- ölçüm: kurulum kaç sn sürdü
			end
		end)
	end
end

-- Şekiller kurulana kadar (en fazla timeout sn) bekler.
function SoulMesh.WaitReady(timeout: number)
	local deadline = os.clock() + timeout
	while not ready and os.clock() < deadline do
		task.wait()
	end
end

return SoulMesh
