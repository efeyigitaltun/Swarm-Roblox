--!strict
-- Tüm silahların ortak gövdesi: bekleme süresi, seviye, yükseltme ve evrim burada.
-- Bir silah modülü sadece `Fire` yazar (bkz. src/server/Weapons/weapon_kunai.luau).
--
-- Kullanım (motor tarafı):
--   local weapon = WeaponBase.new("weapon_kunai", player, 1)
--   weapon:Tick(dt, ctx)          -- her sunucu tick'inde
--   weapon:Upgrade()              -- kart seçilince
--   if weapon:CanEvolve() then weapon:Evolve() end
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
	-- İsteğe bağlı: atışa Config/Visuals ArrowChargeTime kala her tick çağrılır (sadece görsel şarj).
	Charge: ((weapon: Weapon, ctx: Types.Context, level: Types.WeaponLevel, stats: Types.Stats) -> ())?,
}

-- Silah davranış modüllerinin kayıt defteri: Id -> Definition. Content.luau doldurur.
local definitions: { [string]: Definition } = {}

function WeaponBase.define(definition: Definition): Definition
	return definition
end

function WeaponBase.register(definition: Definition)
	definitions[definition.Id] = definition
end

-- Silah sesleri: silah -> an -> sıradaki ses numarası (birden çok ses sırayla çalar) ve son çalma anı.
local soundTurns: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local soundTimes: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Silahın bu andaki sesini çalar (Config/Sounds WeaponSounds; tanımlı değilse hiçbir şey yapmaz).
function WeaponBase.Sound(self: Weapon, ctx: Types.Context, event: string)
	local events = Config.Sounds.WeaponSounds[self.Id]
	local names = events and events[event]
	if names == nil or #names == 0 then
		return
	end
	local times = soundTimes[self]
	if times == nil then
		times = {}
		soundTimes[self] = times
	end
	local now = ctx.Now()
	local gaps = Config.Sounds.WeaponSoundGaps[self.Id]
	if now - (times[event] or -math.huge) < (gaps and gaps[event] or Config.Sounds.WeaponSoundGap) then
		return
	end
	times[event] = now
	local turns = soundTurns[self]
	if turns == nil then
		turns = {}
		soundTurns[self] = turns
	end
	local turn = (turns[event] or 0) % #names + 1
	turns[event] = turn
	ctx.PlaySound(self.Owner, names[turn])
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
	local before = self.Cooldown
	self.Cooldown = math.max(before - dt, 0)
	-- Bekleme süresiyle ateşleyen silahın Charge sesi atıştan ChargeLead sn önce (kendi zamanlayıcısını
	-- tutan silahlar bunu kendileri yapar).
	local lead = Config.Sounds.ChargeLead
	if before > lead and self.Cooldown <= lead then
		self:Sound(ctx, "Charge")
	end
	if self.Cooldown > 0 then
		local charge = self.Definition.Charge
		if charge and self.Cooldown <= Config.Visuals.ArrowChargeTime then
			charge(self, ctx, self:GetLevelData(), ctx.GetStats(self.Owner))
		end
		return
	end
	local level = self:GetLevelData()
	local stats = ctx.GetStats(self.Owner)
	if self.Definition.Fire(self, ctx, level, stats) then
		local attackSpeed = 1 + (stats.AttackSpeed or 0)
		self.Cooldown = level.Cooldown / math.max(attackSpeed, 0.1)
		if self.Cooldown <= Config.Sounds.ChargeLead then
			self:Sound(ctx, "Charge") -- bekleme ChargeLead'den kısa: sıradaki atışın sesi hemen başlar
		end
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

-- Evrim şartsızdır: evrimi olan silah son seviyesine (MaxLevel) gelince evrimleşebilir.
function WeaponBase.CanEvolve(self: Weapon): boolean
	return Config.Weapons[self.Id].EvolvesInto ~= nil and self:IsMaxLevel()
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
