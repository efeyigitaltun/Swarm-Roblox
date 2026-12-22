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
	-- Config'te karşılığı olan her alan burada da olmalı (Content açılışta kontrol eder).
	-- Passive yarım saniyede bir çağrılır, dt o aralıktır.
	Passive: ((owner: Player, passive: Types.SoulPassive, tier: number, ctx: Types.Context, dt: number) -> ())?,
	Skill: SoulAbilityFn?,
	Ultimate: SoulAbilityFn?,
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
