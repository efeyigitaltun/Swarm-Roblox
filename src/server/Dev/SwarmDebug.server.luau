--!strict
-- Sadece Studio: Swarm motorunu gözle görmek için hata ayıklama görünümü.
-- İstemci artık mobları MobRenderer ile çizer; sunucu küpleri sadece karşılaştırma için, varsayılan kapalı.
--
--   * Küpler run başında bir kez yaratılır ve yeniden kullanılır (havuz mantığı).
--   * Oyuncunun etrafındaki mobları yavaşça öldüren bir "test aurası" var; ölen mobun
--     havuza dönüp yeniden doğduğunu görmek için.
--   * Her 5 saniyede Output'a mob sayısı ve tick süresi yazar.
--
-- Workspace attribute'ları: SwarmDebugView = true sunucu küplerini açar, SwarmDebugAura = false aurayı kapatır.
-- Bu dosya mimari kuralların istisnasıdır ve gerçek oyunda çalışmaz (RunService:IsStudio()).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

if not RunService:IsStudio() then
	return
end

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local ProgressionService = require(ServerScriptService.Server.Services.ProgressionService)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local ShopService = require(ServerScriptService.Server.Services.ShopService)
local DataService = require(ServerScriptService.Server.Services.DataService)
local LeaderboardService = require(ServerScriptService.Server.Services.LeaderboardService)
local AchievementService = require(ServerScriptService.Server.Services.AchievementService)
local PartyService = require(ServerScriptService.Server.Services.PartyService)
local LobbyService = require(ServerScriptService.Server.Services.LobbyService)
local MapService = require(ServerScriptService.Server.Services.MapService)
local ErrorLogService = require(ServerScriptService.Server.Services.ErrorLogService)
local MatchService = require(ServerScriptService.Server.Services.MatchService)
local StatService = require(ServerScriptService.Server.Services.StatService)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)
local TrainingService = require(ServerScriptService.Server.Services.TrainingService)
local CommunityService = require(ServerScriptService.Server.Services.CommunityService)
local DailyService = require(ServerScriptService.Server.Services.DailyService)

local AURA_RADIUS = 10
local AURA_DAMAGE = 6
local AURA_INTERVAL = 0.25
local REPORT_INTERVAL = 5
local HIDDEN = CFrame.new(0, -500, 0)
local COLORS: { [string]: Color3 } = {
	mob_slime = Color3.fromRGB(90, 200, 90),
	mob_dasher = Color3.fromRGB(220, 70, 70),
}

local showView = workspace:GetAttribute("SwarmDebugView") == true
local useAura = workspace:GetAttribute("SwarmDebugAura") ~= false

