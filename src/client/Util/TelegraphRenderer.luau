--!strict
-- Boss saldırı uyarıları (sadece görsel). Sunucu şekli, yönü, boyu ve süreyi bir kez gönderir;
-- istemci yere yarı saydam kırmızı bir alan çizer ve süre boyunca içini doldurur. Süre bitince
-- (vuruş anı) kaybolur. Parçalar Init'te havuza alınır; oyun sırasında Instance yaratılmaz.
-- Zemin yüksekliği istemcide aşağı ışın atılarak bulunur (sunucudaki Y kökten ya da doğma
-- noktasından gelebilir; haritanın zemini her yerde aynı yükseklikte değildir). Şerit ve koni
-- dilimleri uçtaki zemine göre eğilir, böylece rampada ve basamakta zeminin altında kalmaz.
--   Circle: boss çevresinde halka (Length = yarıçap)
--   Line:   boss'tan hedefe şerit (Length = boy, Width = genişlik); içi boss'tan uca doğru dolar
--   Cone:   boss'tan hedefe koni (Length = yarıçap, Width = açı); ince dilimlerden oluşur
local Players = game:GetService("Players")

local ProjectileProtocol = require(game:GetService("ReplicatedStorage").Shared.Net.ProjectileProtocol)
local ModelTemplate = require(script.Parent.ModelTemplate)

local PARK = CFrame.new(0, 5200, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır
local ROOT_HEIGHT = 3 -- zemin bulunamazsa: sunucudaki Y'nin zeminden yüksekliği (oyuncu kökü)
local THICKNESS = 0.2
local LIFT = THICKNESS / 2 + 0.08 -- parçanın merkezi zeminin bu kadar üstünde (alt yüzü zeminde değil)
local RAY_UP = 4 -- ışın sunucudaki Y'nin bu kadar üstünden başlar (Y zemin ya da kök olabilir)
local RAY_DOWN = 40
local MAX_STEP = 6 -- uçtaki zemin merkezden bundan fazla farklıysa (duvar, uçurum) yok sayılır
local CIRCLE_PROBES = 8 -- halka başına yoklanan nokta (iç ve dış halka; en yüksek zemin seçilir)
local CONE_SLICES = 6
local BLOCK_POOL = 48
local DISC_POOL = 8
local COLOR = Color3.fromRGB(255, 40, 40)
local OUTLINE_TRANSPARENCY = 0.75
local FILL_TRANSPARENCY = 0.45

type Telegraph = {
	Shape: number,
	Origin: Vector3,
	Dirs: { Vector3 }, -- Line: 1 yön; Cone: dilim yönleri (zemine göre eğik, birim)
	Lengths: { number }, -- her dilimin eğik boyu
	Length: number,
	Width: number, -- Line: genişlik; Cone: dilim genişliği (uçta)
	Start: number,
	Duration: number,
	Outline: { BasePart },
	Fill: { BasePart },
}

local TelegraphRenderer = {}

-- Boss efektleri (Util/<Boss>VFX) çizilen uyarıları dinleyebilir: şekil, zemindeki merkez (şeritte başlangıç), boy,
-- süre, yatay yön ve genişlik.
export type Listener = (
	shape: number,
	origin: Vector3,
	length: number,
	duration: number,
	dir: Vector3,
	width: number
) -> ()
local listeners: { Listener } = {}

function TelegraphRenderer.AddListener(listener: Listener)
	table.insert(listeners, listener)
end

local freeBlocks: { BasePart } = {}
local freeDiscs: { BasePart } = {}
local active: { Telegraph } = {}
local folderRef: Instance? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true -- görünmez/çarpışmasız parçalar (mob alanı, efektler) zemin sayılmaz
rayParams.IgnoreWater = true

-- Uyarı başına bir kez: oyuncu karakterleri ve uyarı parçaları ışına takılmaz.
local function refreshFilter()
	local list: { Instance } = {}
	if folderRef then
		table.insert(list, folderRef)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

-- (x, z) noktasındaki zeminin Y'si; y sunucudaki yükseklik. Zemin yoksa nil.
local function groundAt(x: number, y: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, y + RAY_UP, z), Vector3.new(0, -(RAY_UP + RAY_DOWN), 0), rayParams)
	return if hit then hit.Position.Y else nil
end

local function makePart(shape: Enum.PartType, folder: Folder): BasePart
	local part = Instance.new("Part")
	part.Name = "Telegraph"
	part.Shape = shape
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Anchored = true
	part.CFrame = PARK
	ModelTemplate.QuietPart(part)
	part.Parent = folder
	return part
end

