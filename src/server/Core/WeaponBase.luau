--!strict
-- Tüm silahların ortak gövdesi: bekleme süresi, seviye, yükseltme ve evrim burada.
-- Bir silah modülü sadece `Fire` yazar (bkz. src/server/Weapons/weapon_kunai.luau).
--
-- Kullanım (motor tarafı):
--   local weapon = WeaponBase.new("weapon_kunai", player, 1)
--   weapon:Tick(dt, ctx)          -- her sunucu tick'inde
--   weapon:Upgrade()              -- kart seçilince
--   if weapon:CanEvolve(passiveLevels) then weapon:Evolve() end
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local WeaponBase = {}
WeaponBase.__index = WeaponBase

type WeaponData = {
	Id: string,
	Level: number,
	Owner: Player,
	Cooldown: number,
	Source: Types.DamageSource,
	Definition: Definition,
}

export type Weapon = typeof(setmetatable({} :: WeaponData, WeaponBase))

-- Silah davranış modülünün döndürdüğü tanım.
export type Definition = {
	Id: string,
	-- Bekleme süresi dolunca çağrılır. Hedef bulunamadıysa false döndürün: bekleme sıfırlanmaz,
	-- silah bir sonraki tick'te tekrar dener.
	Fire: (weapon: Weapon, ctx: Types.Context, level: Types.WeaponLevel, stats: Types.Stats) -> boolean,
}

-- Silah davranış modüllerinin kayıt defteri: Id -> Definition. Content.luau doldurur.
local definitions: { [string]: Definition } = {}

function WeaponBase.define(definition: Definition): Definition
	return definition
end

function WeaponBase.register(definition: Definition)
	definitions[definition.Id] = definition
end

function WeaponBase.new(id: string, owner: Player, level: number?): Weapon
	local definition = definitions[id]
	assert(definition, `Silah davranışı kayıtlı değil: {id}`)
	assert(Config.Weapons[id], `Silah Config'i yok: {id}`)
	local self = setmetatable({
		Id = id,
		Level = level or 1,
		Owner = owner,
		Cooldown = 0,
		Source = { Owner = owner, SourceId = id },
		Definition = definition,
	}, WeaponBase)
	return self
end

function WeaponBase.GetConfig(self: Weapon): Types.WeaponConfig
	return Config.Weapons[self.Id]
end

function WeaponBase.GetLevelData(self: Weapon): Types.WeaponLevel
	return Config.Weapons[self.Id].Levels[self.Level]
end

function WeaponBase.Tick(self: Weapon, dt: number, ctx: Types.Context)
	self.Cooldown = math.max(self.Cooldown - dt, 0)
	if self.Cooldown > 0 then
		return
	end
	local level = self:GetLevelData()
	local stats = ctx.GetStats(self.Owner)
	if self.Definition.Fire(self, ctx, level, stats) then
		local attackSpeed = 1 + (stats.AttackSpeed or 0)
		self.Cooldown = level.Cooldown / math.max(attackSpeed, 0.1)
	end
end

function WeaponBase.IsMaxLevel(self: Weapon): boolean
	return self.Level >= Config.Weapons[self.Id].MaxLevel
end

function WeaponBase.Upgrade(self: Weapon)
	if not self:IsMaxLevel() then
		self.Level += 1
	end
end

-- passiveLevels: oyuncunun bu run'daki pasif kart seviyeleri (Id -> seviye).
function WeaponBase.CanEvolve(self: Weapon, passiveLevels: { [string]: number }): boolean
	local config = Config.Weapons[self.Id]
	if config.EvolvesInto == nil or config.EvolvesWith == nil then
		return false
	end
	return self:IsMaxLevel() and (passiveLevels[config.EvolvesWith] or 0) > 0
end

function WeaponBase.Evolve(self: Weapon)
	local into = Config.Weapons[self.Id].EvolvesInto
	assert(into, `{self.Id} evrimleşemez`)
	local definition = definitions[into]
	assert(definition, `Evrim silahının davranışı kayıtlı değil: {into}`)
	self.Id = into
	self.Level = 1
	self.Cooldown = 0
	self.Definition = definition
	self.Source = { Owner = self.Owner, SourceId = into }
end

return WeaponBase
