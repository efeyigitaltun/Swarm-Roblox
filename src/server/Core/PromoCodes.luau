--!strict
-- Ödül kodu kuralları (saf hesap, servis yok): oyuncunun yazdığını düzeltme ve Creator Hub'daki JSON
-- kaydını okuma. Kayıt elle yazıldığı için her alan kontrol edilir; hatalı kod çalışmaz ve nedeni döner.
--   { "KOD": { "RollTickets": 2, "Gold": 500, "Chests": { "chest_rare": 1 }, "StartsAt": "2027-01-01", "EndsAt": "2027-01-14" } }
-- Tarihler UTC ve isteğe bağlı; EndsAt günü dahildir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local SECONDS_PER_DAY = 86400
local FIELDS = { Gold = true, RollTickets = true, Chests = true, StartsAt = true, EndsAt = true }

export type PromoCode = {
	Reward: Types.DailyReward,
	StartsAt: number?, -- os.time
	EndsAt: number?, -- os.time; bu andan itibaren geçersiz
}

local PromoCodes = {}

-- Büyük harf, boşluksuz. Harf ve rakam dışında bir şey varsa ya da boy uygun değilse nil.
function PromoCodes.Normalize(input: unknown): string?
	if type(input) ~= "string" or #input > Config.Community.MaxCodeLength * 2 then
		return nil
	end
	local code = string.upper((string.gsub(input, "%s", "")))
	if #code > Config.Community.MaxCodeLength or string.match(code, "^[A-Z0-9]+$") == nil then
		return nil
	end
	return code
end

local function parseDay(value: unknown): number?
	if type(value) ~= "string" then
		return nil
	end
	local year, month, day = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if year == nil then
		return nil
	end
	-- Var olmayan tarih (13. ay gibi) hata verir.
	local ok, seconds = pcall(function(): number
		return DateTime.fromUniversalTime(tonumber(year), tonumber(month), tonumber(day)).UnixTimestamp
	end)
	return if ok then seconds else nil
end

local function isCount(value: unknown, max: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= 1 and value <= max
end

-- Kaydın bir satırı -> kod ya da nil + hata metni (konsol için).
function PromoCodes.Parse(entry: unknown): (PromoCode?, string?)
	if type(entry) ~= "table" then
		return nil, "ödül tablosu değil"
	end
	local raw = entry :: { [any]: any }
	for field in raw do
		if not FIELDS[field] then
			return nil, `bilinmeyen alan "{field}"`
		end
	end
	local limits = Config.Community.MaxCodeReward
	local reward: Types.DailyReward = {}
	if raw.Gold ~= nil then
		if not isCount(raw.Gold, limits.Gold) then
			return nil, `Gold 1..{limits.Gold} olmalı`
		end
		reward.Gold = raw.Gold
	end
	if raw.RollTickets ~= nil then
		if not isCount(raw.RollTickets, limits.RollTickets) then
			return nil, `RollTickets 1..{limits.RollTickets} olmalı`
		end
		reward.RollTickets = raw.RollTickets
	end
	if raw.Chests ~= nil then
		if type(raw.Chests) ~= "table" then
			return nil, "Chests tablo olmalı"
		end
		local chests: { [string]: number } = {}
		local total = 0
		for id, count in raw.Chests :: { [any]: any } do
			if Config.Chests.Types[id] == nil or not isCount(count, limits.Chests) then
				return nil, `Chests: bilinmeyen sandık ya da yanlış adet "{id}"`
			end
			chests[id] = count
			total += count
		end
		if total > limits.Chests then
			return nil, `Chests toplamı en fazla {limits.Chests} olmalı`
		end
		reward.Chests = if total > 0 then chests else nil
	end
	if next(reward :: any) == nil then
		return nil, "ödül yok"
	end
	local startsAt, lastDay = parseDay(raw.StartsAt), parseDay(raw.EndsAt)
	if (raw.StartsAt ~= nil and startsAt == nil) or (raw.EndsAt ~= nil and lastDay == nil) then
		return nil, "tarih YYYY-AA-GG biçiminde olmalı"
	end
	return {
		Reward = reward,
		StartsAt = startsAt,
		EndsAt = if lastDay then lastDay + SECONDS_PER_DAY else nil,
	},
		nil
end

return PromoCodes
