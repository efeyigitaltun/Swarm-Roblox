--!strict
-- Soul davranış kancalarını (Behaviors.SoulDefinition) çalıştıran ortak katman. Run motoru (SwarmService) ve
-- antrenman alanı (TrainingService) birer tane kurar; böylece pasifler iki yerde aynı çalışır.
-- Tuttukları:
--   * Oyuncunun Soul durumu (State): run boyunca yaşayan serbest tablo, ctx.GetSoulState ile okunur. UserId ile
--     tutulur: run'dan çıkıp giren oyuncunun "run'da bir kez" hakkı yenilenmez.
--   * Süreli stat bonusları (ctx.BuffPlayer): süre dolunca kalkar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Content = require(ServerScriptService.Server.Core.Content)

export type Resolver = (player: Player) -> (string?, number)
-- bonuses nil: bonus kalktı.
export type BuffHandler = (player: Player, id: string, bonuses: Types.StatBonuses?) -> ()

type State = { [string]: any }
type Buff = { Bonuses: Types.StatBonuses, Until: number }

local EMPTY: Types.SoulPassive = {}
local SCENE_GRACE = 1 -- sn; sahne istemcide gecikmeyle biter, oyuncu kontrolü alana kadar da hasar almaz

local SoulRuntime = {}
SoulRuntime.__index = SoulRuntime

export type SoulRuntime = typeof(setmetatable(
	{} :: {
		Resolve: Resolver,
		OnBuff: BuffHandler,
		States: { [number]: State },
		Buffs: { [Player]: { [string]: Buff } },
	},
	SoulRuntime
))

function SoulRuntime.new(resolve: Resolver, onBuff: BuffHandler): SoulRuntime
	return setmetatable({ Resolve = resolve, OnBuff = onBuff, States = {}, Buffs = {} }, SoulRuntime)
end

-- Oyuncunun Soul davranışı ve pasif ayarı; Soul'u ya da davranış modülü yoksa nil.
local function definitionOf(self: SoulRuntime, player: Player): (Behaviors.SoulDefinition?, Types.SoulPassive)
	local soulId = self.Resolve(player)
	local definition = soulId and Content.Souls[soulId]
	if soulId and definition then
		return definition, Config.Souls[soulId].Passive or EMPTY
	end
	return nil, EMPTY
end

-- Sahneli ultinin hasar almazlık süresi.
function SoulRuntime.SceneProtection(sceneTime: number): number
	return sceneTime + SCENE_GRACE
end

-- Bekleme sürerken Q'ya bir kez daha basılabiliyor mu. Yetenek state.RecastUntil'i ilk basışta yazar, ikincide siler;
-- bekleme ilk basıştan sayılır.
function SoulRuntime.CanRecast(self: SoulRuntime, player: Player, slot: "Skill" | "Ultimate", now: number): boolean
	local state = self.States[player.UserId]
	return slot == "Skill" and state ~= nil and state.SoulId == self.Resolve(player) and now < (state.RecastUntil or 0)
end

-- Soul durumu. Source: bu Soul'un hasar kaynağı. Guard = true iken oyuncunun çevresinde koruma küresi görünür.
function SoulRuntime.State(self: SoulRuntime, player: Player): State
	local soulId = self.Resolve(player) or ""
	local state = self.States[player.UserId]
	if state == nil or state.SoulId ~= soulId then
		state = { SoulId = soulId }
		self.States[player.UserId] = state
	end
	-- Oyuncu çıkıp girdiyse Player nesnesi değişmiştir.
	if state.Source == nil or state.Source.Owner ~= player then
		state.Source = { Owner = player, SourceId = soulId } :: Types.DamageSource
	end
	return state
end

-- Vuruş ve hasar kancaları ----------------------------------------------------------------

-- Oyuncunun bu moba verdiği hasarın çarpanı.
function SoulRuntime.DamageDealt(
	self: SoulRuntime,
	player: Player,
	mob: Types.Mob,
	source: Types.DamageSource,
	ctx: Types.Context
): number
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.DamageDealt
	return if hook then hook(player, passive, ctx, mob, source) else 1
end

function SoulRuntime.CritDealt(self: SoulRuntime, player: Player, ctx: Types.Context): number
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.CritDealt
	return if hook then hook(player, passive, ctx) else 1
end

-- Oyuncunun aldığı hasarın çarpanı.
function SoulRuntime.DamageTaken(
	self: SoulRuntime,
	player: Player,
	source: Types.DamageSource,
	ctx: Types.Context
): number
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.DamageTaken
	return if hook then hook(player, passive, ctx, source) else 1
end

-- Kaçınma ihtimali: base oyuncunun statı.
function SoulRuntime.DodgeChance(self: SoulRuntime, player: Player, base: number, ctx: Types.Context): number
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.DodgeChance
	return if hook then hook(player, passive, ctx, base) else base
