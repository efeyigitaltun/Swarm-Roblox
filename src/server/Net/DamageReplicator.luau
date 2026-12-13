--!strict
-- Sunucu -> istemci hasar sayıları. SwarmService DealDamage'de OnHit, tick sonunda Flush çağırır.
-- Oyuncu başına tick'te en fazla Config.DamageNumbers.MaxPerTick kayıt tutulur; dolunca gelen krit
-- kritik olmayan bir kaydın yerini alır, gerisi atılır (görsel, kaybolması sorun değil).
-- Kayıt tabloları oyuncu başına bir kez yaratılır ve yeniden kullanılır (sıcak döngüde tablo yok).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DamageProtocol = require(ReplicatedStorage.Shared.Net.DamageProtocol)
local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local SETTINGS = Config.DamageNumbers
local MAX_PER_TICK = SETTINGS.MaxPerTick
local FLAG_CRIT = DamageProtocol.FLAG_CRIT
local FLAG_TEAMMATE = DamageProtocol.FLAG_TEAMMATE

type Batch = {
	Entries: { DamageProtocol.Entry },
	Count: number,
}

local DamageReplicator = {}

local batches: { [Player]: Batch } = {}
local merged: { DamageProtocol.Entry } = {} -- ShowTeammates için gönderim tamponu

local function newEntry(): DamageProtocol.Entry
	return { TypeIndex = 0, X = 0, Y = 0, Z = 0, Damage = 0, Flags = 0 }
end

local function batchOf(player: Player): Batch
	local batch = batches[player]
	if batch == nil then
		local entries = table.create(MAX_PER_TICK)
		for i = 1, MAX_PER_TICK do
			entries[i] = newEntry()
		end
		batch = { Entries = entries, Count = 0 }
		batches[player] = batch
	end
	return batch
end

function DamageReplicator.OnHit(player: Player, mob: Types.Mob, damage: number, crit: boolean)
	if not SETTINGS.Enabled or MAX_PER_TICK == 0 or damage <= 0 then
		return
	end
	local batch = batchOf(player)
	local entry: DamageProtocol.Entry? = nil
	if batch.Count < MAX_PER_TICK then
		batch.Count += 1
		entry = batch.Entries[batch.Count]
	elseif crit then
		for i = 1, batch.Count do
			local candidate = batch.Entries[i]
			if candidate.Flags == 0 then
				entry = candidate
				break
			end
		end
	end
	if entry == nil then
		return
	end
	local p = mob.Position
	entry.TypeIndex = MobProtocol.TypeIndexOf[mob.TypeId] or 0
	entry.X, entry.Y, entry.Z = p.X, p.Y, p.Z
	entry.Damage = damage
	entry.Flags = if crit then FLAG_CRIT else 0
end

-- Tick sonunda çağrılır.
function DamageReplicator.Flush()
	if SETTINGS.ShowTeammates then
		local total = 0
		for _, batch in batches do
			total += batch.Count
		end
		if total == 0 then
			return
		end
		for _, recipient in Players:GetPlayers() do
			local count = 0
			for owner, batch in batches do
				local teammate = if owner == recipient then 0 else FLAG_TEAMMATE
				for i = 1, batch.Count do
					local source = batch.Entries[i]
					count += 1
					local entry = merged[count]
					if entry == nil then
						entry = newEntry()
						merged[count] = entry
					end
					entry.TypeIndex, entry.X, entry.Y, entry.Z = source.TypeIndex, source.X, source.Y, source.Z
					entry.Damage = source.Damage
					entry.Flags = bit32.bor(source.Flags, teammate)
				end
			end
			local packet = DamageProtocol.Encode(merged, count)
			Remotes.DamageNumbers:FireClient(recipient, packet)
		end
	else
		for player, batch in batches do
			if batch.Count > 0 then
				local packet = DamageProtocol.Encode(batch.Entries, batch.Count)
				Remotes.DamageNumbers:FireClient(player, packet)
			end
		end
	end
	for _, batch in batches do
		batch.Count = 0
	end
end

Players.PlayerRemoving:Connect(function(player)
	batches[player] = nil
end)

return DamageReplicator