function TelegraphRenderer.Init(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "BossTelegraphs"
	for _ = 1, BLOCK_POOL do
		table.insert(freeBlocks, makePart(Enum.PartType.Block, folder))
	end
	for _ = 1, DISC_POOL do
		table.insert(freeDiscs, makePart(Enum.PartType.Cylinder, folder))
	end
	folder.Parent = parent
	folderRef = folder
end

local function take(list: { BasePart }, count: number, out: { BasePart }): boolean
	if #list < count then
		return false
	end
	for i = 1, count do
		out[i] = table.remove(list) :: BasePart
	end
	return true
end

local function release(t: Telegraph)
	local list = if t.Shape == ProjectileProtocol.SHAPE_CIRCLE then freeDiscs else freeBlocks
	for _, part in t.Outline do
		part.CFrame = PARK
		table.insert(list, part)
	end
	for _, part in t.Fill do
		part.CFrame = PARK
		table.insert(list, part)
	end
end

function TelegraphRenderer.Spawn(
	now: number,
	shape: number,
	x: number,
	y: number,
	z: number,
	dirX: number,
	dirZ: number,
	length: number,
	width: number,
	duration: number
)
	if duration <= 0 or length <= 0 then
		return
	end
	local dir = Vector3.new(dirX, 0, dirZ)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, 1)
	local dirs: { Vector3 } = {}
	local count = 1
	local sliceWidth = width
	if shape == ProjectileProtocol.SHAPE_CONE then
		count = CONE_SLICES
		local total = math.rad(math.clamp(width, 1, 360))
		local step = total / CONE_SLICES
		for k = 1, CONE_SLICES do
			local angle = -total / 2 + (k - 0.5) * step
			dirs[k] = CFrame.Angles(0, angle, 0):VectorToWorldSpace(dir)
		end
		sliceWidth = 2 * length * math.tan(step / 2)
	else
		dirs[1] = dir
	end
	local outline: { BasePart } = {}
	local fill: { BasePart } = {}
	local list = if shape == ProjectileProtocol.SHAPE_CIRCLE then freeDiscs else freeBlocks
	if not take(list, count, outline) then
		return -- havuz dolu: bu uyarı çizilmez
	end
	if not take(list, count, fill) then
		for _, part in outline do
			table.insert(list, part)
		end
		return
	end
	for _, part in outline do
		part.Transparency = OUTLINE_TRANSPARENCY
	end
	for _, part in fill do
		part.Transparency = FILL_TRANSPARENCY
	end
	refreshFilter()
	local centerGround = groundAt(x, y, z)
	local baseY = centerGround or (y - ROOT_HEIGHT)
	local lengths: { number } = {}
	if shape == ProjectileProtocol.SHAPE_CIRCLE then
		-- Halka düz kalır; kenardaki zemin biraz yüksekse (basamak) onun üstüne çıkar.
		for k = 1, CIRCLE_PROBES * 2 do
			local angle = (k / CIRCLE_PROBES) * math.pi * 2
			local r = if k > CIRCLE_PROBES then length * 0.95 else length * 0.6 -- iç ve dış halka
			local edge = groundAt(x + math.cos(angle) * r, y, z + math.sin(angle) * r)
			if edge and edge > baseY and edge - baseY <= MAX_STEP / 3 then
				baseY = edge
			end
		end
	else
		-- Dilimler uçtaki zemine doğru eğilir.
		for k, d in dirs do
			local endX, endZ = x + d.X * length, z + d.Z * length
			local endGround = groundAt(endX, baseY + ROOT_HEIGHT, endZ)
			local rise = if endGround and math.abs(endGround - baseY) <= MAX_STEP then endGround - baseY else 0
			local along = Vector3.new(d.X * length, rise, d.Z * length)
			dirs[k] = along.Unit
			lengths[k] = along.Magnitude
		end
	end
	local origin = Vector3.new(x, baseY + LIFT, z)
	local t: Telegraph = {
		Shape = shape,
		Origin = origin,
		Dirs = dirs,
		Lengths = lengths,
		Length = length,
		Width = sliceWidth,
		Start = now,
		Duration = duration,
		Outline = outline,
		Fill = fill,
	}
	-- Dış hat sabit: bir kez yerleşir.
	if shape == ProjectileProtocol.SHAPE_CIRCLE then
		local part = outline[1]
		part.Size = Vector3.new(THICKNESS, length * 2, length * 2)
		part.CFrame = CFrame.new(origin) * FLAT
	else
		for k, d in dirs do
			local part = outline[k]
			local len = lengths[k]
			part.Size = Vector3.new(sliceWidth, THICKNESS, len)
			part.CFrame = CFrame.lookAlong(origin + d * (len / 2), d)
		end
	end
	table.insert(active, t)
	for _, listener in listeners do
		listener(shape, origin, length, duration, dir, width)
	end
end

-- Her karede: içi süreyle dolar, süre bitince parçalar havuza döner.
function TelegraphRenderer.Render(now: number)
	local i = #active
	while i >= 1 do
		local t = active[i]
		local alpha = (now - t.Start) / t.Duration
		if alpha >= 1 then
			release(t)
			active[i] = active[#active]
			active[#active] = nil
		else
			alpha = math.max(alpha, 0.05)
			local raised = t.Origin + Vector3.new(0, 0.05, 0) -- dolgu dış hattın üstünde
			if t.Shape == ProjectileProtocol.SHAPE_CIRCLE then
				local d = t.Length * 2 * alpha
				local part = t.Fill[1]
				part.Size = Vector3.new(THICKNESS, d, d)
				part.CFrame = CFrame.new(raised) * FLAT
			else
				local w = if t.Shape == ProjectileProtocol.SHAPE_CONE then t.Width * alpha else t.Width
				for k, d in t.Dirs do
					local len = t.Lengths[k] * alpha
					local part = t.Fill[k]
					part.Size = Vector3.new(w, THICKNESS, len)
					part.CFrame = CFrame.lookAlong(raised + d * (len / 2), d)
				end
			end
		end
		i -= 1
	end
end

return TelegraphRenderer
