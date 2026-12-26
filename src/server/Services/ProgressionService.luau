--!strict
-- Run içi ilerleme: takım XP'si, seviye atlama ve kart seçimi.
--
--   * XP ortaktır: herhangi bir oyuncunun topladığı orb tüm takımın barını doldurur.
--   * Seviye atlanınca run herkes için durur (tek duraklama). Her oyuncuya aynı anda kendi kartları
--     sunulur; herkes seçince ya da PickTimeout dolunca run devam eder. Seçmeyene rastgele kart.
--   * Evrim kartı seçen oyuncunun ekranında sahne oynar: tur EvolveSceneTime kadar (ya da oyuncu sahneyi
--     atlayana kadar) onu da bekler, run ekran kapalıyken başlamaz.
--   * Birden fazla seviye birden atlanırsa turlar duraklama bitmeden art arda gelir.
--   * İstemci sadece "kaçıncı kartı seçtim" gönderir; seçenekler, nadirlik ve etkiler sunucuda.
--   * Pasif kart bonusları StatService'e "Cards" kaynağı olarak verilir (tavanlar orada).
--   * Tüm statları tavandaki pasif kart artık teklif edilmez.
--   * Kart ekranı hakları (pasif ağaç, run başına, oyuncuya özel): Yenile (yeni teklif), Atla (kart
--     almadan geçer), Sürgün (yeni silah ya da pasif kartı bu run boyunca havuzdan çıkarır, teklif yenilenir).
--     Kalan haklar CardOffer'ın üçüncü argümanıyla istemciye gider (Types.CardCharges).
--
-- İstemcinin okuduğu durum ReplicatedStorage.RunState attribute'larında:
--   Level, Xp, XpToNext, Paused, PickDeadline (workspace:GetServerTimeNow() cinsinden)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CardRarity = require(ReplicatedStorage.Shared.Progression.CardRarity)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local DataService = require(ServerScriptService.Server.Services.DataService)
local StatCalculator = require(ReplicatedStorage.Shared.Stats.StatCalculator)
local StatService = require(ServerScriptService.Server.Services.StatService)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local Types = require(ReplicatedStorage.Shared.Types)

local SETTINGS = Config.Progression

type PassiveState = {
	Level: number,
	Bonus: Types.StatBonuses, -- bu kartın toplam bonusu (nadirlik çarpanlarıyla)
}

type PlayerState = {
	Passives: { [string]: PassiveState },
	Offer: { Types.CardOption }?,
	OfferLevel: number, -- açık teklifin seviyesi (yenilemede aynı seviyeyle yeniden kurulur)
	Resolved: boolean,
	Scene: boolean, -- evrim sahnesini izliyor; tur bitmek için onu bekler
	Used: Types.CardCharges, -- bu run'da harcanan kart ekranı hakları
	Banished: { [string]: boolean }, -- sürgün edilen silah / pasif ID'leri (bu run)
}

local ProgressionService = {
	Name = "ProgressionService",
}

local runState: Folder
local states: { [Player]: PlayerState } = {}
local xp, level, pendingLevelUps = 0, 1, 0
local roundActive = false
local roundToken = 0
local random = Random.new()

