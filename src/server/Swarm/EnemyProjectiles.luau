--!strict
-- Mobların oyuncuya attığı mermiler (Cannon Demon'un topu gibi). Sunucuda düz çizgide ilerler, yarıçapı içine
-- giren İLK oyuncuya hasar verip biter; menzil dolunca da biter. Oyuncu mermileri ProjectileSystem'de.
-- Az sayıda olur (birkaç düzine): düz dizi, tablolar havuzdan, döngüde tablo yaratılmaz.
-- Kimlikleri ProjectileSystem'in sayacından alır ki istemcideki oyuncu mermileriyle çakışmasın.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Shot = {
	Id: number,
	X: number,
	Z: number,
	Y: number,
	DirX: number,
	DirZ: number,
	Speed: number,
	Remaining: number,
	Damage: number,
	HitRadius: number,
	Source: Types.DamageSource,
	Group: { [Player]: boolean }?, -- spec.HitGroup: aynı salvodaki mermiler bir oyuncuya bir kez vurur
}

type Data = {
	Active: { Shot },
	Free: { Shot },
	Capacity: number,
}

-- hit(player, damage, source): oyuncuya hasar; finish(id): istemcide görseli bitir.
export type HitFn = (player: Player, damage: number, source: Types.DamageSource) -> ()
export type EndFn = (id: number) -> ()

local EnemyProjectiles = {}
EnemyProjectiles.__index = EnemyProjectiles

export type EnemyProjectiles = typeof(setmetatable({} :: Data, EnemyProjectiles))

function EnemyProjectiles.new(capacity: number): EnemyProjectiles
	return setmetatable({ Active = {}, Free = {}, Capacity = capacity } :: Data, EnemyProjectiles)
end

-- Yer yoksa nil döner (mermi atılmaz).
function EnemyProjectiles.Spawn(
	self: EnemyProjectiles,
	id: number,
	spec: Types.EnemyProjectileSpec,
	source: Types.DamageSource
): Shot?
	if #self.Active >= self.Capacity then
		return nil
	end
	local flat = Vector3.new(spec.Direction.X, 0, spec.Direction.Z)
	if flat.Magnitude < 1e-4 then
		return nil
	end
	local dir = flat.Unit
	local shot = table.remove(self.Free)
		or {
			Id = 0,
			X = 0,
			Z = 0,
			Y = 0,
			DirX = 0,
			DirZ = 0,
			Speed = 0,
			Remaining = 0,
			Damage = 0,
			HitRadius = 0,
			Source = source,
		}
	local s = shot :: Shot
	s.Id, s.X, s.Y, s.Z = id, spec.Origin.X, spec.Origin.Y, spec.Origin.Z
	s.DirX, s.DirZ, s.Speed, s.Remaining = dir.X, dir.Z, spec.Speed, spec.Range
	s.Damage, s.HitRadius, s.Source = spec.Damage, spec.HitRadius, source
	s.Group = spec.HitGroup
	table.insert(self.Active, s)
	return s
end

-- players: run oyuncuları; positions: oyuncu -> kök konumu; playerRadius: gövde yarıçapı.
function EnemyProjectiles.Step(
	self: EnemyProjectiles,
	dt: number,
	players: { Player },
	positions: { [Player]: Vector3 },
	playerRadius: number,
	hit: HitFn,
	finish: EndFn
)
	local active = self.Active
	local i = #active
	while i >= 1 do
		local s = active[i]
		local travel = math.min(s.Speed * dt, s.Remaining)
		local x0, z0 = s.X, s.Z
		s.X += s.DirX * travel
		s.Z += s.DirZ * travel
		s.Remaining -= travel
		local done = s.Remaining <= 1e-3
		-- Yol boyunca (önceki konumdan yeni konuma) en yakın noktayla kontrol: hızlı topta da kaçırmaz.
		for _, player in players do
			local pos = positions[player]
			if pos then
				local mx, mz = pos.X - x0, pos.Z - z0
				local t = math.clamp(mx * s.DirX + mz * s.DirZ, 0, travel)
				local cx, cz = mx - s.DirX * t, mz - s.DirZ * t
				local limit = s.HitRadius + playerRadius
				local group = s.Group
				-- Salvonun başka mermisi bu oyuncuyu vurduysa bu mermi içinden geçer.
				if cx * cx + cz * cz <= limit * limit and not (group and group[player]) then
					if group then
						group[player] = true
					end
					hit(player, s.Damage, s.Source)
					done = true
					break
				end
			end
		end
		if done then
			finish(s.Id)
			active[i] = active[#active]
			active[#active] = nil
			table.insert(self.Free, s)
		end
		i -= 1
	end
end

-- Alandaki mermileri yok eder (oyuncunun kestiği mermiler).
function EnemyProjectiles.CutInRadius(self: EnemyProjectiles, position: Vector3, radius: number, finish: EndFn)
	local active = self.Active
	for i = #active, 1, -1 do
		local s = active[i]
		local dx, dz = s.X - position.X, s.Z - position.Z
		local reach = radius + s.HitRadius
		if dx * dx + dz * dz <= reach * reach then
			finish(s.Id)
			active[i] = active[#active]
			active[#active] = nil
			table.insert(self.Free, s)
		end
	end
end

function EnemyProjectiles.Clear(self: EnemyProjectiles)
	for _, s in self.Active do
		table.insert(self.Free, s)
	end
	table.clear(self.Active)
end

return EnemyProjectiles
