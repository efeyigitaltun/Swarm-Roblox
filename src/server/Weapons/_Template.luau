--!strict
-- ŞABLON: silah davranışı. Kopyalayın, adını silahın ID'si yapın (weapon_xxx.luau).
-- Kurallar: hasar sunucuda hesaplanır, Instance yaratılmaz (mermiler havuzdan),
-- denge sayıları Config'ten okunur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local WEAPON_ID = "weapon_template"

local Weapon = {}
Weapon.__index = Weapon

export type WeaponObject = typeof(setmetatable(
	{} :: { Id: string, Level: number, Owner: Player, Cooldown: number },
	Weapon
))

function Weapon.new(owner: Player, level: number): WeaponObject
	local self = setmetatable({ Id = WEAPON_ID, Level = level, Owner = owner, Cooldown = 0 }, Weapon)
	return self
end

function Weapon.GetLevelData(self: WeaponObject): Types.WeaponLevel
	local data = Config.Weapons[self.Id]
	assert(data, `Config bulunamadı: {self.Id}`)
	return data.Levels[self.Level]
end

function Weapon.Tick(self: WeaponObject, dt: number)
	self.Cooldown -= dt
	if self.Cooldown > 0 then
		return
	end
	local levelData = self:GetLevelData()
	self.Cooldown = levelData.Cooldown
	-- TODO (F1-6): hasar ve mermi API'si ile hedef bul ve hasar ver.
end

function Weapon.Upgrade(self: WeaponObject)
	local data = Config.Weapons[self.Id]
	if self.Level < data.MaxLevel then
		self.Level += 1
	end
end

function Weapon.Evolve(self: WeaponObject)
	local data = Config.Weapons[self.Id]
	if data.EvolvesInto and self.Level >= data.MaxLevel then
		self.Id = data.EvolvesInto
		self.Level = 1
	end
end

return Weapon
