--!strict
-- AnalyticsService olaylarının tek kaynağı (iş planı F2-10). Olay adları, funnel adımları ve alan
-- biçimleri burada; servisler sadece bu fonksiyonları çağırır. AnalyticsService:Log* sunucuda ve
-- yayınlanmış place'te kayıt olur; Studio'da çağrılar boşa gider, bu yüzden son olaylar test için
-- Recent listesinde de tutulur (SwarmDebug "analytics").
--
-- Plan (Creator Hub > Analytics):
--   Onboarding funnel (tek sefer, profildeki OnboardingStep ile tekrar gönderilmez):
--     1 Player Joined, 2 First Run Started, 3 First Boss Seen, 4 First Run Ended
--   Funnel "Run" (her run; oturum = run kimliği): 1 Run Started, 2 Mid Boss, 3 Main Boss, 4 Victory
--   Custom "RunEnded" (değer = run süresi sn), "PlayerDied" (değer = run süresi sn)
--   Economy "Gold" Source / Gameplay, sku "RunReward" (run sonu altını, bitiş bakiyesiyle)
--   Economy "Gold" Sink / Gameplay, sku "SoulRoll" (altınla roll)
--   Custom "SoulRoll" (değer = roll adedi; alanlar banner, ödeme, en iyi nadirlik)
--   Custom "ChestsEarned" (değer = run sonu kazanılan chest; alanlar sonuç, mod)
--   Custom "ChestsOpened" (değer = açılan chest; alan otomatik satılan adet)
--   Economy "Gold" Source / Gameplay, sku "ItemSold" (elle ya da otomatik altına çevirme)
--   Economy "Gold" Sink / Gameplay, sku "EquipmentUpgrade" ve "WeaponUpgrade"
--   Economy "Gold" Source / Gameplay, sku "DailyLogin" ve "DailyQuest"; Custom "DailyLogin" (değer = seri),
--   Economy "Gold" / "RollTickets" Source / Gameplay, sku "PromoCode" ve "GroupReward"; Custom "PromoCode"
--   (alan "Code - <kod>"), Custom "GroupReward"
--   Custom "DailyQuest" (alan "Quest - <id>")
--   Economy "RollTickets": Source Gameplay "DailyLogin"/"DailyQuest", Source IAP "<ürün Key>",
--     Sink Gameplay "SoulRoll"
--   Economy "Shards" (bakiye = tüm nadirliklerin toplamı): Source "DuplicateSoul", Sink "SoulUpgrade"
--   Economy "ReviveStones": Source IAP "<ürün Key>", Sink Gameplay "Revive"
--   Custom "TutorialStep" (değer = ulaşılan rehber adımı 2..5; alan "Step - <ad>", geçildiyse "Skipped")
-- Alan değerleri "Ad - değer" biçiminde ve az çeşitli tutulur (dakika, dalga, mod, sonuç).
local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local RECENT_MAX = 50
local CF1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local CF2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local CF3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

local ONBOARDING_STEPS = { "Player Joined", "First Run Started", "First Boss Seen", "First Run Ended" }
Analytics.Onboarding = table.freeze({
	Joined = 1,
	FirstRun = 2,
	FirstBoss = 3,
	FirstRunEnded = 4,
})

local RUN_FUNNEL = "Run"
local RUN_STEPS = { "Run Started", "Mid Boss", "Main Boss", "Victory" }
Analytics.RunStep = table.freeze({
	Started = 1,
	MidBoss = 2,
	MainBoss = 3,
	Victory = 4,
})

-- Son olaylar (test için): { Kind, Player, Name, Value?, Fields? }
Analytics.Recent = {} :: { { [string]: any } }

type Fields = { [string]: string }

local function record(kind: string, player: Player, name: string, value: number?, fields: Fields?)
	table.insert(Analytics.Recent, { Kind = kind, Player = player.Name, Name = name, Value = value, Fields = fields })
	if #Analytics.Recent > RECENT_MAX then
		table.remove(Analytics.Recent, 1)
	end
end

