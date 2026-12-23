--!strict
-- Uzamsal ızgara (spatial hash): XZ düzlemini CellSize'lık karelere böler, her karede o karedeki
-- mobları tutar. Sorgular sadece ilgili karelere bakar; 150 mobu tek tek taramaz.
--
-- Her tick başında Rebuild ile baştan kurulur (150 mob için ucuz). Kare tabloları silinmez,
-- bir sonraki tick yeniden kullanılır; tick sırasında tablo yaratılmaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local SpatialGrid = {}
SpatialGrid.__index = SpatialGrid

-- Kare anahtarı: iki tam sayıyı tek sayıya paketler. ±2^20 kareye kadar çakışmasız.
local KEY_OFFSET = 1048576
local KEY_STRIDE = 2097152

type GridData = {
	CellSize: number,
	Cells: { [number]: { Types.Mob } },
	Counts: { [number]: number },
	UsedKeys: { number },
	UsedCount: number,
}

export type SpatialGrid = typeof(setmetatable({} :: GridData, SpatialGrid))

local function keyOf(cx: number, cz: number): number
	return (cx + KEY_OFFSET) * KEY_STRIDE + (cz + KEY_OFFSET)
end

function SpatialGrid.new(cellSize: number): SpatialGrid
	assert(cellSize > 0, "CellSize 0'dan büyük olmalı")
	return setmetatable({
		CellSize = cellSize,
		Cells = {},
		Counts = {},
		UsedKeys = {},
		UsedCount = 0,
	}, SpatialGrid)
end

function SpatialGrid.CellOf(self: SpatialGrid, position: Vector3): (number, number)
	local size = self.CellSize
	return math.floor(position.X / size), math.floor(position.Z / size)
end

-- Izgarayı canlı mob dizisinden baştan kurar.
function SpatialGrid.Rebuild(self: SpatialGrid, mobs: { Types.Mob }, count: number)
	local counts = self.Counts
	local used = self.UsedKeys
	for i = 1, self.UsedCount do
		counts[used[i]] = 0
	end
	local usedCount = 0
	local size = self.CellSize
	local cells = self.Cells
	for i = 1, count do
		local mob = mobs[i]
		if mob.State.Ally then
			continue -- oyuncunun yanındaki mob hedef alınmaz (Swarm/Allies)
		end
		local p = mob.Position
		local key = keyOf(math.floor(p.X / size), math.floor(p.Z / size))
		local n = counts[key]
		if n == nil or n == 0 then
			usedCount += 1
			used[usedCount] = key
			n = 0
			if cells[key] == nil then
				cells[key] = {}
			end
		end
		n += 1
		cells[key][n] = mob
		counts[key] = n
	end
	self.UsedCount = usedCount
end

-- Bir karedeki moblar ve sayısı (sayı 0 ise dizi boş veya eski veri içerir, okumayın).
function SpatialGrid.Cell(self: SpatialGrid, cx: number, cz: number): ({ Types.Mob }?, number)
	local key = keyOf(cx, cz)
	return self.Cells[key], self.Counts[key] or 0
end

-- Konuma XZ'de en yakın canlı mob (range içinde). Yoksa nil.
function SpatialGrid.FindNearest(self: SpatialGrid, position: Vector3, range: number): Types.Mob?
	local size = self.CellSize
	local cx, cz = math.floor(position.X / size), math.floor(position.Z / size)
	local maxRing = math.ceil(range / size)
	local best: Types.Mob? = nil
	local bestSq = range * range
	local px, pz = position.X, position.Z
	for ring = 0, maxRing do
		-- Bu halkanın en yakın noktası bile bulunandan uzaksa daha dışarı bakmaya gerek yok.
		local ringDistance = (ring - 1) * size
		if best and ringDistance > 0 and ringDistance * ringDistance > bestSq then
			break
		end
		for dx = -ring, ring do
			for dz = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring then
					local key = keyOf(cx + dx, cz + dz)
					local n = self.Counts[key]
					if n and n > 0 then
						local cell = self.Cells[key]
						for i = 1, n do
							local mob = cell[i]
							if mob.Alive then
								local ox, oz = mob.Position.X - px, mob.Position.Z - pz
								local d = ox * ox + oz * oz
								if d <= bestSq then
									best, bestSq = mob, d
								end
							end
						end
					end
				end
			end
		end
	end
	return best
end

-- XZ'de yarıçap içindeki canlı moblar `out`'a yazılır; sayı döner.
function SpatialGrid.QueryRadius(self: SpatialGrid, position: Vector3, radius: number, out: { Types.Mob }): number
	table.clear(out)
	local size = self.CellSize
	local minX, maxX = math.floor((position.X - radius) / size), math.floor((position.X + radius) / size)
	local minZ, maxZ = math.floor((position.Z - radius) / size), math.floor((position.Z + radius) / size)
	local radiusSq = radius * radius
	local px, pz = position.X, position.Z
	local count = 0
	for cx = minX, maxX do
		for cz = minZ, maxZ do
			local key = keyOf(cx, cz)
			local n = self.Counts[key]
			if n and n > 0 then
				local cell = self.Cells[key]
				for i = 1, n do
					local mob = cell[i]
					if mob.Alive then
						local ox, oz = mob.Position.X - px, mob.Position.Z - pz
						if ox * ox + oz * oz <= radiusSq then
							count += 1
							out[count] = mob
						end
					end
				end
			end
		end
	end
	return count
end

return SpatialGrid
