--!strict
-- Soul'ların yerde süren hasar alanları (alev izi, yanan zemin, hortum). Alanlar Soul durumunda (ctx.GetSoulState)
-- tutulur; davranış modülü Add ile ekler, her tick Step çağırır. Üst üste binen alanlarda düşman sadece en güçlüsünden
-- hasar alır, yani sık bırakılan iz parçaları hasarı katlamaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local TICK = 0.5 -- sn; hasar aralığı
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar

export type Zone = {
	From: Vector3,
	To: Vector3, -- daire için From ile aynı
	Radius: number, -- daire yarıçapı ya da çizginin yarım genişliği
	DamagePerSecond: number,
	Until: number, -- run saati
	EffectId: string,
	Rings: number, -- çizgi boyunca kaç halka çizilir
}

type State = { [string]: any }

local SoulZones = {}

local hits: { Types.Mob } = {}
local damageOf: { [Types.Mob]: number } = {}

function SoulZones.Add(state: State, zone: Zone, now: number)
	local zones: { Zone } = state.Zones
	if zones == nil then
		zones = {}
		state.Zones = zones
	end
	if #zones == 0 then
		state.ZoneTick = now + TICK
		state.ZoneEffect = now
	end
	table.insert(zones, zone)
end

function SoulZones.Step(state: State, ctx: Types.Context)
	local zones: { Zone }? = state.Zones
	if zones == nil or #zones == 0 then
		return
	end
	local now = ctx.Now()
	if now >= state.ZoneEffect then
		state.ZoneEffect = now + EFFECT_EVERY
		for _, zone in zones do
			for i = 1, zone.Rings do
				local position = zone.From:Lerp(zone.To, (i - 0.5) / zone.Rings)
				ctx.SpawnEffect({ EffectId = zone.EffectId, Position = position, Radius = zone.Radius })
			end
		end
	end
	if now >= state.ZoneTick then
		state.ZoneTick += TICK
		table.clear(damageOf)
		for _, zone in zones do
			for i = 1, Targeting.InLine(ctx, zone.From, zone.To, zone.Radius, hits) do
				damageOf[hits[i]] = math.max(damageOf[hits[i]] or 0, zone.DamagePerSecond)
			end
		end
		for mob, perSecond in damageOf do
			ctx.DealDamage(mob, perSecond * TICK, state.Source)
		end
	end
	for i = #zones, 1, -1 do
		if now > zones[i].Until + 1e-3 then
			table.remove(zones, i)
		end
	end
end

return SoulZones