local function call(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(`[Analytics] {err}`)
	end
end

-- Alanlar: en fazla 3, "Ad - değer" biçiminde.
function Analytics.Fields(a: string?, b: string?, c: string?): Fields
	local fields: Fields = {}
	if a then
		fields[CF1] = a
	end
	if b then
		fields[CF2] = b
	end
	if c then
		fields[CF3] = c
	end
	return fields
end

-- Tek seferlik onboarding adımı. progress = profildeki OnboardingStep (yazılır); daha önce geçilmiş
-- adımlar tekrar gönderilmez (AnalyticsService de yok sayar ama hız sınırından yer).
function Analytics.OnboardingStep(player: Player, data: { OnboardingStep: number }, step: number)
	if (data.OnboardingStep or 0) >= step then
		return
	end
	-- Arada atlanan adımlar (ör. 1 hiç gönderilmediyse) AnalyticsService'te otomatik tamamlanır.
	data.OnboardingStep = step
	local name = ONBOARDING_STEPS[step]
	record("Onboarding", player, name, step)
	call(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Analytics.RunStepEvent(player: Player, runId: string, step: number, fields: Fields?)
	local name = RUN_STEPS[step]
	record("Funnel", player, `{RUN_FUNNEL}: {name}`, step, fields)
	call(function()
		AnalyticsService:LogFunnelStepEvent(player, RUN_FUNNEL, runId, step, name, fields)
	end)
end

function Analytics.Custom(player: Player, name: string, value: number?, fields: Fields?)
	record("Custom", player, name, value, fields)
	call(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fields)
	end)
end

-- Ekonomi olayı (para birimleri: Gold, RollTickets, Shards, ReviveStones; Roblox sınırı 10).
-- amount > 0; endingBalance: işlemden SONRAKİ profil bakiyesi (Shards: tüm nadirliklerin toplamı).
-- transaction: Gameplay (oyun içi) ya da IAP (Robux ile alınan).
export type Currency = "Gold" | "RollTickets" | "Shards" | "ReviveStones"
export type Transaction = "Gameplay" | "IAP"

local function economy(
	flow: Enum.AnalyticsEconomyFlowType,
	player: Player,
	currency: Currency,
	amount: number,
	endingBalance: number,
	transaction: Transaction,
	sku: string,
	fields: Fields?
)
	if amount <= 0 then
		return
	end
	local sign = if flow == Enum.AnalyticsEconomyFlowType.Source then "+" else "-"
	record("Economy", player, `{currency} {sign}{amount} ({sku}) = {endingBalance}`, amount, fields)
	call(function()
		AnalyticsService:LogEconomyEvent(
			player,
			flow,
			currency,
			amount,
			endingBalance,
			(Enum.AnalyticsEconomyTransactionType :: any)[transaction].Name,
			sku,
			fields
		)
	end)
end

function Analytics.Source(
	player: Player,
	currency: Currency,
	amount: number,
	endingBalance: number,
	transaction: Transaction,
	sku: string,
	fields: Fields?
)
	economy(Enum.AnalyticsEconomyFlowType.Source, player, currency, amount, endingBalance, transaction, sku, fields)
end

function Analytics.Sink(
	player: Player,
	currency: Currency,
	amount: number,
	endingBalance: number,
	transaction: Transaction,
	sku: string,
	fields: Fields?
)
	economy(Enum.AnalyticsEconomyFlowType.Sink, player, currency, amount, endingBalance, transaction, sku, fields)
end

-- Kazanılan / harcanan altın (oyun içi).
function Analytics.GoldSource(player: Player, amount: number, endingBalance: number, sku: string, fields: Fields?)
	Analytics.Source(player, "Gold", amount, endingBalance, "Gameplay", sku, fields)
end

function Analytics.GoldSink(player: Player, amount: number, endingBalance: number, sku: string, fields: Fields?)
	Analytics.Sink(player, "Gold", amount, endingBalance, "Gameplay", sku, fields)
end

-- Soul parçalarının toplamı (Shards bakiyesi).
function Analytics.ShardTotal(shards: { [string]: number }): number
	local total = 0
	for _, count in shards do
		total += count
	end
	return total
end

return Analytics