-- Küp havuzu ----------------------------------------------------------------------------
local parts: { BasePart } = {}
local cframes: { CFrame } = {}
if showView then
	local folder = Instance.new("Folder")
	folder.Name = "SwarmDebugView"
	for i = 1, Config.Swarm.MaxMobs do
		local part = Instance.new("Part")
		part.Name = `Mob{i}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Size = Vector3.one * 3
		part.CFrame = HIDDEN
		part.Parent = folder
		parts[i] = part
		cframes[i] = HIDDEN
	end
	folder.Parent = workspace
end

-- Test komutları: Studio araçları (ör. MCP execute_luau) ayrı bir Lua ortamında çalıştığı için
-- SwarmService'e bu BindableFunction üzerinden ulaşır. ServerStorage.SwarmDebugCommand:Invoke("stats")
local command = Instance.new("BindableFunction")
command.Name = "SwarmDebugCommand"
command.OnInvoke = function(action: string, amount: number?, extra: any?): any
	local mobs, count = SwarmService:GetActiveMobs()
	if action == "stats" then
		local byType: { [string]: number } = {}
		local maxHealth: { [string]: number } = {}
		for i = 1, count do
			byType[mobs[i].TypeId] = (byType[mobs[i].TypeId] or 0) + 1
			maxHealth[mobs[i].TypeId] = mobs[i].MaxHealth
		end
		return { Active = count, ByType = byType, MaxHealth = maxHealth, Running = SwarmService.Running }
	elseif action == "kill" then
		local n = math.min(amount or count, count)
		for _ = 1, n do
			local _, current = SwarmService:GetActiveMobs()
			SwarmService.Context.DealDamage(mobs[current], math.huge, { Owner = nil, SourceId = "debug_kill" })
		end
		return n
	elseif action == "positions" then
		local positions: { [string]: { number } } = {}
		for i = 1, count do
			local mob = mobs[i]
			positions[tostring(mob.Slot)] = { mob.Uid, mob.Position.X, mob.Position.Y, mob.Position.Z }
		end
		return positions
	elseif action == "waves" then
		-- ("waves", 0): dalga doğuşunu durdur; ("waves", 1): sürdür
		SwarmService:SetWavesStopped(amount == 0)
		return amount ~= 0
	elseif action == "clearweapons" then
		-- İlk oyuncunun silahlarını run içinde kaldırır (mob davranışını oyuncu öldürmeden izlemek için)
		local player = game:GetService("Players"):GetPlayers()[1]
		if player then
			table.clear(SwarmService:GetWeapons(player))
		end
		return true
	elseif action == "spawn" then
		-- ("spawn", 5, "mob_tiny_spider"): ilk oyuncunun çevresinde 5 mob doğur; doğanların sayısını döner
		local n = 0
		for _ = 1, amount or 1 do
			if SwarmService:SpawnTestMob(extra) then
				n += 1
			end
		end
		return n
	elseif action == "perf" then
		return SwarmService:TakePerf()
	elseif action == "give" then
		-- ServerStorage.SwarmDebugCommand:Invoke("give", 1, "weapon_shuriken") -> ilk oyuncuya seviye 1
		local player = game:GetService("Players"):GetPlayers()[1]
		if player and type(extra) == "string" then
			SwarmService:GiveWeapon(player, extra, amount)
			local list = {}
			for _, weapon in SwarmService:GetWeapons(player) do
				table.insert(list, `{weapon.Id}@{weapon.Level}`)
			end
			return table.concat(list, ", ")
		end
		return nil
	elseif action == "projectilestress" then
		-- n yavaş, uzun menzilli, hasarsız mermi: havuz ve çarpışma maliyetini ölçmek için.
		local player = game:GetService("Players"):GetPlayers()[1]
		local origin = player and SwarmService.Context.GetPlayerPosition(player)
		if origin == nil then
			return 0
		end
		local n = amount or 100
		for i = 1, n do
			local angle = i / n * math.pi * 2
			SwarmService.Context.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = 6,
				Range = 60,
				Pierce = 1000,
				Damage = 0,
				HitRadius = 1,
				VisualId = "Kunai",
			}, { Owner = nil, SourceId = "debug_stress" })
		end
		return n
	elseif action == "xp" then
		-- Takıma doğrudan XP ver (seviye atlatmak için).
		ProgressionService:AddXp(amount or 10)
		return ProgressionService:GetLevel()
	elseif action == "progress" then
		local player = game:GetService("Players"):GetPlayers()[1]
		local weapons = {}
		if player then
			for _, weapon in SwarmService:GetWeapons(player) do
				table.insert(weapons, `{weapon.Id}@{weapon.Level}`)
			end
		end
		local rs = game:GetService("ReplicatedStorage"):FindFirstChild("RunState")
		return {
			Level = ProgressionService:GetLevel(),
			Paused = SwarmService.Paused,
			Weapons = table.concat(weapons, ", "),
			Passives = player and ProgressionService:GetPassiveLevels(player) or {},
			Xp = rs and rs:GetAttribute("Xp"),
			XpToNext = rs and rs:GetAttribute("XpToNext"),
			Damage = player and SwarmService.Context.GetStats(player).Damage,
		}
	elseif action == "weapons" then
		-- Silah bekleme süreleri ve en yakın mob (silah ateşlemiyorsa nedenini görmek için).
		local player = game:GetService("Players"):GetPlayers()[1]
		if player == nil then
			return nil
		end
		local ctx = SwarmService.Context
		local origin = ctx.GetPlayerPosition(player)
		local nearest = origin and ctx.FindNearestMob(origin, 40)
		local list = {}
		for _, weapon in SwarmService:GetWeapons(player) do
			table.insert(list, string.format("%s@%d cd %.2f", weapon.Id, weapon.Level, weapon.Cooldown))
		end
		return {
			Weapons = table.concat(list, ", "),
			Origin = origin and tostring(origin) or "yok",
			Nearest = nearest and string.format("%.1f", (nearest.Position - (origin :: Vector3)).Magnitude) or "yok",
			Paused = SwarmService.Paused,
		}
	elseif action == "profile" then
		-- ("profile", n): profil verisi; n verilirse Gold'a n eklenir (kayıt testi için).
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data and amount then
			data.Gold += amount
			DataService:PublishCurrency(player)
		end
		return data
	elseif action == "receipt" then
		-- ("receipt", makbuz no, ürün Key'i): ilk oyuncu için sahte makbuz işler. Ürünün ProductId'si 0 ise
		-- test süresince geçici bir ID verilir. Döner: karar adı.
		local player = game:GetService("Players"):GetPlayers()[1]
		for index, product in Config.Shop.Products do
			if product.Key == extra and player then
				local original = product.ProductId
				if original == 0 then
					product.ProductId = 990000 + index
				end
				local decision = ShopService:ProcessReceipt({
					PlayerId = player.UserId,
					ProductId = product.ProductId,
					PurchaseId = tostring(amount),
					CurrencySpent = 0,
				})
				product.ProductId = original
				return decision.Name
			end
		end
		return "bilinmeyen ürün"
	elseif action == "pass" then
		-- ("pass", 1/0, pass Key'i): ilk oyuncuya Game Pass sahipliğini test için verir/alır
		local player = game:GetService("Players"):GetPlayers()[1]
		if player then
			ShopService:SetPassOwned(player, extra, amount == 1)
		end
		return player and player:GetAttributes()
	elseif action == "dayshift" then
		-- ("dayshift", n): günlük ödül/görev gününü n gün kaydırır (sadece Studio). Dönüş: toplam kayma.
		return DailyService:ShiftDay(tonumber(amount) or 1)
	elseif action == "code" then
		-- ("code", nil, kod): ilk oyuncu için ödül kodunu dener; dönüş: sonuç adı. Studio'da kod listesi:
		-- game:GetService("ConfigService"):SetTestingValue("PromoCodes", { TEST = { RollTickets = 1 } })
		local player = game:GetService("Players"):GetPlayers()[1]
		return player and (CommunityService:Redeem(player, extra))
	elseif action == "shopcan" then
		-- ("shopcan", nil, Key): ürün/pass ID'si olsaydı istenebilir miydi? (nil = evet)
		local player = game:GetService("Players"):GetPlayers()[1]
		for _, product in Config.Shop.Products do
			if product.Key == extra then
				local original = product.ProductId
				product.ProductId = if original == 0 then 1 else original
				local notice = ShopService:CanBuy(player, product)
				product.ProductId = original
				return notice or "ok"
			end
		end
		for _, pass in Config.Shop.GamePasses do
			if pass.Key == extra then
				local original = pass.GamePassId
				pass.GamePassId = if original == 0 then 1 else original
				local notice = ShopService:CanBuyPass(player, pass)
				pass.GamePassId = original
				return notice or "ok"
			end
		end
		return "bilinmeyen"
	elseif action == "tickets" then
		-- ("tickets", n): ilk oyuncuya n roll bileti
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data then
			data.RollTickets += amount or 0
			DataService:PublishCurrency(player)
			return data.RollTickets
		end
		return nil
	elseif action == "shards" then
		-- ("shards", n, "Rare"): ilk oyuncuya o nadirlikte n parça
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data and type(extra) == "string" then
			data.Shards[extra] = (data.Shards[extra] or 0) + (amount or 0)
			return data.Shards[extra]
		end
		return nil
	elseif action == "chests" then
		-- ("chests", n?, tip?): ilk oyuncunun açılmamış chest'leri (tip -> adet); n verilirse o tipten n ekler
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data and amount and amount > 0 then
			local id = if type(extra) == "string" then extra else "chest_common"
			data.Chests[id] = (data.Chests[id] or 0) + amount
			DataService:PublishCurrency(player)
		end
		return data and data.Chests
	elseif action == "soulactivations" then
		return SwarmService:GetSoulActivations()
	elseif action == "gachasim" then
		-- ("gachasim", n, "full"?): n roll'u yeni bir pity ile simüle eder (profile dokunmaz).
		-- "full": her nadirlikte sahte bir Soul olan havuz (gerçek havuzda henüz her nadirlik yok).
		-- "nopity": pity kapalı (oranlar tabloyla karşılaştırmak için). Birlikte: "full,nopity".
		local n = amount or 10000
		local pool: Gacha.Pool? = nil
		local text = if type(extra) == "string" then extra else ""
		local noPity = string.find(text, "nopity") ~= nil
		if string.find(text, "full") then
			pool = {
				Common = { "c" },
				Uncommon = { "u" },
				Rare = { "r" },
				Epic = { "e" },
				Legendary = { "l" },
				Mythic = { "m" },
			}
		end
		local bannerId = Config.Gacha.DefaultBanner
		local pity: Gacha.PityState = {}
		local counts: { [string]: number } = {}
		local since: { [string]: number } = {}
		local maxGap: { [string]: number } = {}
		local rng = Random.new(12345)
		for _ = 1, n do
			if noPity then
				table.clear(pity)
			end
			local _, rarity = Gacha.Roll(rng, bannerId, pity, pool)
			if rarity then
				counts[rarity] = (counts[rarity] or 0) + 1
				for _, rule in Config.Gacha.Banners[bannerId].Pity do
					local key = rule.Rarity
					since[key] = (since[key] or 0) + 1
					if Gacha.Rank(rarity) >= Gacha.Rank(rule.Rarity) then
						maxGap[key] = math.max(maxGap[key] or 0, since[key])
						since[key] = 0
					end
				end
			end
		end
		local odds = Gacha.Odds(bannerId, pool)
		local rows = {}
		for _, rarity in Gacha.ORDER do
			local got = (counts[rarity] or 0) / n * 100
			table.insert(rows, string.format("%s %.2f%% (tablo %.2f%%)", rarity, got, odds[rarity] or 0))
		end
		for key, gap in maxGap do
			table.insert(rows, `{key}+ en uzun aralık {gap}`)
		end
		return table.concat(rows, "\n")
	elseif action == "security" then
		-- Hile koruması sayaçları; extra = "allowtp" ise ilk oyuncunun ışınlanmasına izin verir
		-- (test kodu PivotTo'dan önce çağırır).
		if extra == "allowtp" then
			local player = game:GetService("Players"):GetPlayers()[1]
			if player then
				SecurityService:AllowTeleport(player)
			end
		end
		return SecurityService:GetStats()
	elseif action == "errors" then
		-- Hata kaydı: extra "local" = bu sunucu, yoksa ortak özet (önce birikenler yazılır).
		ErrorLogService:Flush()
		return {
			Stats = ErrorLogService:GetStats(),
			List = if extra == "local" then ErrorLogService:GetLocal() else ErrorLogService:GetGlobal(),
		}
	elseif action == "analytics" then
		-- Son analitik olayları (Studio'da AnalyticsService kaydetmez; burada görülür). amount = son kaç olay.
		local recent = Analytics.Recent
		local shown = math.min(amount or #recent, #recent)
		local out = {}
		for i = #recent - shown + 1, #recent do
			local e = recent[i]
			local fields = {}
			for _, value in e.Fields or {} do
				table.insert(fields, value)
			end
			table.sort(fields)
			table.insert(out, `{e.Kind} {e.Name} v={e.Value} [{table.concat(fields, ", ")}]`)
		end
		return table.concat(out, "\n")
	elseif action == "cleared" then
		-- ("cleared", nil, "Easy,Normal"): ilk oyuncunun bitirdiği zorluk modlarını ayarlar ("" = hiçbiri).
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data and type(extra) == "string" then
			data.ClearedDifficulties = if extra == "" then {} else string.split(extra, ",")
		end
		return data and data.ClearedDifficulties
	elseif action == "party" then
		-- ("party", 0, { From = userId, Action = "Invite", Target = userId }): isteği o oyuncudan gelmiş gibi işler.
		-- Studio'da tek gerçek oyuncu varken test için kullanılır (sahte oyuncu yaratılamaz).
		local from = game:GetService("Players"):GetPlayerByUserId(extra.From)
		if from then
			PartyService:HandleRequest(from, extra.Action, extra.Target)
		end
		local party = from and PartyService:GetParty(from)
		local members = {}
		for _, member in if party then party.Members else {} do
			table.insert(members, member.Name)
		end
		return { Leader = party and party.Leader.Name, Members = members }
	elseif action == "stat" then
		-- ("stat", miktar, "Kills"): başarım sayacına ekler (EndlessWave: en yüksek)
		local player = game:GetService("Players"):GetPlayers()[1]
		if player and type(extra) == "string" then
			AchievementService:AddStat(player, extra :: any, amount or 1)
		end
		local data = player and DataService:GetData(player)
		return data and data.Stats
	elseif action == "lbsubmit" or action == "lbkills" then
		-- ("lbsubmit", dalga, userId?) hayatta kalma tablosuna, ("lbkills", öldürme, userId?) öldürme
		-- tablosuna skor yaz (userId yoksa ilk oyuncu) ve tabloları yenile
		local player = game:GetService("Players"):GetPlayers()[1]
		local userId = if type(extra) == "number" then extra elseif player then player.UserId else 0
		local boardId = if action == "lbkills" then "Kills" else "Survival"
		local best = LeaderboardService:Submit(boardId, userId, amount or 1)
		LeaderboardService:Refresh()
		return best
	elseif action == "weekshift" then
		-- ("weekshift", n): haftayı n kaydırır (haftalık sıfırlama testi)
		return LeaderboardService:ShiftWeek(amount or 1)
	elseif action == "tutorial" then
		-- ("tutorial", 5): rehber adımını ayarla (5 = bitti; kısa ilk run'ı kapatmak için)
		local player = game:GetService("Players"):GetPlayers()[1]
		local data = player and DataService:GetData(player)
		if data then
			data.TutorialStep = amount or 5
		end
		return data ~= nil
	elseif action == "map" then
		-- ("map"): etkin harita ve parça sayıları; ("map", 0, "map_x"): oyuncunun lobi seçimi
		local player = game:GetService("Players"):GetPlayers()[1]
		if type(extra) == "string" and player then
			player:SetAttribute("SelectedMap", extra)
		end
		return MapService:GetStats()
	elseif action == "endless" then
		-- ("endless"): Endless Night'ı hemen başlatır; ("endless", 1): durumunu döndürür
		if amount == 1 then
			return MatchService:GetEndless()
		end
		return MatchService:StartEndless()
	elseif action == "runtime" then
		-- ("runtime", 175): run saatini ileri alır (boss zamanına atlamak için)
		SwarmService:SetRunTime(amount)
		return SwarmService:GetRunTime()
	elseif action == "bosses" then
		-- ("bosses", hasar?): canlı bosslar; hasar verilirse ilk bossa taban hasar uygulanır
		local bosses = SwarmService:GetBosses()
		if amount and amount > 0 and bosses[1] then
			SwarmService.Context.DealDamage(bosses[1], amount, { Owner = nil, SourceId = "debug" })
		end
		local list = {}
		for _, boss in bosses do
			local phase = boss.State.Pending and boss.State.Pending.Id or "-"
			table.insert(list, `{boss.TypeId} {math.floor(boss.Health)}/{boss.MaxHealth} saldırı:{phase}`)
		end
		return table.concat(list, "; ")
	elseif action == "reviverequest" then
		-- ilk oyuncu ReviveRequest göndermiş gibi: "Revived" | "Prompted" | "Unavailable" | "NotDead" | "Failed"
		local player = game:GetService("Players"):GetPlayers()[1]
		return player and MatchService:RequestRevive(player)
	elseif action == "revive" then
		-- ("revive", 0, userId?): oyuncuyu dirilt (yetki kontrolü yok)
		local player = if extra
			then game:GetService("Players"):GetPlayerByUserId(extra)
			else game:GetService("Players"):GetPlayers()[1]
		if player then
			MatchService:Revive(player)
		end
		return player and player:GetAttribute("OutOfRun")
	elseif action == "rungold" then
		-- Oyuncunun bu run'da şu ana kadar kazandığı altın
		local player = game:GetService("Players"):GetPlayers()[1]
		return player and MatchService:GetRunGold(player)
	elseif action == "endrun" then
		-- ("endrun", 0, "Victory" | "Defeat")
		MatchService:EndRun(if extra == "Defeat" then "Defeat" else "Victory")
		return true
	elseif action == "lobby" then
		-- Portal durumları ve sunucu rolü.
		return {
			Role = game:GetService("ReplicatedStorage"):GetAttribute("ServerRole"),
			Running = SwarmService.Running,
			Portals = LobbyService:GetPortals(),
		}
	elseif action == "training" then
		-- ("training"): ilk oyuncunun antrenman durumu; ("training", seviye, "weapon_x"): silah seç;
		-- ("training", Tier, "soul_x"): Soul seç
		local player = game:GetService("Players"):GetPlayers()[1]
		if player == nil then
			return nil
		end
		if type(extra) == "string" and Config.Souls[extra] then
			return TrainingService:SelectSoul(player, extra, amount or 1)
		elseif type(extra) == "string" then
			return TrainingService:Select(player, extra, amount or 1)
		end
		return TrainingService:GetState(player)
	elseif action == "playerstats" then
		-- Oyuncunun hesaplanmış statları ve kaynakları; karakterdeki WalkSpeed / MaxHealth.
		local player = game:GetService("Players"):GetPlayers()[1]
		if player == nil then
			return nil
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		return {
			Stats = StatService:Get(player),
			Cards = StatService:GetSource(player, "Cards"),
			Equipment = StatService:GetSource(player, "Equipment"),
			Soul = StatService:GetSource(player, "Soul"),
			Tree = StatService:GetSource(player, "Tree"),
			WalkSpeed = humanoid and humanoid.WalkSpeed,
			MaxHealth = humanoid and humanoid.MaxHealth,
		}
	elseif action == "soul" then
		-- ("soul", tier, "soul_crow_ninja") ; tier 0 = Soul'u çıkar
		local player = game:GetService("Players"):GetPlayers()[1]
		if player then
			StatService:SetSoul(player, if (amount or 0) > 0 then extra else nil, amount)
			-- Profilde de kuşan (aktif yetenek SoulService'in kuşanılan Soul'undan okunur).
			local data = DataService:GetData(player)
			if data and type(extra) == "string" and (amount or 0) > 0 then
				data.Souls[extra] = data.Souls[extra] or { Tier = amount }
				data.EquippedSoul = extra
			elseif data then
				data.EquippedSoul = nil
			end
		end
		return true
	elseif action == "equip" then
		-- ("equip", 0, { MoveSpeed = 1 }) : test için Equipment kaynağına doğrudan bonus yaz
		local player = game:GetService("Players"):GetPlayers()[1]
		if player then
			StatService:SetSource(player, "Equipment", extra)
		end
		return true
	elseif action == "offer" then
		local player = game:GetService("Players"):GetPlayers()[1]
		local offer = player and ProgressionService:GetOffer(player)
		local list = {}
		for _, option in offer or {} do
			table.insert(list, `{option.Kind}:{option.Id}`)
		end
		return table.concat(list, ", ")
	elseif action == "crittest" then
		-- Bir moba sahibi oyuncu olan n vuruş (taban 10) uygular, dağılımı döner; mobun canı geri yüklenir.
		local player = game:GetService("Players"):GetPlayers()[1]
		local mob = mobs[1]
		if player == nil or mob == nil then
			return nil
		end
		local saved = mob.Health
		mob.Health = math.huge
		local results: { [string]: number } = {}
		for _ = 1, amount or 1000 do
			local dealt = SwarmService.Context.DealDamage(mob, 10, { Owner = player, SourceId = "debug_crit" })
			local key = string.format("%.2f", dealt)
			results[key] = (results[key] or 0) + 1
		end
		mob.Health = saved
		return results
	end
	return nil
end
command.Parent = game:GetService("ServerStorage")

local hits: { Types.Mob } = {}
local auraTimer, reportTimer = 0, 0
local lastCount = 0

RunService.Heartbeat:Connect(function(dt)
	if not SwarmService.Running then
		return
	end
	local mobs, count = SwarmService:GetActiveMobs()

	if showView then
		for i = 1, count do
			local mob = mobs[i]
			local config = Config.Units[mob.TypeId]
			local size = config.HitboxRadius * 2
			local part = parts[i]
			if part.Size.X ~= size then
				part.Size = Vector3.one * size
			end
			local color = COLORS[mob.TypeId]
			if color and part.Color ~= color then
				part.Color = color
			end
			-- Oyuncu kök parçası yerden ~3 stud yukarıda; küpü yere oturt.
			local p = mob.Position
			cframes[i] = CFrame.new(p.X, p.Y - 3 + size / 2, p.Z)
		end
		for i = count + 1, lastCount do
			cframes[i] = HIDDEN
		end
		local n = math.max(count, lastCount)
		workspace:BulkMoveTo(
			table.move(parts, 1, n, 1, {}),
			table.move(cframes, 1, n, 1, {}),
			Enum.BulkMoveMode.FireCFrameChanged
		)
		lastCount = count
	end

	if useAura then
		auraTimer += dt
		if auraTimer >= AURA_INTERVAL then
			auraTimer = 0
			local ctx = SwarmService.Context
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local n = ctx.FindMobsInRadius(pos, AURA_RADIUS, hits)
					for i = 1, n do
						ctx.DealDamage(hits[i], AURA_DAMAGE, { Owner = player, SourceId = "debug_aura" })
					end
				end
			end
		end
	end

	reportTimer += dt
	if reportTimer >= REPORT_INTERVAL then
		reportTimer = 0
		local perf = SwarmService:TakePerf()
		print(
			string.format(
				"[Swarm] %d mob, %d mermi | tick ort %.2f ms, en kötü %.2f ms (%d tick) | doğan %d, havuzdan yeniden %d | ağ %.1f KB/sn/oyuncu",
				perf.ActiveMobs,
				perf.ActiveProjectiles,
				perf.TickAvgMs,
				perf.TickMaxMs,
				perf.Ticks,
				perf.Spawned,
				perf.Reused,
				perf.BytesSent / 1024 / math.max(perf.Ticks / Config.Swarm.TickRate, 1e-3)
			)
		)
	end
end)
