--!strict
-- Boss saldırı uyarıları (sadece görsel). Sunucu şekli, yönü, boyu ve süreyi bir kez gönderir;
-- istemci yere yarı saydam kırmızı bir alan çizer ve süre boyunca içini doldurur. Süre bitince
-- (vuruş anı) kaybolur. Parçalar Init'te havuza alınır; oyun sırasında Instance yaratılmaz.
--   Circle: boss çevresinde halka (Length = yarıçap)
--   Line:   boss'tan hedefe şerit (Length = boy, Width = genişlik); içi boss'tan uca doğru dolar
--   Cone:   boss'tan hedefe koni (Length = yarıçap, Width = açı); ince dilimlerden oluşur
local ProjectileProtocol = require(game:GetService("ReplicatedStorage").Shared.Net.ProjectileProtocol)
local ModelTemplate = require(script.Parent.ModelTemplate)

local PARK = CFrame.new(0, 5200, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır
local GROUND_OFFSET = 3 - 0.15 -- sunucudaki Y kök yüksekliği; uyarı yerin hemen üstünde
local THICKNESS = 0.2
local CONE_SLICES = 6
local BLOCK_POOL = 48
local DISC_POOL = 8
local COLOR = Color3.fromRGB(255, 40, 40)
local OUTLINE_TRANSPARENCY = 0.75
local FILL_TRANSPARENCY = 0.45

type Telegraph = {
	Shape: number,
	Origin: Vector3,
	Dirs: { Vector3 }, -- Line: 1 yön; Cone: dilim yönleri
	Length: number,
	Width: number, -- Line: genişlik; Cone: dilim genişliği (uçta)
	Start: number,
	Duration: number,
	Outline: { BasePart },
	Fill: { BasePart },
}

local TelegraphRenderer = {}

local freeBlocks: { BasePart } = {}
local freeDiscs: { BasePart } = {}
local active: { Telegraph } = {}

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
	local origin = Vector3.new(x, y - GROUND_OFFSET, z)
	local t: Telegraph = {
		Shape = shape,
		Origin = origin,
		Dirs = dirs,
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
			part.Size = Vector3.new(sliceWidth, THICKNESS, length)
			part.CFrame = CFrame.lookAlong(origin + d * (length / 2), d)
		end
	end
	table.insert(active, t)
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
				local len = t.Length * alpha
				local w = if t.Shape == ProjectileProtocol.SHAPE_CONE then t.Width * alpha else t.Width
				for k, d in t.Dirs do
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