-- Durum ---------------------------------------------------------------------------------------
local function xpToNext(): number
	local players = math.max(#Players:GetPlayers(), 1)
	local base = SETTINGS.XpBase + SETTINGS.XpPerLevel * (level - 1)
	return math.ceil(base * (1 + SETTINGS.XpScalePerExtraPlayer * (players - 1)))
end

local function publish()
	runState:SetAttribute("Level", level)
	runState:SetAttribute("Xp", xp)
	runState:SetAttribute("XpToNext", xpToNext())
end

local function stateOf(player: Player): PlayerState
	local state = states[player]
	if state == nil then
		state = {
			Passives = {},
			Offer = nil,
			OfferLevel = 1,
			Resolved = true,
			Scene = false,
			Used = { Rerolls = 0, Skips = 0, Banishes = 0 },
			Banished = {},
		}
		states[player] = state
	end
	return state :: PlayerState
end

-- Kalan kart ekranı hakları: pasif ağaçtaki toplam - bu run'da harcanan.
local function charges(player: Player, state: PlayerState): Types.CardCharges
	local data = DataService:GetData(player)
	local nodes: { string } = if data then data.TreeNodes else {}
	return {
		Rerolls = math.max(Tree.Perk(nodes, "CardRerolls") - state.Used.Rerolls, 0),
		Skips = math.max(Tree.Perk(nodes, "CardSkips") - state.Used.Skips, 0),
		Banishes = math.max(Tree.Perk(nodes, "CardBanishes") - state.Used.Banishes, 0),
	}
end

local function sendOffer(player: Player, state: PlayerState)
	Remotes.CardOffer:FireClient(player, state.Offer, SETTINGS.PickTimeout, charges(player, state))
end

-- Tüm pasif kartların toplam bonusu StatService'e "Cards" kaynağı olarak gider.
local function pushCardStats(player: Player, state: PlayerState)
	local total: Types.StatBonuses = {}
	for _, passive in state.Passives do
		for stat, value in passive.Bonus do
			total[stat] = (total[stat] or 0) + value
		end
	end
	StatService:SetSource(player, "Cards", total)
end

-- Kart teklifi ------------------------------------------------------------------------------
-- Yükseltme kartının bu teklifteki ağırlığı (buildOffer ayarlar; erken evo sonrası düşer).
local upgradeWeight = SETTINGS.UpgradeWeaponWeight

local function cardWeight(option: Types.CardOption): number
	if option.Kind == "NewWeapon" then
		return SETTINGS.NewWeaponWeight
	elseif option.Kind == "UpgradeWeapon" then
		return upgradeWeight
	end
	return 1
end

-- candidates[first..] arasından ağırlığa göre birini seçer, sırasını döndürür.
local function rollCandidate(candidates: { Types.CardOption }, first: number): number
	local total = 0
	for i = first, #candidates do
		total += cardWeight(candidates[i])
	end
	local roll = random:NextNumber() * total
	for i = first, #candidates do
		roll -= cardWeight(candidates[i])
		if roll <= 0 then
			return i
		end
	end
	return #candidates
end

local function isWeaponCard(option: Types.CardOption): boolean
	return option.Kind ~= "Passive"
end

-- offerLevel: bu teklifin ait olduğu takım seviyesi (art arda gelen turlarda her tur kendi seviyesi).
local function buildOffer(player: Player, offerLevel: number): { Types.CardOption }
	local state = stateOf(player)
	local weapons = SwarmService:GetWeapons(player)
	local candidates: { Types.CardOption } = {}
	-- Evrim kartları rastgele çekilişe girmez, teklifin başına her zaman konur.
	local evolutions: { Types.CardOption } = {}
	local early = offerLevel <= SETTINGS.EarlyWeaponGuaranteeLevels

	-- Yükseltme kartı ağırlığı üç dönemde farklıdır (sert sınır yok, sadece oran):
	--   * ilk evo'dan önce, FirstEvoLevels'a kadar: EarlyUpgradeWeaponWeight (ayrıca aşağıdaki öncü kart kuralı)
	--   * ilk evo'dan sonra, EarlyEvolvedLevels'a kadar: EarlyUpgradeWeaponWeight x EarlyEvolvedUpgradeMultiplier
	--     (erken ikinci evo nadir olsun)
	--   * sonrası: UpgradeWeaponWeight (run sonunda ortalama oyuncu 3-4 evo açsın)
	local hasEvolved = false
	for _, weapon in weapons do
		local config = Config.Weapons[weapon.Id]
		if config and config.IsEvolution then
			hasEvolved = true
			break
		end
	end
	if hasEvolved then
		upgradeWeight = if offerLevel <= SETTINGS.EarlyEvolvedLevels
			then SETTINGS.EarlyUpgradeWeaponWeight * SETTINGS.EarlyEvolvedUpgradeMultiplier
			else SETTINGS.UpgradeWeaponWeight
	else
		upgradeWeight = if offerLevel <= SETTINGS.FirstEvoLevels
			then SETTINGS.EarlyUpgradeWeaponWeight
			else SETTINGS.UpgradeWeaponWeight
	end

	-- Sahip olunan silahlar: yükseltme ya da evrim.
	local owned: { [string]: boolean } = {}
	local lead: Types.CardOption? = nil -- öncü silahın yükseltme kartı (ilk evo kuralı)
	local leadLevel = 0
	for _, weapon in weapons do
		owned[weapon.Id] = true
		if weapon:CanEvolve() then
			table.insert(evolutions, { Kind = "Evolve", Id = weapon.Id, Level = 1 })
		elseif not weapon:IsMaxLevel() then
			local option: Types.CardOption = { Kind = "UpgradeWeapon", Id = weapon.Id, Level = weapon.Level + 1 }
			local config = Config.Weapons[weapon.Id]
			if config and not config.IsEvolution and weapon.Level > leadLevel then
				lead, leadLevel = option, weapon.Level -- eşitlikte listede önce gelen (ilk alınan) kalır
			end
			table.insert(candidates, option)
		end
	end
	-- İlk evo kuralı: oyuncunun evosu yoksa ve evo kartı hazır değilse, en yüksek seviyeli silahının
	-- (öncü) yükseltme kartı rastgele çekilişe girmez; her teklifte yuva sayısına göre sabit bir ihtimalle
	-- doğrudan konur. Böylece ilk evo'nun hızı havuzdaki silah ve pasif sayısından bağımsız kalır.
	local leadCard: Types.CardOption? = nil
	if lead and not hasEvolved and #evolutions == 0 and offerLevel <= SETTINGS.FirstEvoLevels then
		local index = table.find(candidates, lead)
		if index then
			table.remove(candidates, index)
		end
		leadCard = lead
	end
	-- Evrimleşmiş silahın aslı ve evrim silahları yeni silah olarak çıkmaz.
	for id, config in Config.Weapons do
		if config.EvolvesInto and owned[config.EvolvesInto] then
			owned[id] = true
		end
	end
	-- Silah yuvası: profil tabanı + pasif ağaç (en fazla MaxWeapons). Profil yoksa taban 2.
	local data = DataService:GetData(player)
	local weaponSlots = if data then Tree.Slots(data.UnlockedSlots, data.TreeNodes) else 2
	-- Yeni silah kartı sadece oyuncunun sahip olduğu silahlardan gelir (sandıktan çıkar, Ekin).
	local collection = if data then data.OwnedWeapons else Config.Account.StartingWeapons
	if #weapons < weaponSlots then
		for id, config in Config.Weapons do
			if not owned[id] and not config.IsEvolution and not state.Banished[id] and table.find(collection, id) then
				table.insert(candidates, { Kind = "NewWeapon", Id = id, Level = 1 })
			end
		end
	end

	local stats = StatService:Get(player)
	for id, config in Config.Passives do
		local passive = state.Passives[id]
		if state.Banished[id] then
			continue -- bu run'da sürgün edildi
		end
		if StatCalculator.AllCapped(stats, config.StatPerLevel) then
			continue -- statları tavanda: kart işe yaramaz, havuzdan çıkar
		end
		if passive then
			if passive.Level < (config.MaxLevel or math.huge) then
				table.insert(candidates, { Kind = "Passive", Id = id, Level = passive.Level + 1 })
			end
		else
			table.insert(candidates, { Kind = "Passive", Id = id, Level = 1 })
		end
	end

	-- Önce evrimler, kalan yerlere ağırlıklı rastgele kartlar (aynı kart iki kez çıkmaz).
	local offer: { Types.CardOption } = {}
	for i = 1, math.min(SETTINGS.CardOptions, #evolutions) do
		offer[i] = evolutions[i]
	end
	local chanceIndex = math.clamp(weaponSlots, 1, #SETTINGS.FirstEvoUpgradeChance)
	local leadShown = false
	if leadCard and #offer < SETTINGS.CardOptions then
		if random:NextNumber() < SETTINGS.FirstEvoUpgradeChance[chanceIndex] then
			offer[#offer + 1] = leadCard
			leadShown = true
		end
	end
	local base = #offer
	local count = math.min(SETTINGS.CardOptions - base, #candidates)
	local luck = stats.Luck or 0
	for i = 1, count do
		local j = rollCandidate(candidates, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
		local option = candidates[i]
		if option.Kind == "Passive" then
			option.Rarity = CardRarity.Roll(random, luck)
		end
		offer[base + i] = option
	end

	-- İlk seviyelerde silah garantisi: teklifte silah kartı (yeni, yükseltme ya da evo) yoksa son kart,
	-- teklifte olmayan silah kartlarından ağırlıklı rastgele biriyle değişir. Silah kartı kalmadıysa
	-- (yuvalar dolu ve silahlar en üst seviyede) garanti devreye girmez.
	if early and #offer > 0 then
		local hasWeapon = false
		for _, option in offer do
			if isWeaponCard(option) then
				hasWeapon = true
				break
			end
		end
		if not hasWeapon then
			local weaponCards: { Types.CardOption } = {}
			for i = count + 1, #candidates do
				if isWeaponCard(candidates[i]) then
					table.insert(weaponCards, candidates[i])
				end
			end
			if #weaponCards > 0 then
				offer[#offer] = weaponCards[rollCandidate(weaponCards, 1)]
			elseif leadCard and not leadShown then
				offer[#offer] = leadCard -- başka silah kartı kalmadı: öncü kart garantiyi karşılar
			end
		end
	end

	-- Öncü kart hep aynı yerde görünmesin: evrim kartlarından sonraki kartları karıştır.
	if leadShown then
		local first = #evolutions + 1
		for i = #offer, first + 1, -1 do
			local j = random:NextInteger(first, i)
			offer[i], offer[j] = offer[j], offer[i]
		end
	end
	return offer
end

local function apply(player: Player, option: Types.CardOption)
	if option.Kind == "NewWeapon" or option.Kind == "UpgradeWeapon" then
		SwarmService:GiveWeapon(player, option.Id, option.Level)
	elseif option.Kind == "Evolve" then
		SwarmService:EvolveWeapon(player, option.Id)
	elseif option.Kind == "Passive" then
		local state = stateOf(player)
		local config = Config.Passives[option.Id]
		local passive = state.Passives[option.Id]
		if passive == nil then
			passive = { Level = 0, Bonus = {} }
			state.Passives[option.Id] = passive
		end
		local p = passive :: PassiveState
		local multiplier = CardRarity.BonusMultiplier(option.Rarity or "Common")
		p.Level = option.Level
		for stat, value in config.StatPerLevel do
			-- Tam sayı statlarda (mermi sayısı, sekme) ve eksi değerlerde (kartın nerfi) nadirlik çarpanı yok:
			-- nadir kart daha çok buff verir, nerf aynı kalır.
			local scale = if Config.StatRules.IntegerStats[stat] or value < 0 then 1 else multiplier
			p.Bonus[stat] = (p.Bonus[stat] or 0) + value * scale
		end
		pushCardStats(player, state)
	end
end

-- Seviye atlama turları ---------------------------------------------------------------------
local startRound: () -> ()

local function finishRound()
	roundActive = false
	runState:SetAttribute("PickWaiting", "")
	for _, state in states do
		state.Offer = nil
		state.Resolved = true
		state.Scene = false
	end
	if pendingLevelUps > 0 then
		startRound()
	else
		runState:SetAttribute("Paused", false)
		runState:SetAttribute("PickDeadline", 0)
		SwarmService:SetPaused(false)
	end
end

-- Herkes seçtiyse turu bitirir; seçmeyenlerin görünen adlarını istemcilere yazar
-- (RunState "PickWaiting": "Kaiser, Efe"; kart ekranında "Kaiser bekleniyor").
local function checkRound()
	if not roundActive then
		return
	end
	local waiting: { string } = {}
	for player, state in states do
		if state.Offer and (not state.Resolved or state.Scene) and player.Parent then
			table.insert(waiting, player.DisplayName)
		end
	end
	if #waiting > 0 then
		table.sort(waiting)
		runState:SetAttribute("PickWaiting", table.concat(waiting, ", "))
		return
	end
	finishRound()
end

-- byPlayer: kartı oyuncu seçti (süre dolunca seçilen evrimde sahne oynamaz).
local function choose(player: Player, index: number, byPlayer: boolean?)
	local state = states[player]
	if state == nil or state.Resolved or state.Offer == nil then
		return
	end
	local option = (state.Offer :: { Types.CardOption })[index]
	if option == nil then
		return
	end
	state.Resolved = true
	if byPlayer and option.Kind == "Evolve" then
		state.Scene = true
		local token = roundToken
		task.delay(SETTINGS.EvolveSceneTime, function()
			if roundToken == token and state.Scene then
				state.Scene = false
				checkRound()
			end
		end)
	end
	apply(player, option)
	Remotes.CardOffer:FireClient(player, nil)
end

-- Kart ekranı hakkı: "Reroll" | "Skip" | ("Banish", kartın sırası). Hak yoksa ya da teklif yoksa yok sayılır.
local function act(player: Player, action: string, index: number?)
	local state = states[player]
	if not roundActive or state == nil or state.Resolved or state.Offer == nil then
		return
	end
	local offer = state.Offer :: { Types.CardOption }
	local left = charges(player, state)
	if action == "Reroll" then
		if left.Rerolls <= 0 then
			return
		end
		state.Used.Rerolls += 1
	elseif action == "Skip" then
		if left.Skips <= 0 then
			return
		end
		state.Used.Skips += 1
		state.Resolved = true
		Remotes.CardOffer:FireClient(player, nil)
		return
	elseif action == "Banish" then
		local option = if index then offer[index] else nil
		if left.Banishes <= 0 or option == nil then
			return
		end
		-- Sahip olunan silahın yükseltmesi ve evrim sürgün edilemez (silah donup kalmasın).
		if option.Kind ~= "NewWeapon" and option.Kind ~= "Passive" then
			return
		end
		state.Used.Banishes += 1
		state.Banished[option.Id] = true
	else
		return
	end
	local fresh = buildOffer(player, state.OfferLevel)
	if #fresh == 0 then
		state.Offer = nil
		state.Resolved = true
		Remotes.CardOffer:FireClient(player, nil)
		return
	end
	state.Offer = fresh
	sendOffer(player, state)
end

startRound = function()
	pendingLevelUps -= 1
	local offerLevel = level - pendingLevelUps -- bu turun seviyesi (sıradaki turlar daha yüksek)
	roundActive = true
	roundToken += 1
	local token = roundToken

	SwarmService:SetPaused(true)
	runState:SetAttribute("Paused", true)
	runState:SetAttribute("PickDeadline", workspace:GetServerTimeNow() + SETTINGS.PickTimeout)

	for _, player in Players:GetPlayers() do
		local state = stateOf(player)
		-- Run'da ölen oyuncu kart almaz; tur sadece hayattakileri bekler.
		local offer = if SwarmService:IsInRun(player) then buildOffer(player, offerLevel) else {}
		if #offer == 0 then
			state.Offer = nil
			state.Resolved = true
		else
			state.Offer = offer
			state.OfferLevel = offerLevel
			state.Resolved = false
			sendOffer(player, state)
		end
	end

	task.delay(SETTINGS.PickTimeout, function()
		if roundToken ~= token or not roundActive then
			return
		end
		-- Süre doldu: seçmeyenlere rastgele kart. Önce listeyi topla (seçim turu bitirebilir).
		local late: { Player } = {}
		for player, state in states do
			if state.Offer and not state.Resolved then
				table.insert(late, player)
			end
		end
		for _, player in late do
			local offer = states[player] and states[player].Offer
			if offer then
				choose(player, random:NextInteger(1, #offer))
			end
		end
		checkRound()
	end)

	checkRound()
end

local function onXp(amount: number, collector: Player?)
	if not SwarmService.Running then
		return
	end
	-- XpGain (pasif kart XP Gain): toplayan oyuncunun bonusu takıma gelen XP'yi artırır.
	local gain = if collector then math.max(StatService:Get(collector).XpGain or 0, 0) else 0
	xp += amount * (1 + gain)
	local need = xpToNext()
	while xp >= need do
		xp -= need
		level += 1
		pendingLevelUps += 1
		need = xpToNext()
	end
	publish()
	-- Boss sinematiği sürerken kart ekranı açılmaz; tur sinematik bitince başlar (OnCinematicEnded).
	if pendingLevelUps > 0 and not roundActive and not SwarmService:InCinematic() then
		startRound()
	end
end

-- Ana boss gelince bedava seviye (orb'lar boss gelişinde zaten toplanmış olur; XP ilerlemesi korunur).
local function onBossSpawned(bossId: string)
	local boss = Config.Bosses[bossId]
	local bonus = SETTINGS.MainBossBonusLevels
	if not SwarmService.Running or boss == nil or boss.Kind ~= "MainBoss" or bonus <= 0 then
		return
	end
	level += bonus
	pendingLevelUps += bonus
	publish()
	if not roundActive then
		startRound()
	end
end

local function resetRun()
	xp, level, pendingLevelUps = 0, 1, 0
	roundActive = false
	roundToken += 1
	for player in states do
		Remotes.CardOffer:FireClient(player, nil)
	end
	table.clear(states)
	runState:SetAttribute("Paused", false)
	runState:SetAttribute("PickDeadline", 0)
	publish()
end

-- Herkese açık API -------------------------------------------------------------------------

function ProgressionService.GetLevel(_self: typeof(ProgressionService)): number
	return level
end

-- Test ve hata ayıklama için: takıma doğrudan XP ver (orb'suz).
function ProgressionService.AddXp(_self: typeof(ProgressionService), amount: number)
	onXp(amount, (nil :: any) :: Player)
end

-- Oyuncunun şu anki (seçilmemiş) kart teklifi; yoksa nil. Test ve hata ayıklama için.
function ProgressionService.GetOffer(_self: typeof(ProgressionService), player: Player): { Types.CardOption }?
	local state = states[player]
	return if state and not state.Resolved then state.Offer else nil
end

-- Oyuncunun pasif kart seviyeleri (Id -> seviye).
function ProgressionService.GetPassiveLevels(_self: typeof(ProgressionService), player: Player): { [string]: number }
	local result: { [string]: number } = {}
	local state = states[player]
	if state then
		for id, passive in state.Passives do
			result[id] = passive.Level
		end
	end
	return result
end

function ProgressionService:Init()
	runState = Instance.new("Folder")
	runState.Name = "RunState"
	runState.Parent = ReplicatedStorage
	resetRun()

	SwarmService:OnXpCollected(onXp)
	SwarmService:OnBossSpawned(onBossSpawned)
	SwarmService:OnCinematicEnded(function()
		if SwarmService.Running and pendingLevelUps > 0 and not roundActive then
			startRound()
		end
	end)
	SwarmService:OnRunChanged(function()
		resetRun()
	end)

	-- İstemciden gelen TEK değer: seçilen kartın sırası. Tip, tam sayı ve aralık kontrol edilir;
	-- teklif yoksa ya da zaten seçildiyse yok sayılır (tekrar göndermek bir şey değiştirmez).
	SecurityService:Guard(Remotes.CardPick, "CardPick", function(player: Player, index: unknown)
		if type(index) ~= "number" or index ~= index or index % 1 ~= 0 then
			return
		end
		if index < 1 or index > SETTINGS.CardOptions then
			return
		end
		choose(player, index, true)
		checkRound()
	end)
	SecurityService:Guard(Remotes.CardAction, "CardAction", function(player: Player, action: unknown, index: unknown)
		if action == "SceneDone" then -- oyuncu evrim sahnesini atladı
			local state = states[player]
			if state and state.Scene then
				state.Scene = false
				checkRound()
			end
			return
		end
		if action ~= "Reroll" and action ~= "Skip" and action ~= "Banish" then
			return
		end
		local slot: number? = nil
		if action == "Banish" then
			if type(index) ~= "number" or index ~= index or index % 1 ~= 0 then
				return
			end
			if index < 1 or index > SETTINGS.CardOptions then
				return
			end
			slot = index
		end
		act(player, action :: string, slot)
		checkRound()
	end)
end

function ProgressionService:Start()
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		task.defer(checkRound)
		if not roundActive then
			publish() -- oyuncu sayısı değişti: gereken XP değişir
		end
	end)
	Players.PlayerAdded:Connect(function()
		publish()
	end)
	-- Seçim sırasında ölen oyuncunun teklifi kapanır, tur onu beklemez.
	SwarmService:OnPlayerOut(function(player)
		local state = states[player]
		if state and state.Offer and not state.Resolved then
			state.Resolved = true
			state.Scene = false
			state.Offer = nil
			Remotes.CardOffer:FireClient(player, nil)
		end
		checkRound()
	end)
end

return ProgressionService
