--!strict
-- Mob, boss ve Soul davranış modüllerinin tanım tipleri ve yardımcıları.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type MobDefinition = {
	Id: string,
	-- Her sunucu tick'inde (15 Hz) her canlı mob için çağrılır. `state` mob başına kalıcı tablodur
	-- (ilk çağrıda boş gelir); döngüde yeni tablo yaratmayın, state'e yazın.
	-- Konum değişikliği mob.Position'a yazılır; uzamsal ızgara güncellemesini motor yapar.
	Tick: (mob: Types.Mob, state: { [string]: any }, config: Types.MobConfig, ctx: Types.Context, dt: number) -> (),
}

export type BossAttackFn = (
	boss: Types.Mob,
	attack: Types.BossAttack,
	target: Player,
	ctx: Types.Context,
	source: Types.DamageSource
) -> ()

export type BossDefinition = {
	Id: string,
	-- Config'teki her Attacks[i].Id için bir fonksiyon. Telegraph süresini motor bekler,
	-- fonksiyon hasar anında çağrılır.
	Attacks: { [string]: BossAttackFn },
	-- İsteğe bağlı: uyarı başlarken çağrılır (yön boss.State.AimDir'de kilitli). Varsa motorun varsayılan
	-- uyarısı çizilmez; saldırı kendi uyarılarını çizer ve hedef noktalarını boss.State'e yazar.
	Prepare: { [string]: (boss: Types.Mob, attack: Types.BossAttack, target: Player, ctx: Types.Context) -> () }?,
}

-- Oyuncu tuşa basınca motor çağırır. tier: oyuncunun bu Soul'daki Tier'ı. false dönerse yetenek harcanmaz
-- (bekleme başlamaz); ikinci değer oyuncuya gösterilecek "UI.Notice.*" anahtarıdır.
export type SoulAbilityFn = (
	owner: Player,
	ability: Types.SoulAbility,
	tier: number,
	ctx: Types.Context,
	source: Types.DamageSource
) -> (boolean, string?)

export type SoulDefinition = {
	Id: string,
	-- Config'te Skill / Ultimate varsa burada da olmalı; Config'te Passive varsa pasif kancalarından en az biri olmalı
	-- (Content açılışta kontrol eder). Oyuncu başına durum ctx.GetSoulState(owner) tablosuna yazılır.
	Skill: SoulAbilityFn?,
	Ultimate: SoulAbilityFn?,

	-- Pasif kancaları (hepsi isteğe bağlı) -----------------------------------------------
	-- Yarım saniyede bir; dt o aralıktır.
	Passive: ((owner: Player, passive: Types.SoulPassive, tier: number, ctx: Types.Context, dt: number) -> ())?,
	-- Her sunucu tick'inde (15 Hz).
	Tick: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context, dt: number) -> ())?,
	-- Verilen / alınan hasarın çarpanı.
	DamageDealt: ((
		owner: Player,
		passive: Types.SoulPassive,
		ctx: Types.Context,
		mob: Types.Mob,
		source: Types.DamageSource
	) -> number)?,
	DamageTaken: ((
		owner: Player,
		passive: Types.SoulPassive,
		ctx: Types.Context,
		source: Types.DamageSource
	) -> number)?,
	-- Kritik vuruş hasarının ek çarpanı.
	CritDealt: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context) -> number)?,
	-- Kaçınma ihtimali; base statlardan gelen (tavanlı) değerdir. OnDodge: kaçınma tetiklendi.
	DodgeChance: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context, base: number) -> number)?,
	OnDodge: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context) -> ())?,
	-- true: gelen darbe tamamen engellenir.
	BlocksHit: ((
		owner: Player,
		passive: Types.SoulPassive,
		ctx: Types.Context,
		source: Types.DamageSource
	) -> boolean)?,
	-- Öldürecek darbede: sayı dönerse oyuncu 1 canla kalır ve o kadar sn hasar almaz; nil: ölür.
	SurvivesLethal: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context) -> number?)?,
	-- Oyuncunun vuruşu bir moba işledi (silah ya da yetenek; süreli hasar sayılmaz). Mob hâlâ yaşıyor. Başka moblara
	-- burada hasar vermeyin: duruma yazıp Tick'te verin.
	OnHit: ((
		owner: Player,
		passive: Types.SoulPassive,
		ctx: Types.Context,
		mob: Types.Mob,
		source: Types.DamageSource
	) -> ())?,
	-- Hasar alındı; attacker: vuran mob (belli değilse ya da öldüyse nil).
	OnHurt: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context, attacker: Types.Mob?) -> ())?,
	-- Oyuncu bir mobu öldürdü. Başka moblara burada hasar vermeyin (iç içe ölüm): duruma yazıp Tick'te verin.
	OnKill: ((owner: Player, passive: Types.SoulPassive, ctx: Types.Context, mob: Types.Mob) -> ())?,
}

local Behaviors = {}

function Behaviors.mob(definition: MobDefinition): MobDefinition
	return definition
end

function Behaviors.boss(definition: BossDefinition): BossDefinition
	return definition
end

function Behaviors.soul(definition: SoulDefinition): SoulDefinition
	return definition
end

return Behaviors