end

function SoulRuntime.OnDodge(self: SoulRuntime, player: Player, ctx: Types.Context)
	local definition, passive = definitionOf(self, player)
	if definition and definition.OnDodge then
		definition.OnDodge(player, passive, ctx)
	end
end

-- true: bu darbe tamamen engellendi.
function SoulRuntime.BlocksHit(
	self: SoulRuntime,
	player: Player,
	source: Types.DamageSource,
	ctx: Types.Context
): boolean
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.BlocksHit
	return hook ~= nil and hook(player, passive, ctx, source)
end

-- Öldürecek darbe: sayı dönerse oyuncu 1 canla kalır ve o kadar sn hasar almaz.
function SoulRuntime.SurvivesLethal(self: SoulRuntime, player: Player, ctx: Types.Context): number?
	local definition, passive = definitionOf(self, player)
	local hook = definition and definition.SurvivesLethal
	return if hook then hook(player, passive, ctx) else nil
end

function SoulRuntime.OnHit(
	self: SoulRuntime,
	player: Player,
	mob: Types.Mob,
	source: Types.DamageSource,
	ctx: Types.Context
)
	local definition, passive = definitionOf(self, player)
	if definition and definition.OnHit then
		definition.OnHit(player, passive, ctx, mob, source)
	end
end

-- Oyuncu hasar aldıktan sonra. Vuran mob hâlâ yaşıyorsa kancaya verilir.
function SoulRuntime.OnHurt(self: SoulRuntime, player: Player, source: Types.DamageSource, ctx: Types.Context)
	local definition, passive = definitionOf(self, player)
	if definition and definition.OnHurt then
		local mob = source.Mob
		local attacker = if mob and mob.Alive and mob.Uid == source.MobUid then mob else nil
		definition.OnHurt(player, passive, ctx, attacker)
	end
end

-- Oyuncu bir mobu öldürdü (mob henüz havuza dönmedi).
function SoulRuntime.OnKill(self: SoulRuntime, player: Player, mob: Types.Mob, ctx: Types.Context)
	local definition, passive = definitionOf(self, player)
	if definition and definition.OnKill then
		definition.OnKill(player, passive, ctx, mob)
	end
end

-- Tick ------------------------------------------------------------------------------------

-- passiveStep > 0 ise yarım saniyelik pasif de çalışır.
function SoulRuntime.Tick(
	self: SoulRuntime,
	player: Player,
	tier: number,
	ctx: Types.Context,
	dt: number,
	passiveStep: number
)
	local definition, passive = definitionOf(self, player)
	if definition == nil then
		return
	end
	if passiveStep > 0 and definition.Passive then
		definition.Passive(player, passive, tier, ctx, passiveStep)
	end
	if definition.Tick then
		definition.Tick(player, passive, ctx, dt)
	end
	local state = self:State(player)
	local guard = state.Guard == true
	if state.ShownGuard ~= guard then
		state.ShownGuard = guard
		player:SetAttribute("SoulGuard", if guard then true else nil) -- istemci: Util/SoulHud
	end
end

-- Süreli stat bonusları -------------------------------------------------------------------

-- Aynı id yeniden verilirse süre uzar; aynı bonus tablosuysa statlar yeniden hesaplanmaz.
function SoulRuntime.Buff(
	self: SoulRuntime,
	player: Player,
	id: string,
	bonuses: Types.StatBonuses,
	duration: number,
	now: number
)
	local buffs = self.Buffs[player]
	if buffs == nil then
		buffs = {}
		self.Buffs[player] = buffs
	end
	local current = buffs[id]
	buffs[id] = { Bonuses = bonuses, Until = now + duration }
	if current == nil or current.Bonuses ~= bonuses then
		self.OnBuff(player, id, bonuses)
	end
end

function SoulRuntime.StepBuffs(self: SoulRuntime, now: number)
	for player, buffs in self.Buffs do
		for id, buff in buffs do
			if now >= buff.Until then
				buffs[id] = nil
				self.OnBuff(player, id, nil)
			end
		end
	end
end

-- Temizlik --------------------------------------------------------------------------------

function SoulRuntime.ClearBuffs(self: SoulRuntime, player: Player)
	local buffs = self.Buffs[player]
	if buffs then
		self.Buffs[player] = nil
		for id in buffs do
			self.OnBuff(player, id, nil)
		end
	end
end

-- Oyuncunun Soul durumunu ve bonuslarını sıfırlar.
function SoulRuntime.Reset(self: SoulRuntime, player: Player)
	self:ClearBuffs(player)
	self.States[player.UserId] = nil
	player:SetAttribute("SoulGuard", nil)
end

return SoulRuntime
