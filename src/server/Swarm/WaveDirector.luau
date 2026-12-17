--!strict
-- Dalga yöneticisi: Config'teki dalga tablosuna göre ne zaman, hangi mobun doğacağına karar verir.
-- Mobu kendisi doğurmaz; SwarmService'e "şu mobu doğur" der.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local WaveDirector = {}
WaveDirector.__index = WaveDirector

type DirectorData = {
	WaveSet: Types.WaveSetConfig,
	Accumulators: { number }, -- dalga başına birikmiş "doğurulacak mob" miktarı
	AliveByWave: { number }, -- dalga başına canlı mob sayısı
	TotalWeights: { number },
	Random: Random,
	Bosses: { Types.BossSpawn }, -- bu zorlukta gelen bosslar (Difficulties'e göre süzülmüş)
	NextBoss: number, -- Bosses içinde sıradaki doğacak boss
}

export type WaveDirector = typeof(setmetatable({} :: DirectorData, WaveDirector))

-- spawn(mobId, waveIndex) -> boolean: mob doğduysa true
export type SpawnFn = (mobId: string, waveIndex: number) -> boolean
-- spawnBoss(bossId) -> boolean: boss doğduysa true (doğmazsa bir sonraki tick tekrar denenir)
export type BossSpawnFn = (bossId: string) -> boolean

-- difficultyId: run'ın zorluğu; Difficulties verilmiş bosslar sadece o zorluklarda gelir.
function WaveDirector.new(waveSetId: string, seed: number?, difficultyId: string?): WaveDirector
	local waveSet = Config.Waves[waveSetId]
	assert(waveSet, `Dalga tablosu yok: {waveSetId}`)
	local bosses = {}
	for _, spawn in waveSet.Bosses or {} do
		if spawn.Difficulties == nil or (difficultyId and table.find(spawn.Difficulties, difficultyId)) then
			table.insert(bosses, spawn)
		end
	end
	local accumulators, alive, weights = {}, {}, {}
	for i, wave in waveSet.Waves do
		accumulators[i] = 0
		alive[i] = 0
		local total = 0
		for _, entry in wave.Mobs do
			total += entry.Weight
		end
		weights[i] = total
	end
	return setmetatable({
		WaveSet = waveSet,
		Accumulators = accumulators,
		AliveByWave = alive,
		TotalWeights = weights,
		Random = Random.new(seed),
		Bosses = bosses,
		NextBoss = 1,
	}, WaveDirector)
end

local function pickMob(self: WaveDirector, waveIndex: number): string
	local wave = self.WaveSet.Waves[waveIndex]
	local roll = self.Random:NextNumber() * self.TotalWeights[waveIndex]
	for _, entry in wave.Mobs do
		roll -= entry.Weight
		if roll <= 0 then
			return entry.MobId
		end
	end
	return wave.Mobs[#wave.Mobs].MobId
end

-- now: run saati (saniye). Her sunucu tick'inde çağrılır.
-- rateScale / aliveScale: oyuncu sayısı çarpanları (Config.Swarm.PlayerScaling).
function WaveDirector.Step(
	self: WaveDirector,
	now: number,
	dt: number,
	spawn: SpawnFn,
	spawnBoss: BossSpawnFn,
	rateScale: number,
	aliveScale: number
)
	local bosses = self.Bosses
	while self.NextBoss <= #bosses and now >= bosses[self.NextBoss].Time do
		if not spawnBoss(bosses[self.NextBoss].BossId) then
			break
		end
		self.NextBoss += 1
	end
	-- Boss öncesi nefes: sıradaki bossun PauseSpawnsBefore sn'si içinde yeni mob doğmaz. Boss önceki boss
	-- ölmediği için gecikirse (SwarmService) doğuş Time'dan sonra yeniden başlar.
	local upcoming = bosses[self.NextBoss]
	if
		upcoming
		and upcoming.PauseSpawnsBefore
		and now >= upcoming.Time - upcoming.PauseSpawnsBefore
		and now < upcoming.Time
	then
		for i in self.WaveSet.Waves do
			self.Accumulators[i] = 0
		end
		return
	end
	for i, wave in self.WaveSet.Waves do
		if now >= wave.StartTime and now < wave.EndTime then
			local pending = self.Accumulators[i] + wave.SpawnsPerSecond * rateScale * dt
			local maxAlive = math.floor(wave.MaxAlive * aliveScale + 0.5)
			while pending >= 1 and self.AliveByWave[i] < maxAlive do
				if not spawn(pickMob(self, i), i) then
					pending = 0 -- havuz dolu: birikimi sıfırla, sonradan toplu doğuş olmasın
					break
				end
				self.AliveByWave[i] += 1
				pending -= 1
			end
			-- Sınırdayken birikmesin: yer açılınca tek tek doğsun.
			self.Accumulators[i] = math.min(pending, 1)
		end
	end
end

-- Bir dalganın mobu öldüğünde/kaldırıldığında çağrılır.
function WaveDirector.OnMobRemoved(self: WaveDirector, waveIndex: number)
	self.AliveByWave[waveIndex] = math.max(self.AliveByWave[waveIndex] - 1, 0)
end

return WaveDirector
