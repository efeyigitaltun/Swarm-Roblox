--!strict
-- Mob durumları: donma, savunmasızlık (alınan hasar artışı) ve süreli hasar (yanma, zehir). Run motoru (SwarmService)
-- ve antrenman alanı (TrainingService) kullanır; içerik modülleri ctx.FreezeMob, ctx.WeakenMob ve ctx.BurnMob çağırır.
-- Kimin donmayacağına (boss) çağıran servis karar verir. now = run saati (ctx.Now()).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local TICK = 0.5 -- sn; süreli hasar bu aralıkla vurur
local EFFECT_RADIUS = 2.5 -- yanan mobun altındaki efektin yarıçapı (stud)

type Burn = {
	Mob: Types.Mob,
	Uid: number, -- mob tabloları havuzdan gelir: Uid değiştiyse bu artık başka bir mob
	Spec: Types.BurnSpec,
	Until: number,
	NextTick: number,
}

local MobStatus = {}
MobStatus.__index = MobStatus

-- Ticking: şu an süreli hasar vuruluyor (vuruş kancaları bu hasarda çalışmaz).
export type MobStatus = typeof(setmetatable({} :: { Burns: { Burn }, Ticking: boolean }, MobStatus))

function MobStatus.new(): MobStatus
	return setmetatable({ Burns = {}, Ticking = false }, MobStatus)
end

function MobStatus.Freeze(mob: Types.Mob, duration: number, now: number)
	mob.State.FrozenUntil = math.max(mob.State.FrozenUntil or 0, now + duration)
end

function MobStatus.IsFrozen(mob: Types.Mob, now: number): boolean
	return now < (mob.State.FrozenUntil or 0)
end

-- bonus: alınan hasara eklenen oran (0.4 = %40 fazla). Üst üste binmez, büyük olan kalır.
function MobStatus.Weaken(mob: Types.Mob, bonus: number, duration: number, now: number)
	local state = mob.State
	local active = now < (state.WeakUntil or 0)
	state.WeakBonus = if active then math.max(state.WeakBonus, bonus) else bonus
	state.WeakUntil = math.max(if active then state.WeakUntil else 0, now + duration)
end

-- Mobun aldığı hasarın çarpanı (1 = etki yok).
function MobStatus.DamageTaken(mob: Types.Mob, now: number): number
	local state = mob.State
	return if now < (state.WeakUntil or 0) then 1 + state.WeakBonus else 1
end

function MobStatus.IsBurning(mob: Types.Mob, kind: string): boolean
	local burns = mob.State.Burns
	return burns ~= nil and burns[kind] ~= nil
end

-- Süreli hasar başlatır. Aynı türden yanan mobda süre yenilenir, hasar üst üste binmez.
function MobStatus.Burn(self: MobStatus, mob: Types.Mob, spec: Types.BurnSpec, now: number)
	local byKind: { [string]: Burn } = mob.State.Burns
	if byKind == nil then
		byKind = {}
		mob.State.Burns = byKind
	end
	local current = byKind[spec.Kind]
	if current then
		current.Until = math.max(current.Until, now + spec.Duration)
		if spec.DamagePerSecond >= current.Spec.DamagePerSecond then
			current.Spec = spec
		end
		return
	end
	local burn: Burn = { Mob = mob, Uid = mob.Uid, Spec = spec, Until = now + spec.Duration, NextTick = now + TICK }
	byKind[spec.Kind] = burn
	table.insert(self.Burns, burn)
end

function MobStatus.Step(self: MobStatus, ctx: Types.Context)
	local burns = self.Burns
	local now = ctx.Now()
	-- Geriye doğru: vuruş sırasında listenin sonuna yeni yanma eklenebilir (yayılan alev).
	for i = #burns, 1, -1 do
		local burn = burns[i]
		local mob = burn.Mob
		local spec = burn.Spec
		local same = mob.Alive and mob.Uid == burn.Uid
		if same and now >= burn.NextTick then
			burn.NextTick += TICK
			if spec.EffectId then
				ctx.SpawnEffect({ EffectId = spec.EffectId, Position = mob.Position, Radius = EFFECT_RADIUS })
			end
			self.Ticking = true
			ctx.DealDamage(mob, spec.DamagePerSecond * TICK, spec.Source)
			self.Ticking = false
			same = mob.Alive and mob.Uid == burn.Uid
		end
		if not same or burn.NextTick > burn.Until + 1e-3 then
			burns[i] = burns[#burns]
			burns[#burns] = nil
			-- Durum bu arada temizlenmiş olabilir (oyuncunun yanına geçen mob).
			if same and mob.State.Burns then
				mob.State.Burns[spec.Kind] = nil
			end
		end
	end
end

function MobStatus.Clear(self: MobStatus)
	table.clear(self.Burns)
end

return MobStatus
