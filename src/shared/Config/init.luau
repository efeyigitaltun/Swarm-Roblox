--!strict
-- Config kayıt defteri: klasördeki tüm içerik modüllerini ID'leriyle yükler ve doğrular.
-- Adı "_" ile başlayan modüller (şablonlar) atlanır.
-- Hatalı bir Config oyunu açılışta durdurur: hata mesajı hangi dosyanın neden bozuk olduğunu söyler.
local Types = require(script.Parent.Types)

-- Chest nadirlikleri (Uncommon yok; docs/art-style.md).
local RARITIES = { Common = true, Rare = true, Epic = true, Legendary = true, Mythic = true }
-- Run kartı, Soul ve Gacha nadirlikleri: Uncommon da var (plan F1-5).
local CARD_RARITIES = { Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true, Mythic = true }

local function fail(id: string, message: string): never
	error(`[Config] {id}: {message}`, 0)
end

local function loadFolder(folder: Instance, prefix: string): { [string]: any }
	local registry: { [string]: any } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 1) ~= "_" then
			local data = (require :: any)(child)
			if type(data) ~= "table" then
				fail(child.Name, "modül tablo döndürmeli")
			end
			if data.Id ~= child.Name then
				fail(child.Name, `Id ("{data.Id}") dosya adıyla aynı olmalı`)
			end
			if string.sub(data.Id, 1, #prefix) ~= prefix then
				fail(data.Id, `ID "{prefix}" ile başlamalı`)
			end
			if registry[data.Id] ~= nil then
				fail(data.Id, "tekrarlanan ID")
			end
			registry[data.Id] = data
		end
	end
	return registry
end

local function validateWeapon(w: Types.WeaponConfig)
	if not CARD_RARITIES[w.Rarity] then
		fail(w.Id, `Rarity "{tostring(w.Rarity)}" geçersiz (Common, Uncommon, Rare, Epic, Legendary, Mythic)`)
	end
	if #w.Levels ~= w.MaxLevel then
		fail(w.Id, `Levels uzunluğu ({#w.Levels}) MaxLevel ({w.MaxLevel}) ile aynı olmalı`)
	end
	for i, level in w.Levels do
		if level.Cooldown <= 0 then
			fail(w.Id, `Levels[{i}].Cooldown 0'dan büyük olmalı`)
		end
		if level.Projectiles < 1 then
			fail(w.Id, `Levels[{i}].Projectiles en az 1 olmalı`)
		end
	end
end

local function validateSoul(s: Types.SoulConfig)
	if not CARD_RARITIES[s.Rarity] then
		fail(s.Id, `geçersiz Rarity "{s.Rarity}"`)
	end
	for _, ability in { s.Skill, s.Ultimate } do
		if ability.Cooldown <= 0 and not ability.OncePerRun then
			fail(s.Id, "yeteneğin Cooldown'ı 0'dan büyük olmalı")
		end
	end
	if #s.Tiers ~= #s.ShardCostPerTier then
		fail(s.Id, "Tiers ve ShardCostPerTier aynı uzunlukta olmalı")
	end
end

local function validatePassive(p: Types.PassiveCardConfig)
	if p.MaxLevel and p.MaxLevel < 1 then
		fail(p.Id, "MaxLevel en az 1 olmalı")
	end
	if next(p.StatPerLevel) == nil then
		fail(p.Id, "StatPerLevel boş olamaz")
	end
end

local function validateMob(m: Types.MobConfig)
	if m.MaxHealth <= 0 or m.HitboxRadius <= 0 then
		fail(m.Id, "MaxHealth ve HitboxRadius 0'dan büyük olmalı")
	end
end

local validatePhases: (b: Types.BossConfig, phases: { Types.BossPhase }, attackIds: { [string]: boolean }, label: string) -> ()

local function validateBoss(b: Types.BossConfig)
	if b.Kind ~= "MidBoss" and b.Kind ~= "MainBoss" then
		fail(b.Id, `geçersiz Kind "{b.Kind}"`)
	end
	local attackIds: { [string]: boolean } = {}
	for _, attack in b.Attacks do
		attackIds[attack.Id] = true
	end
	for _, attack in b.Attacks do
		if attack.FollowUp ~= nil and (attack.FollowUp == attack.Id or not attackIds[attack.FollowUp]) then
			fail(b.Id, `"{attack.Id}" FollowUp bilinmeyen bir saldırı ya da kendisi: "{attack.FollowUp}"`)
		end
		local shape = attack.Shape
		if shape ~= nil and shape ~= "Circle" and shape ~= "Line" and shape ~= "Cone" then
			fail(b.Id, `"{attack.Id}" geçersiz Shape "{shape}"`)
		end
		if attack.Telegraph < 0.6 then
			fail(b.Id, `"{attack.Id}" Telegraph en az 0.6 sn olmalı (okunabilir uyarı)`)
		end
		if attack.Hits ~= nil and (attack.Hits < 1 or attack.Hits % 1 ~= 0) then
			fail(b.Id, `"{attack.Id}" Hits pozitif tam sayı olmalı`)
		end
		if attack.DashSpeed ~= nil and attack.DashSpeed <= 0 then
			fail(b.Id, `"{attack.Id}" DashSpeed pozitif olmalı`)
		end
		if attack.MoveMultiplier ~= nil and (attack.MoveMultiplier <= 0 or attack.MoveMultiplier > 1) then
			fail(b.Id, `"{attack.Id}" MoveMultiplier 0'dan büyük, en fazla 1 olmalı`)
		end
		if
			(attack.ProjectileSpeed ~= nil and attack.ProjectileSpeed <= 0)
			or (attack.ProjectileRange ~= nil and attack.ProjectileRange <= 0)
		then
			fail(b.Id, `"{attack.Id}" ProjectileSpeed ve ProjectileRange pozitif olmalı`)
		end
		if attack.Recovery ~= nil and attack.Recovery < 0 then
			fail(b.Id, `"{attack.Id}" Recovery negatif olamaz`)
		end
		if attack.Stun ~= nil and (attack.Stun < 0 or attack.Stun > 3) then
			fail(b.Id, `"{attack.Id}" Stun 0 ile 3 sn arasında olmalı`)
		end
		if attack.LeapTime ~= nil then
			if attack.LeapTime <= 0 or attack.LeapTime >= attack.Telegraph then
				fail(b.Id, `"{attack.Id}" LeapTime 0 ile Telegraph arasında olmalı`)
			end
			if attack.Width == nil or attack.Width <= 0 then
				fail(b.Id, `"{attack.Id}" zıplama saldırısına iniş yarıçapı (Width) gerekli`)
			end
		end
	end
	local regen = b.Regen
	if regen then
		if regen.Rate < 0 or regen.FastMultiplier < 0 or regen.Window <= 0 or regen.PauseTime < 0 then
			fail(b.Id, "Regen değerleri negatif olamaz, Window 0'dan büyük olmalı")
		end
		if regen.MaxPerPhase < 0 or regen.MaxPerPhase > 1 then
			fail(b.Id, "Regen.MaxPerPhase 0 ile 1 arasında olmalı")
		end
	end
	validatePhases(b, b.Phases, attackIds, "Phases")
	for mode, override in b.DifficultyOverrides or {} do
		for attackId, patch in override.Attacks or {} do
			if not attackIds[attackId] then
				fail(b.Id, `DifficultyOverrides.{mode} bilinmeyen saldırı "{attackId}"`)
			end
			if patch.Telegraph ~= nil and patch.Telegraph < 0.6 then
				fail(b.Id, `DifficultyOverrides.{mode}.{attackId} Telegraph en az 0.6 sn olmalı`)
			end
			if patch.Hits ~= nil and (patch.Hits < 1 or patch.Hits % 1 ~= 0) then
				fail(b.Id, `DifficultyOverrides.{mode}.{attackId} Hits pozitif tam sayı olmalı`)
			end
		end
		if override.Phases then
			validatePhases(b, override.Phases, attackIds, `DifficultyOverrides.{mode}.Phases`)
		end
	end
end

validatePhases = function(
	b: Types.BossConfig,
	phases: { Types.BossPhase },
	attackIds: { [string]: boolean },
	label: string
)
	if #phases == 0 or phases[1].HealthPercent ~= 1 then
		fail(b.Id, `{label} ilk fazın HealthPercent'i 1 olmalı`)
	end
	local previous = math.huge
	for i, phase in phases do
		if phase.HealthPercent >= previous then
			fail(b.Id, `{label} HealthPercent'e göre azalan sırada olmalı`)
		end
		previous = phase.HealthPercent
		if phase.EnterAttack ~= nil and not attackIds[phase.EnterAttack] then
			fail(b.Id, `{label}[{i}] bilinmeyen EnterAttack "{phase.EnterAttack}"`)
		end
		if phase.EnterInvulnerable ~= nil and phase.EnterInvulnerable < 0 then
			fail(b.Id, `{label}[{i}] EnterInvulnerable negatif olamaz`)
		end
		if phase.CooldownMultiplier ~= nil and phase.CooldownMultiplier <= 0 then
			fail(b.Id, `{label}[{i}] CooldownMultiplier pozitif olmalı`)
		end
		for _, attackId in phase.Attacks do
			if not attackIds[attackId] then
				fail(b.Id, `{label}[{i}] bilinmeyen saldırı "{attackId}"`)
			end
		end
	end
end

local Weapons = loadFolder(script.Weapons, "weapon_") :: { [string]: Types.WeaponConfig }
local Passives = loadFolder(script.Passives, "passive_") :: { [string]: Types.PassiveCardConfig }
local Souls = loadFolder(script.Souls, "soul_") :: { [string]: Types.SoulConfig }
local Items = loadFolder(script.Items, "item_") :: { [string]: Types.ItemConfig }
local Mobs = loadFolder(script.Mobs, "mob_") :: { [string]: Types.MobConfig }
local Bosses = loadFolder(script.Bosses, "boss_") :: { [string]: Types.BossConfig }
local Waves = loadFolder(script.Waves, "waves_") :: { [string]: Types.WaveSetConfig }
local Swarm = require(script.Swarm) :: Types.SwarmSettings
local PlayerStats = require(script.PlayerStats) :: Types.Stats
local Visuals = require(script.Visuals) :: Types.VisualSettings
local Progression = require(script.Progression) :: Types.ProgressionSettings
local StatRules = require(script.StatRules) :: Types.StatRules
local Lobby = require(script.Lobby) :: Types.LobbySettings
local Account = require(script.Account) :: Types.AccountSettings
local Difficulty = require(script.Difficulty) :: Types.DifficultySettings
local Security = require(script.Security) :: Types.SecuritySettings
local Gacha = require(script.Gacha) :: Types.GachaSettings
local Chests = require(script.Chests) :: Types.ChestSettings
local Equipment = require(script.Equipment) :: Types.EquipmentSettings
local PassiveTreeRaw = require(script.PassiveTree) :: Types.PassiveTreeConfig
local Shop = require(script.Shop) :: Types.ShopSettings
local Onboarding = require(script.Onboarding) :: Types.OnboardingSettings
local EndlessNight = require(script.EndlessNight) :: Types.EndlessSettings
local Maps = require(script.Maps) :: Types.MapSettings
local Skies = require(script.Skies) :: Types.SkySettings
local MapEffects = require(script.MapEffects) :: Types.MapEffectSettings
local Leaderboard = require(script.Leaderboard) :: Types.LeaderboardSettings
local ErrorLog = require(script.ErrorLog) :: Types.ErrorLogSettings
local Achievements = require(script.Achievements) :: Types.AchievementSettings
local Daily = require(script.Daily) :: Types.DailySettings
local Community = require(script.Community) :: Types.CommunitySettings
local DamageNumbers = require(script.DamageNumbers) :: Types.DamageNumberSettings
local Sounds = require(script.Sounds) :: Types.SoundSettings
local Music = require(script.Music) :: Types.MusicSettings
local BossCinematics = require(script.BossCinematics) :: Types.BossCinematicSettings
local Training = require(script.Training) :: Types.TrainingSettings
local Settings = require(script.Settings) :: Types.PlayerSettingsConfig

for _, w in Weapons do
	validateWeapon(w)
	if w.EvolvesInto and not Weapons[w.EvolvesInto] then
		fail(w.Id, `EvolvesInto "{w.EvolvesInto}" diye bir silah yok`)
	end
	if w.EvolvesInto and Weapons[w.EvolvesInto] and not Weapons[w.EvolvesInto].IsEvolution then
		fail(w.Id, `EvolvesInto "{w.EvolvesInto}" silahında IsEvolution = true olmalı`)
	end
	-- Toplam seviye WeaponMaxLevel'i geçemez. Evrimin 1. seviyesi evrim adımıdır (numara almaz): evrimler
	-- tek seviyeli (MaxLevel = 1) olduğu için kunai 6 + fırtına 1 - 1 = 6.
	local total = w.MaxLevel
	if w.EvolvesInto and Weapons[w.EvolvesInto] then
		total += Weapons[w.EvolvesInto].MaxLevel - 1
	end
	if not w.IsEvolution and total > Progression.WeaponMaxLevel then
		fail(
			w.Id,
			`toplam seviye ({total}, evrim dahil) Progression.WeaponMaxLevel'ı ({Progression.WeaponMaxLevel}) geçiyor`
		)
	end
end
for _, p in Passives do
	validatePassive(p)
end
for _, s in Souls do
	validateSoul(s)
end
for _, m in Mobs do
	validateMob(m)
end
for _, b in Bosses do
	validateBoss(b)
end
for _, waveSet in Waves do
	local lastTime = -math.huge
	for i, spawn in waveSet.Bosses or {} do
		if Bosses[spawn.BossId] == nil then
			fail(waveSet.Id, `Bosses[{i}] bilinmeyen boss "{spawn.BossId}"`)
		end
		if spawn.Time < lastTime or spawn.Time < 0 then
			fail(waveSet.Id, "Bosses Time'a göre artan sırada ve 0 veya büyük olmalı")
		end
		lastTime = spawn.Time
	end
	for i, wave in waveSet.Waves do
		if wave.EndTime <= wave.StartTime then
			fail(waveSet.Id, `Waves[{i}] EndTime StartTime'dan büyük olmalı`)
		end
		if #wave.Mobs == 0 then
			fail(waveSet.Id, `Waves[{i}] en az bir mob içermeli`)
		end
		for _, entry in wave.Mobs do
			if Mobs[entry.MobId] == nil then
				fail(waveSet.Id, `Waves[{i}] bilinmeyen mob "{entry.MobId}"`)
			end
			if entry.Weight <= 0 then
				fail(waveSet.Id, `Waves[{i}] "{entry.MobId}" Weight 0'dan büyük olmalı`)
			end
		end
	end
end
if Waves[Swarm.DefaultWaveSet] == nil then
	fail("Swarm", `DefaultWaveSet "{Swarm.DefaultWaveSet}" diye bir dalga tablosu yok`)
end
for _, m in Mobs do
	if m.HitboxRadius * 2 > Swarm.GridCellSize then
		fail(m.Id, `Hitbox çapı ({m.HitboxRadius * 2}) Swarm.GridCellSize'dan ({Swarm.GridCellSize}) büyük olamaz`)
	end
end
if Swarm.SeparationIterations < 0 or Swarm.SeparationIterations % 1 ~= 0 then
	fail("Swarm", "SeparationIterations 0 veya pozitif tam sayı olmalı")
end
if Swarm.SeparationStrength < 0 or Swarm.SeparationStrength > 1 then
	fail("Swarm", "SeparationStrength 0 ile 1 arasında olmalı")
end
if Swarm.MaxRenderedMobs < 1 or Swarm.MaxRenderedMobs % 1 ~= 0 then
	fail("Swarm", "MaxRenderedMobs pozitif tam sayı olmalı")
end
if Swarm.RenderRefreshInterval <= 0 then
	fail("Swarm", "RenderRefreshInterval 0'dan büyük olmalı")
end
if Swarm.MaxAnimatedLargeMobs < 0 or Swarm.MaxAnimatedLargeMobs % 1 ~= 0 then
	fail("Swarm", "MaxAnimatedLargeMobs 0 veya pozitif tam sayı olmalı")
end
if Swarm.LargeMobHeight <= 0 or Swarm.LargeAnimationDistance <= 0 or Swarm.InterpolationSnapDistance <= 0 then
	fail("Swarm", "LargeMobHeight, LargeAnimationDistance ve InterpolationSnapDistance 0'dan büyük olmalı")
end
for listName, list in { Caps = StatRules.Caps, Floors = StatRules.Floors } do
	for stat in list do
		if (PlayerStats :: any)[stat] == nil then
			fail("StatRules", `{listName}: bilinmeyen stat "{stat}" (PlayerStats'ta yok)`)
		end
	end
end
for stat, cap in StatRules.Caps do
	local floor = StatRules.Floors[stat]
	if floor and floor > cap then
		fail("StatRules", `{stat}: taban ({floor}) tavandan ({cap}) büyük olamaz`)
	end
end
if StatRules.BaseWalkSpeed <= 0 then
	fail("StatRules", "BaseWalkSpeed 0'dan büyük olmalı")
end
if Lobby.WalkSpeed <= 0 then
	fail("Lobby", "WalkSpeed 0'dan büyük olmalı")
end
if #Lobby.Portals == 0 then
	fail("Lobby", "en az bir portal olmalı")
end
if Lobby.MaxPlayers < 1 or Lobby.MaxPlayers > 4 or Lobby.MinPlayers < 1 or Lobby.MinPlayers > Lobby.MaxPlayers then
	fail("Lobby", "1 <= MinPlayers <= MaxPlayers <= 4 olmalı")
end
if Lobby.FullCountdown > Lobby.Countdown or Lobby.FullCountdown < 0 then
	fail("Lobby", "0 <= FullCountdown <= Countdown olmalı")
end
for _, weaponId in Account.StartingWeapons do
	local weapon = Weapons[weaponId]
	if weapon == nil then
		fail("Account", `StartingWeapons: bilinmeyen silah "{weaponId}"`)
	elseif weapon.IsEvolution then
		fail("Account", `StartingWeapons: evrim silahı başlangıçta verilemez ({weaponId})`)
	end
end
if table.find(Account.StartingWeapons, Account.StartingEquippedWeapon) == nil then
	fail("Account", "StartingEquippedWeapon, StartingWeapons içinde olmalı")
end
if Account.MaxItems < 1 then
	fail("Account", "MaxItems 1'den küçük olamaz")
end
local function validateBonuses(id: string, bonuses: Types.StatBonuses)
	for stat in bonuses do
		if (PlayerStats :: any)[stat] == nil then
			fail(id, `bilinmeyen stat "{stat}"`)
		end
	end
end
for _, p in Passives do
	validateBonuses(p.Id, p.StatPerLevel)
end
for _, s in Souls do
	for _, tier in s.Tiers do
		validateBonuses(s.Id, tier)
	end
end
for rarity in CARD_RARITIES do
	if
		(Progression.RarityWeights :: any)[rarity] == nil
		or (Progression.RarityBonusMultiplier :: any)[rarity] == nil
	then
		fail("Progression", `RarityWeights ve RarityBonusMultiplier "{rarity}" içermeli`)
	end
	if (Progression.RarityWeights :: any)[rarity] < 0 then
		fail("Progression", `RarityWeights.{rarity} negatif olamaz`)
	end
end
if Progression.EarlyWeaponGuaranteeLevels < 0 or Progression.EarlyWeaponGuaranteeLevels % 1 ~= 0 then
	fail("Progression", "EarlyWeaponGuaranteeLevels 0 ya da pozitif tam sayı olmalı")
end
if #Progression.FirstEvoUpgradeChance == 0 then
	fail("Progression", "FirstEvoUpgradeChance en az bir değer içermeli")
end
for slots, chance in Progression.FirstEvoUpgradeChance do
	if chance < 0 or chance > 1 then
		fail("Progression", `FirstEvoUpgradeChance[{slots}] 0 ile 1 arasında olmalı`)
	end
end
if Progression.EarlyUpgradeWeaponWeight <= 0 then
	fail("Progression", "EarlyUpgradeWeaponWeight 0'dan büyük olmalı")
end
if Progression.EarlyEvolvedLevels < 0 or Progression.EarlyEvolvedUpgradeMultiplier < 0 then
	fail("Progression", "EarlyEvolvedLevels ve EarlyEvolvedUpgradeMultiplier negatif olamaz")
end
if Progression.XpBase <= 0 or Progression.XpPerLevel < 0 then
	fail("Progression", "XpBase 0'dan büyük, XpPerLevel 0 veya büyük olmalı")
end
if Progression.CardOptions < 1 or Progression.CardOptions % 1 ~= 0 then
	fail("Progression", "CardOptions pozitif tam sayı olmalı")
end
if Progression.NewWeaponWeight <= 0 or Progression.UpgradeWeaponWeight <= 0 then
	fail("Progression", "NewWeaponWeight ve UpgradeWeaponWeight 0'dan büyük olmalı")
end
if Progression.PickTimeout <= 0 then
	fail("Progression", "PickTimeout 0'dan büyük olmalı")
end
if Progression.EvolveSceneTime < 2 then
	fail("Progression", "EvolveSceneTime en az 2 olmalı (sahnedeki patlama 1,6. saniyede)")
end
if Progression.MaxOrbs < 1 or Progression.MaxOrbs > 65535 or Progression.MaxOrbs % 1 ~= 0 then
	fail("Progression", "MaxOrbs 1 ile 65535 arasında tam sayı olmalı")
end
for listName, list in { Projectiles = Visuals.Projectiles, Effects = Visuals.Effects } do
	local seen: { [string]: boolean } = {}
	if #list > 255 then
		fail("Visuals", `{listName} en fazla 255 ad içerebilir`)
	end
	for _, name in list do
		if seen[name] then
			fail("Visuals", `{listName} içinde tekrarlanan ad "{name}"`)
		end
		seen[name] = true
	end
end
if Swarm.MaxProjectiles < 1 or Swarm.MaxProjectiles % 1 ~= 0 or Swarm.MaxProjectiles > 65535 then
	fail("Swarm", "MaxProjectiles 1 ile 65535 arasında tam sayı olmalı")
end
if Weapons[Swarm.DefaultWeapon] == nil then
	fail("Swarm", `DefaultWeapon "{Swarm.DefaultWeapon}" diye bir silah yok`)
end
for name, list in Swarm.PlayerScaling :: any do
	if #list ~= 4 then
		fail("Swarm", `PlayerScaling.{name} 4 elemanlı olmalı (1-4 oyuncu)`)
	end
	for _, value in list do
		if value <= 0 then
			fail("Swarm", `PlayerScaling.{name} değerleri 0'dan büyük olmalı`)
		end
	end
end
if Swarm.SpawnRadiusMax < Swarm.SpawnRadiusMin then
	fail("Swarm", "SpawnRadiusMax, SpawnRadiusMin'den küçük olamaz")
end
if Swarm.SpawnSafeDistance < 0 or Swarm.SpawnSafeDistance > Swarm.SpawnRadiusMin then
	fail("Swarm", "SpawnSafeDistance 0 ile SpawnRadiusMin arasında olmalı")
end
if Swarm.SpawnContactGrace < 0 then
	fail("Swarm", "SpawnContactGrace negatif olamaz")
end

for name, limit in Security.Remotes do
	if limit.Rate <= 0 or limit.Burst < 1 then
		fail("Security", `{name}: Rate > 0 ve Burst >= 1 olmalı`)
	end
end
if Security.SpeedCheckInterval <= 0 or Security.SpeedTolerance < 1 or Security.SpeedStrikes < 1 then
	fail("Security", "SpeedCheckInterval > 0, SpeedTolerance >= 1, SpeedStrikes >= 1 olmalı")
end
for source, points in Chests.Sources do
	if points < 0 then
		fail("Chests", `Sources.{source} negatif olamaz`)
	end
end
local chestWeight = 0
for id, chest in Chests.Types do
	if chest.Id ~= id or string.sub(id, 1, 6) ~= "chest_" then
		fail("Chests", `{id}: Id anahtarla aynı olmalı ve "chest_" ile başlamalı`)
	end
	if not RARITIES[chest.Rarity] or chest.Weight < 0 then
		fail("Chests", `{id}: geçersiz nadirlik ya da ağırlık`)
	end
	chestWeight += chest.Weight
end
if chestWeight <= 0 then
	fail("Chests", "ağırlıkların toplamı 0'dan büyük olmalı")
end
for _, rarity in { "Common", "Rare", "Epic", "Legendary", "Mythic" } do
	for _, field in { "StatsPerRarity", "RarityPower", "SellGold" } do
		local value = (Equipment :: any)[field][rarity]
		if type(value) ~= "number" or value < 0 then
			fail("Equipment", `{field}.{rarity} eksik ya da negatif`)
		end
	end
	if type(Equipment.UpgradeCost.Rarity[rarity]) ~= "number" then
		fail("Equipment", `UpgradeCost.Rarity.{rarity} eksik`)
	end
end
if Equipment.MaxLevel < 1 or Equipment.UpgradeCost.Base < 1 or Equipment.UpgradeCost.Growth < 1 then
	fail("Equipment", "MaxLevel, UpgradeCost.Base ve UpgradeCost.Growth en az 1 olmalı")
end
for stat, range in Equipment.StatRanges do
	if range.Min > range.Max then
		fail("Equipment", `StatRanges.{stat}: Min > Max`)
	end
end
for rarity, copies in Equipment.Copies do
	if #copies ~= Equipment.MaxLevel - 1 then
		fail("Equipment", `Copies.{rarity} MaxLevel - 1 ({Equipment.MaxLevel - 1}) değer olmalı`)
	end
end
local dropWeapons: { [string]: boolean } = {}
for id, weapon in Weapons do
	if not weapon.IsEvolution then
		dropWeapons[weapon.Rarity] = true
		if
			Equipment.Copies[weapon.Rarity] == nil
			or Equipment.Weapons.CostRarity[weapon.Rarity] == nil
			or Equipment.Weapons.CopyGold[weapon.Rarity] == nil
		then
			fail(id, `Config/Equipment Copies, Weapons.CostRarity ya da CopyGold'da {weapon.Rarity} eksik`)
		end
	end
end
local CHEST_WEAPON_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local ITEM_RARITIES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
local itemsPerRarity: { [string]: number } = {}
for _, item in Items do
	if not item.Retired then
		if item.Rarity == nil or Equipment.RarityPower[item.Rarity] == nil then
			fail(item.Id, "geçerli bir Rarity gerekli")
		end
		itemsPerRarity[item.Rarity :: string] = (itemsPerRarity[item.Rarity :: string] or 0) + 1
		if (item.ModelName ~= nil) ~= (table.find(Equipment.VisibleSlots, item.Slot) ~= nil) then
			fail(item.Id, "ModelName sadece ve her zaman Config/Equipment VisibleSlots yuvalarında yazılmalı")
		end
	end
	if table.find(Equipment.Slots, item.Slot) == nil then
		fail(item.Id, `Slot "{item.Slot}" Config/Equipment Slots'ta yok`)
	end
	if #item.StatPool == 0 then
		fail(item.Id, "StatPool boş olamaz")
	end
	for _, stat in item.StatPool do
		if Equipment.StatRanges[stat] == nil then
			fail(item.Id, `StatPool'daki "{stat}" için Config/Equipment StatRanges'te aralık yok`)
		end
	end
end
for id, chest in Chests.Types do
	local rank = table.find(ITEM_RARITIES, chest.Rarity) or 0
	if itemsPerRarity[chest.Rarity] == nil then
		fail(id, `{chest.Rarity} nadirliğinde item yok (Config/Items)`)
	end
	if #chest.Weapon.Chances == 0 or next(chest.Weapon.Rarities) == nil then
		fail(id, "Weapon.Chances ve Weapon.Rarities boş olamaz")
	end
	for i, chance in chest.Weapon.Chances do
		if chance <= 0 or chance > (chest.Weapon.Chances[i - 1] or 1) then
			fail(id, "Weapon.Chances 0-1 arası olmalı ve artmamalı")
		end
	end
	for rarity, weight in chest.Weapon.Rarities do
		if (table.find(CHEST_WEAPON_ORDER, rarity) or 0) > (table.find(CHEST_WEAPON_ORDER, chest.Rarity) or 0) then
			fail(id, `Weapon.Rarities.{rarity}: sandığın kendi nadirliğinin üstünde silah çıkamaz`)
		end
		if not dropWeapons[rarity] or weight <= 0 then
			fail(id, `Weapon.Rarities.{rarity}: bu nadirlikte silah yok ya da ağırlık 0`)
		end
	end
	for rarity, chance in chest.Bonus or {} do
		local bonusRank = table.find(ITEM_RARITIES, rarity)
		if bonusRank == nil or bonusRank > rank or itemsPerRarity[rarity] == nil or chance < 0 or chance > 1 then
			fail(id, `Bonus.{rarity}: üst nadirlik olamaz, item'ı olmalı, şans 0..1 olmalı`)
		end
	end
end
-- Pasif ağaç: dallar düğümlere açılır (her kademe bir düğüm), konumlar yönden hesaplanır. Düğümler bitişik
-- altıgendir; Column yarım altıgen sayılır: yandaki komşu ±2, üst/alt satırdaki komşu ±1. Dik kollar (Up/Down)
-- bu yüzden zikzak iner: tek kademeler yarım altıgen solda.
local TREE_STEPS: { [string]: Vector2 } = {
	Left = Vector2.new(-2, 0),
	Right = Vector2.new(2, 0),
	Up = Vector2.new(0, -1),
	Down = Vector2.new(0, 1),
	UpLeft = Vector2.new(-1, -1),
	UpRight = Vector2.new(1, -1),
	DownLeft = Vector2.new(-1, 1),
	DownRight = Vector2.new(1, 1),
}
local treeNodes: { Types.PassiveTreeNode } = {}
local treeSeen: { [string]: boolean } = {}
local treeCells: { [string]: string } = { ["0,0"] = "Yetenek Ağacı (orta)" }
local branchNodes: { [string]: { Types.PassiveTreeNode } } = {}
local function treeCost(branch: Types.PassiveTreeBranch, tier: number): number
	local costs = branch.Costs
	if costs then
		return costs[tier] or costs[#costs]
	end
	local raw = branch.BaseCost * branch.CostGrowth ^ (tier - 1)
	local step = if raw >= 1000 then 50 else 10
	return math.max(math.floor(raw / step + 0.5) * step, 0)
end
for _, branch in PassiveTreeRaw.Branches do
	local key = branch.Key
	if branchNodes[key] or string.find(key, "^[a-z0-9_]+$") == nil then
		fail(`tree:{key}`, "dal Key'i tekil ve küçük harf/rakam/_ olmalı")
	end
	if TREE_STEPS[branch.Direction] == nil then
		fail(`tree:{key}`, `bilinmeyen Direction "{branch.Direction}"`)
	end
	local step = TREE_STEPS[branch.Direction] :: Vector2
	if branch.Tiers < 1 or branch.Tiers % 1 ~= 0 then
		fail(`tree:{key}`, "Tiers 1 ya da daha büyük tam sayı olmalı")
	end
	if branch.Costs and #branch.Costs < branch.Tiers then
		fail(`tree:{key}`, `Costs'ta {branch.Tiers} kademe için fiyat olmalı`)
	end
	for stat in branch.Stats or {} do
		if (PlayerStats :: any)[stat] == nil then
			fail(`tree:{key}`, `bilinmeyen stat "{stat}"`)
		end
	end
	local vertical = branch.Direction == "Up" or branch.Direction == "Down"
	local firstStep = step
	if branch.FirstStep then
		firstStep = TREE_STEPS[branch.FirstStep] or step
	end
	local origin = Vector2.zero
	local parentId: string? = nil
	if branch.From then
		local parent = branchNodes[branch.From]
		local fromNode = parent and parent[branch.FromTier or 1]
		if fromNode == nil then
			fail(`tree:{key}`, `From "{branch.From}" kademe {branch.FromTier or 1} yok ya da o dal listede sonra`)
		end
		local from = fromNode :: Types.PassiveTreeNode
		origin = Vector2.new(from.Column, from.Row)
		parentId = from.Id
	end
	local list: { Types.PassiveTreeNode } = {}
	branchNodes[key] = list
	for tier = 1, branch.Tiers do
		local id = (branch.Ids and branch.Ids[tier]) or `node_{key}_{tier}`
		local requires: { string } = {}
		if tier > 1 then
			table.insert(requires, list[tier - 1].Id)
		elseif parentId then
			table.insert(requires, parentId)
		end
		local position = if vertical
			then origin + step * tier - Vector2.new(tier % 2, 0)
			else origin + firstStep + step * (tier - 1)
		local node: Types.PassiveTreeNode = {
			Id = id,
			NameKey = branch.NameKey,
			Branch = key,
			Tier = tier,
			Number = tier + (branch.NumberOffset or 0),
			Cost = treeCost(branch, tier),
			Requires = requires,
			Column = position.X,
			Row = position.Y,
			Stats = branch.Stats,
			Perks = branch.Perks,
			WeaponSlots = branch.WeaponSlots,
			SoulSlots = branch.SoulSlots,
		}
		if string.sub(id, 1, 5) ~= "node_" or treeSeen[id] then
			fail(id, `düğüm ID'si "node_" ile başlamalı ve tekil olmalı`)
		end
		if node.Cost < 0 then
			fail(id, "Cost negatif olamaz")
		end
		local cell = `{node.Column},{node.Row}`
		if treeCells[cell] then
			fail(
				id,
				`{treeCells[cell]} ile aynı yerde (Column {node.Column}, Row {node.Row}); dalın yönünü ya da FromTier'ı değiştirin`
			)
		end
		treeSeen[id] = true
		treeCells[cell] = id
		table.insert(list, node)
		table.insert(treeNodes, node)
	end
end
local PassiveTree: Types.PassiveTreeSettings = {
	Branches = PassiveTreeRaw.Branches,
	MaxSoulSlots = PassiveTreeRaw.MaxSoulSlots,
	OfflineMaxHours = PassiveTreeRaw.OfflineMaxHours,
	OfflineMinMinutes = PassiveTreeRaw.OfflineMinMinutes,
	Nodes = treeNodes,
}
local shopKeys: { [string]: boolean } = {}
local shopIds: { [number]: string } = {}
for _, product in Shop.Products do
	if shopKeys[product.Key] then
		fail("Shop", `tekrarlanan Key "{product.Key}"`)
	end
	if product.Requires and not shopKeys[product.Requires] then
		fail("Shop", `{product.Key}: Requires "{product.Requires}" yok ya da listede bundan sonra`)
	end
	for chestId in product.Grant.Chests or {} do
		if Chests.Types[chestId] == nil then
			fail("Shop", `{product.Key}: "{chestId}" diye bir chest tipi yok`)
		end
	end
	if product.ProductId ~= 0 then
		if shopIds[product.ProductId] then
			fail("Shop", `{product.Key}: ProductId {shopIds[product.ProductId]} ile aynı`)
		end
		shopIds[product.ProductId] = product.Key
	end
	shopKeys[product.Key] = true
end
local reviveProduct = nil
for _, product in Shop.Products do
	if product.Key == Shop.ReviveProduct then
		reviveProduct = product
	end
end
if reviveProduct == nil or (reviveProduct.Grant.ReviveStones or 0) <= 0 then
	fail("Shop", `ReviveProduct "{Shop.ReviveProduct}" yok ya da ReviveStones vermiyor`)
end
local passKeys: { [string]: boolean } = {}
for _, pass in Shop.GamePasses do
	if shopKeys[pass.Key] then
		fail("Shop", `tekrarlanan Key "{pass.Key}"`)
	end
	shopKeys[pass.Key] = true
	passKeys[pass.Key] = true
end
for _, product in Shop.Products do
	if product.BlockedByPass and not passKeys[product.BlockedByPass] then
		fail("Shop", `{product.Key}: BlockedByPass "{product.BlockedByPass}" diye bir Game Pass yok`)
	end
end
if Chests.RoundLength <= 0 then
	fail("Chests", "RoundLength 0'dan büyük olmalı")
end
if Chests.Types[Chests.FirstRoundChest] == nil then
	fail("Chests", `FirstRoundChest "{Chests.FirstRoundChest}" diye bir chest tipi yok`)
end
if Gacha.Banners[Gacha.DefaultBanner] == nil then
	fail("Gacha", `DefaultBanner "{Gacha.DefaultBanner}" yok`)
end
for id, banner in Gacha.Banners do
	if banner.Id ~= id then
		fail("Gacha", `{id}: Id anahtarla aynı olmalı`)
	end
	local total = 0
	for rarity, weight in banner.RarityWeights do
		if not CARD_RARITIES[rarity] or weight < 0 then
			fail("Gacha", `{id}: geçersiz ağırlık {rarity} = {weight}`)
		end
		total += weight
	end
	if total <= 0 then
		fail("Gacha", `{id}: ağırlıkların toplamı 0'dan büyük olmalı`)
	end
	local rollable = false
	for _, soul in Souls do
		if (banner.RarityWeights[soul.Rarity] or 0) > 0 then
			rollable = true
		end
	end
	if not rollable then
		fail("Gacha", `{id}: ağırlığı olan nadirlikte hiç Soul yok`)
	end
	for _, pity in banner.Pity do
		if not CARD_RARITIES[pity.Rarity] or pity.Every < 1 then
			fail("Gacha", `{id}: geçersiz pity {pity.Rarity}/{pity.Every}`)
		end
	end
	if banner.TicketCost < 1 or banner.MultiCount < 1 or (banner.GoldCost and banner.GoldCost < 1) then
		fail("Gacha", `{id}: TicketCost, MultiCount ve GoldCost en az 1 olmalı`)
	end
end
for rarity in CARD_RARITIES do
	if (Gacha.DuplicateShards :: any)[rarity] == nil then
		fail("Gacha", `DuplicateShards'ta {rarity} eksik`)
	end
end
if #Difficulty.Modes == 0 then
	fail("Difficulty", "en az bir mod olmalı")
end
local difficultyIds: { [string]: boolean } = {}
for _, mode in Difficulty.Modes do
	if difficultyIds[mode.Id] then
		fail("Difficulty", `tekrarlanan mod "{mode.Id}"`)
	end
	difficultyIds[mode.Id] = true
	for _, field in { "MobHealth", "MobDamage", "Gold", "Chests" } do
		if (mode :: any)[field] <= 0 then
			fail("Difficulty", `{mode.Id}.{field} 0'dan büyük olmalı`)
		end
	end
	if
		(mode.BossDamage ~= nil and mode.BossDamage <= 0)
		or (mode.BossCooldown ~= nil and mode.BossCooldown <= 0)
		or (mode.BossHealth ~= nil and mode.BossHealth <= 0)
	then
		fail("Difficulty", `{mode.Id} BossHealth, BossDamage ve BossCooldown 0'dan büyük olmalı`)
	end
end
for _, waveSet in Waves do
	for i, spawn in waveSet.Bosses or {} do
		for _, mode in spawn.Difficulties or {} do
			if not difficultyIds[mode] then
				fail(waveSet.Id, `Bosses[{i}] bilinmeyen zorluk "{mode}"`)
			end
		end
		if spawn.PauseSpawnsBefore ~= nil and spawn.PauseSpawnsBefore < 0 then
			fail(waveSet.Id, `Bosses[{i}] PauseSpawnsBefore negatif olamaz`)
		end
	end
end
for _, b in Bosses do
	for mode in b.DifficultyOverrides or {} do
		if not difficultyIds[mode] then
			fail(b.Id, `DifficultyOverrides'ta bilinmeyen zorluk "{mode}"`)
		end
	end
end
for _, portal in Lobby.Portals do
	if not difficultyIds[portal.Difficulty] then
		fail("Lobby", `{portal.Id}: bilinmeyen zorluk "{portal.Difficulty}"`)
	end
end
do
	local zoneIds: { [string]: boolean } = {}
	for _, zone in Lobby.Zones do
		if zoneIds[zone.Id] then
			fail("Lobby", `{zone.Id}: bölge ID'si iki kez var`)
		end
		zoneIds[zone.Id] = true
	end
	if Lobby.ZoneRadius <= 0 then
		fail("Lobby", "ZoneRadius 0'dan büyük olmalı")
	end
	if not zoneIds[Training.ZoneId] then
		fail("Training", `ZoneId "{Training.ZoneId}" Lobby.Zones'ta yok`)
	end
	if Mobs[Training.DummyMobId] == nil then
		fail("Training", `DummyMobId "{Training.DummyMobId}" diye bir mob yok`)
	end
	if Vector3.new(Training.ReturnOffset.X, 0, Training.ReturnOffset.Z).Magnitude <= Lobby.ZoneRadius then
		fail("Training", "ReturnOffset bölgenin dışında olmalı (yoksa çıkan oyuncu yeniden ışınlanır)")
	end
	if Training.ArenaSize <= 0 or Training.DpsWindow <= 0 or Training.StatsInterval <= 0 then
		fail("Training", "ArenaSize, DpsWindow ve StatsInterval 0'dan büyük olmalı")
	end
	if Training.DummyHitDamage <= 0 or Training.DummyHitInterval <= 0 then
		fail("Training", "DummyHitDamage ve DummyHitInterval 0'dan büyük olmalı")
	end
	if Training.OncePerRunCooldown <= 0 or Training.DownProtection < 0 then
		fail("Training", "OncePerRunCooldown 0'dan büyük, DownProtection 0 ya da büyük olmalı")
	end
end
if Lobby.ResultScreenTime < 0 then
	fail("Lobby", "ResultScreenTime 0 veya büyük olmalı")
end

-- Endless Night.
if EndlessNight.Enabled and Waves[EndlessNight.WaveSet] == nil then
	fail("EndlessNight", `bilinmeyen dalga tablosu "{EndlessNight.WaveSet}"`)
end
if Progression.MainBossBonusLevels < 0 or Progression.MainBossBonusLevels % 1 ~= 0 then
	fail("Progression", "MainBossBonusLevels 0 ya da pozitif tam sayı olmalı")
end
if EndlessNight.WaveLength <= 0 or EndlessNight.CheckpointEvery < 1 or EndlessNight.PortalRadius <= 0 then
	fail("EndlessNight", "WaveLength ve PortalRadius > 0, CheckpointEvery >= 1 olmalı")
end
for _, field in { "GoldScale", "MultiplierPerWave", "HealthPerWave", "DamagePerWave", "SpawnRatePerWave" } do
	if (EndlessNight :: any)[field] < 0 then
		fail("EndlessNight", `{field} negatif olamaz`)
	end
end
if EndlessNight.MaxMultiplier < 1 then
	fail("EndlessNight", "MaxMultiplier en az 1 olmalı")
end
if EndlessNight.FastSpeed < 1 or EndlessNight.FastVoteRatio <= 0 or EndlessNight.FastVoteRatio > 1 then
	fail("EndlessNight", "FastSpeed >= 1, FastVoteRatio 0'dan büyük ve en fazla 1 olmalı")
end

-- Hasar sayıları.
if DamageNumbers.MaxPerTick < 0 or DamageNumbers.MaxPerTick > 255 or DamageNumbers.MaxPerTick % 1 ~= 0 then
	fail("DamageNumbers", "MaxPerTick 0 ile 255 arasında tam sayı olmalı")
end
if DamageNumbers.MaxVisible < 1 or DamageNumbers.MaxVisible % 1 ~= 0 or DamageNumbers.Lifetime <= 0 then
	fail("DamageNumbers", "MaxVisible pozitif tam sayı, Lifetime 0'dan büyük olmalı")
end

-- Arayüz sesleri: adı geçen her ses listede olmalı.
do
	local function check(name: string)
		if Sounds.Sounds[name] == nil then
			fail("Sounds", `bilinmeyen ses: {name}`)
		end
	end
	for name, sound in Sounds.Sounds do
		if sound.Volume < 0 or sound.Volume > 10 or (sound.Voices or 1) < 1 then
			fail("Sounds", `{name}: Volume 0..10, Voices en az 1 olmalı`)
		end
		if
			(sound.Speed or 1) <= 0
			or (sound.StartAt or 0) < 0
			or (sound.EndAt or math.huge) <= (sound.StartAt or 0)
			or (sound.FadeTime or 1) <= 0
		then
			fail("Sounds", `{name}: Speed 0'dan büyük, EndAt StartAt'tan büyük, FadeTime 0'dan büyük olmalı`)
		end
		if sound.Id ~= "" and string.match(sound.Id, "^rbxassetid://%d+$") == nil then
			fail("Sounds", `{name}: Id "rbxassetid://<sayı>" ya da boş olmalı`)
		end
	end
	for _, map in { Sounds.ChestSounds, Sounds.ChestOpenings, Sounds.SoulSounds, Sounds.EquipSounds } do
		for _, name in map do
			check(name)
		end
	end
	for _, voices in Sounds.HurtVoices do
		for _, name in voices do
			check(name)
		end
	end
	local voices = Sounds.HurtVoices[Sounds.HurtVoice]
	if voices == nil or #voices == 0 then
		fail("Sounds", "HurtVoice, HurtVoices içindeki dolu bir liste olmalı")
	end
	for voice in Sounds.HurtVoiceWords do
		if Sounds.HurtVoices[voice] == nil or #Sounds.HurtVoices[voice] == 0 then
			fail("Sounds", `HurtVoiceWords: {voice} HurtVoices içinde yok ya da boş`)
		end
	end
	for weaponId, events in Sounds.WeaponSounds do
		if Weapons[weaponId] == nil then
			fail("Sounds", `WeaponSounds: bilinmeyen silah {weaponId}`)
		end
		for _, names in events do
			for _, name in names do
				check(name)
			end
		end
	end
	for soulId, events in Sounds.AbilitySounds do
		if Souls[soulId] == nil then
			fail("Sounds", `AbilitySounds: bilinmeyen Soul {soulId}`)
		end
		for _, names in events do
			for _, name in names do
				check(name)
			end
		end
	end
	for bossId, attacks in Sounds.BossSounds do
		local boss = Bosses[bossId]
		if boss == nil then
			fail("Sounds", `BossSounds: bilinmeyen boss {bossId}`)
		end
		for attackId, names in attacks do
			local known = false
			for _, attack in boss.Attacks do
				known = known or attack.Id == attackId
			end
			if not known then
				fail("Sounds", `BossSounds: {bossId} bossunun {attackId} saldırısı yok`)
			end
			for _, name in names do
				check(name)
			end
		end
	end
	for bossId, attacks in Sounds.BossLayers do
		for attackId, names in attacks do
			local main = Sounds.BossSounds[bossId]
			if main == nil or main[attackId] == nil then
				fail("Sounds", `BossLayers: {bossId}.{attackId} BossSounds'ta da olmalı`)
			end
			for _, name in names do
				check(name)
			end
		end
	end
	if Sounds.BossVolume < 0 or Sounds.BossVolume > 1 or Sounds.BossSoundGap < 0 then
		fail("Sounds", "BossVolume 0..1, BossSoundGap 0 ya da büyük olmalı")
	end
	if Sounds.AbilityVolume < 0 or Sounds.AbilityVolume > 1 then
		fail("Sounds", "AbilityVolume 0..1 olmalı")
	end
	if Sounds.PassiveSoundGap < 0 or Sounds.PassiveSharedGap < 0 then
		fail("Sounds", "PassiveSoundGap ve PassiveSharedGap negatif olamaz")
	end
	for soulId in Sounds.PassiveAlwaysHeard do
		if Souls[soulId] == nil then
			fail("Sounds", `PassiveAlwaysHeard: bilinmeyen Soul {soulId}`)
		end
	end
	local count = 0
	for _ in Sounds.Sounds do
		count += 1
	end
	if count > 255 then
		fail("Sounds", "en fazla 255 ses olabilir (ağda u8 numara)")
	end
	if
		Sounds.TeammateVolume < 0
		or Sounds.TeammateVolume > 1
		or Sounds.WeaponVolume < 0
		or Sounds.WeaponVolume > 1
		or Sounds.ChargeLead < 0
	then
		fail("Sounds", "TeammateVolume ve WeaponVolume 0..1, ChargeLead 0 ya da büyük olmalı")
	end
	if Sounds.WeaponTreble < -30 or Sounds.WeaponTreble > 0 then
		fail("Sounds", "WeaponTreble -30..0 dB olmalı")
	end
	for name, config in Sounds.Sounds do
		if config.Bass and (config.Bass < 0 or config.Bass > 10) then
			fail("Sounds", `{name}: Bass 0..10 dB olmalı`)
		end
	end
	if Sounds.MaxWeaponSounds < 1 or Sounds.MaxWeaponSounds % 1 ~= 0 then
		fail("Sounds", "MaxWeaponSounds pozitif tam sayı olmalı")
	end
	if Sounds.WeaponSoundGap < 0 then
		fail("Sounds", "WeaponSoundGap 0 ya da büyük olmalı")
	end
	for weaponId, gaps in Sounds.WeaponSoundGaps do
		for event, gap in gaps do
			local events = Sounds.WeaponSounds[weaponId]
			if events == nil or events[event] == nil or gap < 0 then
				fail("Sounds", `WeaponSoundGaps: {weaponId}.{event} WeaponSounds'ta olmalı, süre 0 ya da büyük`)
			end
		end
	end
end

-- Müzikler.
do
	local function check(name: string)
		if Music.Tracks[name] == nil then
			fail("Music", `bilinmeyen müzik: {name}`)
		end
	end
	for name, track in Music.Tracks do
		if track.Volume < 0 or track.Volume > 3 then
			fail("Music", `{name}: Volume 0..3 olmalı`)
		end
		if track.Id ~= "" and string.match(track.Id, "^rbxassetid://%d+$") == nil then
			fail("Music", `{name}: Id "rbxassetid://<sayı>" ya da boş olmalı`)
		end
	end
	if Music.Volume < 0 or Music.Volume > 3 or Music.DuckVolume < 0 or Music.DuckVolume > 1 then
		fail("Music", "Volume 0..3, DuckVolume 0..1 olmalı")
	end
	for _, key in { "DuckTime", "FadeIn", "FadeOut", "Crossfade", "BossFadeOut", "BossGap", "VictoryQuiet" } do
		if (Music :: any)[key] < 0 then
			fail("Music", `{key} 0 ya da büyük olmalı`)
		end
	end
	for _, list in { Music.Lobby, Music.Endless, { Music.MidBoss, Music.MainBoss } } do
		for _, name in list do
			check(name)
		end
	end
	if #Music.Stages == 0 or Music.Stages[1].From ~= 0 then
		fail("Music", "Stages'in ilki From = 0 olmalı")
	end
	for index, stage in Music.Stages do
		check(stage.Track)
		if index > 1 and stage.From <= Music.Stages[index - 1].From then
			fail("Music", "Stages From değerleri artmalı")
		end
	end
	for bossId, name in Music.Bosses do
		check(name)
		if Bosses[bossId] == nil then
			fail("Music", `Bosses: {bossId} diye bir boss yok`)
		end
	end
end

-- Boss sinematiği.
do
	if BossCinematics.IntroDuration < 0 or BossCinematics.DeathDuration < 0 then
		fail("BossCinematics", "IntroDuration ve DeathDuration 0 ya da büyük olmalı")
	end
	for bossId in BossCinematics.Bosses do
		if Bosses[bossId] == nil then
			fail("BossCinematics", `Bosses: {bossId} diye bir boss yok`)
		end
	end
end

-- Haritalar.
do
	local seen: { [string]: boolean } = {}
	for _, map in Maps.Maps do
		if string.sub(map.Id, 1, 4) ~= "map_" then
			fail(map.Id, `harita ID'si "map_" ile başlamalı`)
		end
		if seen[map.Id] then
			fail(map.Id, "aynı harita ID'si iki kez")
		end
		seen[map.Id] = true
		if Waves[map.WaveSet] == nil then
			fail(map.Id, `bilinmeyen dalga tablosu "{map.WaveSet}"`)
		end
		if map.EndlessWaveSet and Waves[map.EndlessWaveSet] == nil then
			fail(map.Id, `bilinmeyen Endless dalga tablosu "{map.EndlessWaveSet}"`)
		end
		if map.Placeholder and map.Placeholder.Size < 2 * Swarm.SpawnRadiusMin then
			fail(map.Id, "Placeholder.Size en az 2 x Swarm.SpawnRadiusMin olmalı")
		end
		local area = map.MobArea
		if area and (area.Size.X < 2 * Swarm.SpawnRadiusMin or area.Size.Z < 2 * Swarm.SpawnRadiusMin) then
			fail(map.Id, "MobArea.Size X ve Z en az 2 x Swarm.SpawnRadiusMin olmalı")
		end
	end
	if not seen[Maps.Default] then
		fail("Maps", `Default "{Maps.Default}" listede yok`)
	end
	if Maps.MobSpawnMaxDistance <= Swarm.SpawnRadiusMin or Maps.MobSpawnMaxDistance >= Swarm.DespawnDistance then
		fail(
			"Maps",
			"MobSpawnMaxDistance, Swarm.SpawnRadiusMin'den büyük ve Swarm.DespawnDistance'tan küçük olmalı"
		)
	end
end

-- Oyuncu ayarları.
do
	if Settings.VolumeStep <= 0 or Settings.VolumeStep > 100 then
		fail("Settings", "VolumeStep 0 ile 100 arasında olmalı")
	end
	local seen = {}
	for _, item in Settings.Items do
		if seen[item.Id] then
			fail("Settings", `"{item.Id}" iki kez var`)
		end
		seen[item.Id] = true
		if item.Kind == "Volume" then
			local default = item.Default
			if type(default) ~= "number" or default < 0 or default > 100 then
				fail("Settings", `"{item.Id}" Default 0..100 sayı olmalı`)
			end
		elseif item.Kind ~= "Toggle" or type(item.Default) ~= "boolean" then
			fail("Settings", `"{item.Id}" Kind Volume ya da Toggle, Toggle'ın Default'u true / false olmalı`)
		end
	end
end

-- Başarımlar.
do
	local kinds = {
		Kills = true,
		Runs = true,
		RunMinutes = true,
		OpenChests = true,
		SoulRolls = true,
		Victories = true,
		EndlessWave = true,
		SoulsOwned = true,
		DifficultiesCleared = true,
	}
	local seen = {}
	for _, achievement in Achievements.Achievements do
		local id = achievement.Id
		if string.sub(id, 1, 4) ~= "ach_" then
			fail(id, `başarım ID'si "ach_" ile başlamalı`)
		end
		if seen[id] then
			fail(id, "başarım ID'si iki kez var")
		end
		seen[id] = true
		if not kinds[achievement.Kind] then
			fail(id, `bilinmeyen başarım türü "{achievement.Kind}"`)
		end
		if achievement.Target <= 0 then
			fail(id, "Target 0'dan büyük olmalı")
		end
		for chestId in achievement.Reward.Chests or {} do
			if Chests.Types[chestId] == nil then
				fail(id, `bilinmeyen chest "{chestId}"`)
			end
		end
	end
end

-- Liderlik tablosu.
if Leaderboard.TopCount < 1 or Leaderboard.TopCount > 100 or Leaderboard.RefreshInterval < 10 then
	fail("Leaderboard", "TopCount 1..100, RefreshInterval >= 10 olmalı")
end
do
	local seen: { [string]: boolean } = {}
	for _, board in Leaderboard.Boards do
		if seen[board.Id] or seen[board.StoreName] or seen[board.BoardName] then
			fail("Leaderboard", `{board.Id}: Id, StoreName ve BoardName tablolar arasında tekrar edemez`)
		end
		seen[board.Id] = true
		seen[board.StoreName] = true
		seen[board.BoardName] = true
		if board.Stat ~= "EndlessWave" and board.Stat ~= "RunKills" then
			fail("Leaderboard", `{board.Id}: bilinmeyen Stat "{board.Stat}"`)
		end
		if board.MaxValue < 1 or board.Facing.Magnitude == 0 then
			fail("Leaderboard", `{board.Id}: MaxValue >= 1 ve Facing sıfır olmayan bir yön olmalı`)
		end
	end
end

-- Günlük ödül ve görevler.
local function validateReward(owner: string, reward: Types.DailyReward)
	for _, field in { "Gold", "RollTickets" } do
		local value = (reward :: any)[field]
		if value ~= nil and (value < 0 or value % 1 ~= 0) then
			fail("Daily", `{owner}: {field} 0 veya pozitif tam sayı olmalı`)
		end
	end
	for chestId, count in reward.Chests or {} do
		if Chests.Types[chestId] == nil or count < 1 then
			fail("Daily", `{owner}: bilinmeyen chest "{chestId}" ya da adet < 1`)
		end
	end
end
if #Daily.LoginRewards == 0 then
	fail("Daily", "LoginRewards boş olamaz")
end
for day, reward in Daily.LoginRewards do
	validateReward(`LoginRewards[{day}]`, reward)
end
local questIds: { [string]: boolean } = {}
for _, quest in Daily.Quests do
	if string.sub(quest.Id, 1, 6) ~= "quest_" or questIds[quest.Id] then
		fail("Daily", `{quest.Id}: ID "quest_" ile başlamalı ve tekil olmalı`)
	end
	questIds[quest.Id] = true
	if quest.Target < 1 then
		fail("Daily", `{quest.Id}: Target 1'den küçük olamaz`)
	end
	validateReward(quest.Id, quest.Reward)
end
if Daily.QuestsPerDay < 0 or Daily.QuestsPerDay > #Daily.Quests then
	fail("Daily", "QuestsPerDay 0..görev sayısı arasında olmalı")
end

validateReward("Community.GroupReward", Community.GroupReward)
if Community.GroupId < 1 or Community.MaxCodeLength < 1 then
	fail("Community", "GroupId ve MaxCodeLength pozitif olmalı")
end

-- Yeni oyuncu rehberi.
if Gacha.Banners[Onboarding.FreeRollBanner] == nil then
	fail("Onboarding", `FreeRollBanner: bilinmeyen banner "{Onboarding.FreeRollBanner}"`)
end
if Chests.Types[Onboarding.FirstRunChest] == nil then
	fail("Onboarding", `FirstRunChest: bilinmeyen chest "{Onboarding.FirstRunChest}"`)
end
if Onboarding.FirstRunTime <= 0 then
	fail("Onboarding", "FirstRunTime 0'dan büyük olmalı")
end
do
	local found = false
	for _, mode in Difficulty.Modes do
		found = found or mode.Id == Onboarding.FirstRunDifficulty
	end
	-- Portal gerekmez: rehber oyuncuyu boş bir odaya bu modla taşır (LobbyService:SendToPortal).
	if not found then
		fail("Onboarding", `FirstRunDifficulty "{Onboarding.FirstRunDifficulty}" bir zorluk olmalı`)
	end
end

-- Motorun mob ve bossları aynı yoldan işlemesi için ortak tablo (ID'ler öneklerinden dolayı çakışmaz).
local Units = table.clone(Mobs) :: { [string]: Types.UnitConfig }
for id, b in Bosses do
	Units[id] = b
end

local Config = {
	Weapons = Weapons,
	Passives = Passives,
	Souls = Souls,
	Items = Items,
	Equipment = Equipment,
	PassiveTree = PassiveTree,
	Shop = Shop,
	Mobs = Mobs,
	Bosses = Bosses,
	Units = Units,
	Waves = Waves,
	Swarm = Swarm,
	Visuals = Visuals,
	Progression = Progression,
	StatRules = StatRules,
	Lobby = Lobby,
	Account = Account,
	Difficulty = Difficulty,
	Security = Security,
	Gacha = Gacha,
	Chests = Chests,
	Onboarding = Onboarding,
	EndlessNight = EndlessNight,
	Maps = Maps,
	Skies = Skies,
	MapEffects = MapEffects,
	Leaderboard = Leaderboard,
	ErrorLog = ErrorLog,
	Achievements = Achievements,
	Daily = Daily,
	Community = Community,
	DamageNumbers = DamageNumbers,
	Sounds = Sounds,
	Music = Music,
	BossCinematics = BossCinematics,
	Training = Training,
	Settings = Settings,
	PlayerStats = PlayerStats,
}

return table.freeze(Config)
