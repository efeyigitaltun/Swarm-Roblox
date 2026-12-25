--!strict
-- Mob modellerini havuzdan çizer. Sadece görsel: oyun mantığı yok, sunucuya bir şey göndermez.
--
--   * Model havuzu: sadece run haritasının dalga tablosundaki tipler için, harita belli olunca
--     MaxRenderedMobs kadar model (boss için BOSS_COPIES) birkaç kareye bölünerek bir kez klonlanır;
--     Endless Night başlarken Endless dalgalarındaki eksik tipler eklenir. Lobide model kurulmaz.
--     Çizim sırasında Instance yaratılmaz/silinmez; boştaki modeller kendi park
--     yerinde bekler (hepsi aynı noktada durursa her al/ver bütün yığının çizim verisini yeniden kurdurur).
--   * En yakınlar önce: RenderRefreshInterval'da bir, oyuncuya en yakın MaxRenderedMobs mob seçilir.
--   * İnterpolasyon: sunucu 15 Hz gönderir; her mob ekranda durduğu yerden son konumuna, ölçülen snapshot
--     aralığı boyunca (MobSyncController) yumuşakça kaydırılır.
--   * Animasyon sadece AnimationDistance içindeki moblarda; kemik animasyonu ayrıca en yakın
--     MaxAnimatedMobs mobla sınırlı (deri kaplı mesh + Animator mob başına pahalı, özellikle mobilde).
--     Büyük moblar (LargeMobHeight) LargeAnimationDistance'a kadar, ayrı MaxAnimatedLargeMobs bütçesiyle;
--     Walk hızı mobun gerçek hızına uyar (ayak kayması yok).
--
-- Model sözleşmesi (Kişi 3): ReplicatedStorage.Assets.Mobs.<ModelName>, kök parça adı "Root",
-- pivot ayak hizasında. Model yoksa tip için basit bir yer tutucu top kullanılır.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local CrescentMoonVFX = require(script.Parent.Parent.Util.CrescentMoonVFX)
local DemonLordVFX = require(script.Parent.Parent.Util.DemonLordVFX)
local UpperMoonVFX = require(script.Parent.Parent.Util.UpperMoonVFX)
local MobSyncController = require(script.Parent.MobSyncController)
local Types = require(ReplicatedStorage.Shared.Types)

-- Boss tipi -> saldırı efekti modülü (BossAction ile tetiklenir, sadece görsel).
local BOSS_VFX = {
	boss_crescent_moon_demon = CrescentMoonVFX,
	boss_demon_lord = DemonLordVFX,
	boss_upper_moon_warrior = UpperMoonVFX,
}

type ClientMob = MobSyncController.ClientMob

type TypePool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame, -- pivot (ayak) -> Root
	BobHeight: number,
	BobSpeed: number,
	Wobble: number, -- yürürken sağa sola yatma (radyan)
	-- Kemik animasyonlu modeller (Animations klasöründe Walk/Attack). Animsiz tiplerde nil.
	Rigs: { [BasePart]: Rig }?,
	AttackRangeSq: number, -- yerel oyuncu bu kadar yakınsa (XZ, stud²) Attack oynar
	AttackRepeat: boolean, -- true: temas sürdükçe tekrar; false: mob başına bir kez (ör. patlayan)
	AttackSpeed: number, -- Attack hızı; vuruş anı sunucudaki fitil süresine (Params.FuseTime) denk gelsin diye
	WalkSpeed: number, -- Walk hızı: MoveSpeed / modelin WalkMoveSpeed niteliği (adımlar kaymasın)
	AttackOnShot: boolean, -- Attack, düşman mermisi çıkınca oynar (modelin AttackOnShot niteliği)
	AnimDistanceSq: number, -- animasyonun oynadığı en uzak mesafe² (boss: sınırsız; model niteliği AnimationDistance)
	Boss: boolean, -- boss: animasyon bütçesine girmez, her zaman oynar
	-- Büyük mob (model boyu LargeMobHeight ve üstü): uzaktan görünür, animasyonu LargeAnimationDistance'a
	-- kadar ve kendi bütçesiyle (MaxAnimatedLargeMobs) oynar; bütçe dışında poz donar (T-poz yok).
	Large: boolean,
	MoveSpeed: number, -- Config'teki yürüme hızı; Walk animasyonu gerçek hıza göre hızlanır/yavaşlar
}

-- Bir görünümün (faz) animasyonları. Faz 1: "Animations" klasörü; faz 2: "Animations/Phase2".
type AnimSet = {
	Walk: Animation?,
	Idle: Animation?, -- dururken (yoksa Walk sürer)
	Retreat: Animation?, -- yerel oyuncudan geri geri uzaklaşırken (yüz oyuncuya döner)
	Attack: Animation?, -- yakınlık saldırısı ya da atış anı (OnEnemyShot)
	Death: Animation?, -- boss ölünce
	Actions: { [string]: Animation }, -- boss saldırı ID'si -> animasyon ("<ID>_extra" eşlik eder)
}

-- Havuzdaki tek bir modelin animasyon izleri. İzler ilk kullanımda yüklenir (Init'te değil:
-- model o sırada henüz workspace'te değil).
type Rig = {
	Model: Instance,
	Animator: Animator,
	Sets: { AnimSet }, -- faz -> animasyonlar (eksik fazda bir öncekine düşülür)
	PhaseParts: { BasePart }, -- faz -> görünen parça (Root, Phase2); diğerleri gizli
	Tracks: { [Animation]: AnimationTrack },
	Phase: number,
	Base: AnimationTrack?, -- şu an dönen Walk / Idle / Retreat
	Action: AnimationTrack?, -- boss saldırısı
	ReleaseTime: number?, -- Action'ın bu anından sonra yürüyüş devralabilir (Animation niteliği ReleaseTime)
	StartAt: number?, -- os.clock(); Action ilk karesinde bekliyor, bu anda StartSpeed ile yürür
	StartSpeed: number,
	Extra: AnimationTrack?, -- saldırıya eşlik eden (ör. dokunaçlar)
	ExtraPart: BasePart?, -- Extra sürerken görünen parça (Animation niteliği ShowPart)
	Attack: AnimationTrack?, -- yakınlık saldırısı
	Active: boolean, -- animasyon oynuyor mu (yakında ve bütçede)
	Dying: boolean, -- ölüm animasyonu sürüyor (havuza dönmedi)
	NextAttack: number, -- os.clock(); math.huge = bu mob için bitti
}

type Visual = {
	Slot: number,
	Uid: number,
	Mob: ClientMob,
	Root: BasePart,
	Pool: TypePool,
	Index: number, -- rendered dizisindeki yeri
	Yaw: number,
	AimYaw: number, -- boss saldırısının kilitli yönü (BossAction)
	AimUntil: number, -- bu ana kadar (os.clock) duran boss AimYaw'a döner
	Phase: number,
	Animate: boolean, -- kemik animasyonu bütçesinde mi (refreshSelection'da en yakınlara verilir)
}

-- Görsel sabitler (denge değil).
local WALK_RATE_MIN, WALK_RATE_MAX = 0.35, 1.6 -- Walk hızı gerçek hız / MoveSpeed oranıyla bu aralıkta
local WALK_RATE_EPSILON = 0.08 -- animasyon hızı bundan az değişecekse AdjustSpeed çağrılmaz
-- Boştaki modellerin park ızgarası: her modelin kendi yeri var. Roblox deri kaplı mesh'leri konuma göre
-- kümeler (FastCluster); hepsi aynı noktada beklerse bir modelin gidip gelmesi bütün kümeyi yeniden kurdurur
-- (MicroProfiler: updateInvalidatedFastClusters, 60-90 ms'lik takılma).
local PARK_HEIGHT = 5000
local PARK_SPACING = 100 -- stud
local PARK_COLUMNS = 32
local ROOT_HEIGHT = 3 -- sunucudaki mob Y'si oyuncu kök parçası yüksekliğinde; modeli yere indir
local TURN_SPEED = 12 -- yönelme yumuşatması (1/sn)
local AIM_HOLD = 0.4 -- boss saldırı bittikten sonra da bu kadar sn saldırı yönünde kalır
local ACTION_FADE = 0.18 -- ActionTime'lı saldırı animasyonuna geçiş (sn)
local RELEASE_FADE = 0.3 -- saldırı animasyonundan yürüyüşe / duruşa dönüş
local DEATH_FADE = 0.15 -- o anki hareketten ölüm animasyonuna geçiş
local BOB_HEIGHT = 0.35
local BOB_SPEED = 9
-- Model bu varsayılanları niteliklerle değiştirebilir (Kişi 3): BobHeight, BobSpeed, WobbleDeg.
-- Kemiksiz bacaklı moblar için ucuz "koşturma": hızlı, alçak zıplama ve hafif yatma.
-- Kemik animasyonu (Kişi 3): model AnimationController/Animator ve "Animations" klasöründe Walk
-- (döngü) ve isteğe bağlı Attack içerir. Nitelikler: AttackRange (stud), AttackRepeat (bool),
-- AttackImpactTime (sn, Attack animasyonunda vuruş/patlama anı). Config'te Params.TriggerRange varsa
-- menzil odur; Params.FuseTime ve AttackImpactTime varsa Attack patlama anı fitille eşleşecek hızda oynar.
-- Animasyonlar sadece AnimationDistance içindeki en yakın MaxAnimatedMobs mobda oynar; diğerlerinde durur.
-- Bosslar bütçeye girmez, her mesafede oynar. Uzaktan saldıran mob için model niteliği AnimationDistance (stud).
-- Boss saldırı animasyonunun (Animation) isteğe bağlı nitelikleri: ActionTime (sn, animasyonun hazırlandığı toplam
-- saldırı süresi; Config'teki süre değişirse animasyon buna göre hızlanır), ReleaseTime (sn, son vuruş bittikten
-- sonra boss yürümeye başladıysa animasyonun yerini yürüyüş alır).

local SETTINGS = Config.Swarm
local MAX_RENDERED = math.min(SETTINGS.MaxRenderedMobs, SETTINGS.MaxMobs)
local MIN_RENDERED = math.min(SETTINGS.MinRenderedMobs, MAX_RENDERED)
local BOSS_COPIES = 2 -- boss tipi başına havuzdaki model
local COPIES_PER_FRAME = 30 -- havuz kurulurken karede klonlanan model
-- Kalite ayarı: anlık üst sınır. Havuz MAX_RENDERED kadar; FPS düşükse daha azı çizilir.
local renderCap = MAX_RENDERED
local qualityTimer, qualityFrames = 0, 0
local MAX_ANIMATED = SETTINGS.MaxAnimatedMobs
local MAX_ANIMATED_LARGE = SETTINGS.MaxAnimatedLargeMobs
local MOVE_EPSILON_SQ = 0.05 * 0.05 -- iki sunucu konumu arası bundan azsa mob duruyor sayılır (Idle)
local SHOT_MATCH_RADIUS = 3 -- düşman mermisinin çıktığı nokta ile atan mob arası en fazla (stud)

local MobRenderer = {
	Name = "MobRenderer",
}

local pools: { [string]: TypePool } = {}
local topHeights: { [string]: number } = {} -- tip -> modelin tepesinin ayaktan yüksekliği (hasar sayıları için)
local visualsBySlot: { [number]: Visual } = {} -- şu an çizilen slotlar
local bossPhaseOf: { [number]: number } = {} -- boss uid -> görünüm fazı (BossAction)
local onBossAction: () -> ()
local recordOf: { [number]: Visual } = {}
local rendered: { Visual } = {}
local renderedCount = 0

-- Her karede yeniden kullanılan diziler (sıcak döngüde tablo yaratmıyoruz).
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0
local parkQueue: { BasePart } = {}
local parkCount = 0
local parkCFrameOf: { [BasePart]: CFrame } = {} -- modelin Root'u -> kendi park yeri (havuz kurulurken bir kez)
local parkSpots = 0 -- verilen park yeri sayısı

local candidates: { ClientMob } = {}
local distanceOf: { [ClientMob]: number } = {}
local wanted: { [number]: boolean } = {}
local refreshTimer = 0

local function byDistance(a: ClientMob, b: ClientMob): boolean
	return distanceOf[a] < distanceOf[b]
end

-- Model hazırlama (sadece Init) ----------------------------------------------------------
-- Bir mob tipi için şablon: (model, pivot->Root ofseti). Model yoksa yer tutucu top.
local function buildTemplate(typeId: string): (Instance, CFrame)
	local config = Config.Units[typeId]
	-- Boss modelleri assets/Bosses/<ModelName> altında.
	local assetFolder = if Config.Bosses[typeId] then "Bosses" else "Mobs"
	local model, root, offset = ModelTemplate.FromAssets(assetFolder, config.ModelName, "MobRenderer")
	if model then
		local scale = if assetFolder == "Mobs" then SETTINGS.MobModelScale else SETTINGS.BossModelScale
		if model:IsA("Model") and root and scale ~= 1 then
			-- Pivot (ayak) yerinde kalır; animasyonlar da modelin ölçeğiyle büyür.
			model:ScaleTo(model:GetScale() * scale)
			offset = model:GetPivot():ToObjectSpace(root.CFrame)
		end
		if model:IsA("Model") then
			local boxCFrame, boxSize = model:GetBoundingBox()
			topHeights[typeId] = boxCFrame.Y + boxSize.Y / 2 - model:GetPivot().Y
		elseif model:IsA("BasePart") then
			topHeights[typeId] = model.Size.Y
		end
		return model, offset
	end
	local radius = config.HitboxRadius
	topHeights[typeId] = radius * 2
	local part = Instance.new("Part")
	part.Name = "Root"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * radius * 2
	part.Material = Enum.Material.SmoothPlastic
	part.Color = ModelTemplate.PlaceholderColor(typeId)
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part, CFrame.new(0, radius, 0)
end

-- Kopyalar takılma olmasın diye birkaç kareye bölünerek klonlanır; havuz ilk kopyalardan itibaren kullanılır.
type BuildJob = { Pool: TypePool, Template: Instance, Folder: Folder, TypeId: string, Made: number, Copies: number }

local modelsFolder: Folder? = nil
local buildQueue: { BuildJob } = {}
local building = false
local warnedMissing: { [string]: boolean } = {}

local function readSet(folder: Instance?): AnimSet?
	if folder == nil then
		return nil
	end
	local set: AnimSet = { Actions = {} }
	for _, child in folder:GetChildren() do
		if child:IsA("Animation") then
			local name = child.Name
			if name == "Walk" then
				set.Walk = child
			elseif name == "Idle" then
				set.Idle = child
			elseif name == "Retreat" then
				set.Retreat = child
			elseif name == "Attack" then
				set.Attack = child
			elseif name == "Death" then
				set.Death = child
			else
				set.Actions[name] = child
			end
		end
	end
	return set
end

-- Görünen parça adı (Animation niteliği ShowPart) -> modeldeki parça.
local function showPartOf(model: Instance, anim: Animation): BasePart?
	local partName = anim:GetAttribute("ShowPart")
	local part = if type(partName) == "string" then model:FindFirstChild(partName) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function buildRig(copy: Instance, root: BasePart): Rig
	local anims = copy:FindFirstChild("Animations")
	local sets: { AnimSet } = { readSet(anims) :: AnimSet }
	local phaseParts = { root }
	local phase2 = copy:FindFirstChild("Phase2")
	if phase2 and phase2:IsA("BasePart") then
		phaseParts[2] = phase2
		phase2.Transparency = 1
	end
	local set2 = readSet(anims and anims:FindFirstChild("Phase2"))
	if set2 then
		sets[2] = set2
	end
	-- Saldırıyla görünen parçalar (ShowPart) başta gizli.
	for _, set in sets do
		for _, anim in set.Actions do
			local part = showPartOf(copy, anim)
			if part then
				part.Transparency = 1
			end
		end
	end
	return {
		Model = copy,
		Animator = copy:FindFirstChildWhichIsA("Animator", true) :: Animator,
		Sets = sets,
		PhaseParts = phaseParts,
		Tracks = {},
		Phase = 1,
		Base = nil,
		Action = nil,
		ReleaseTime = nil,
		StartAt = nil,
		StartSpeed = 1,
		Extra = nil,
		ExtraPart = nil,
		Attack = nil,
		Active = false,
		Dying = false,
		NextAttack = 0,
	}
end

-- Sıradaki boş park yeri (haritanın çok üstünde, ortalanmış ızgara).
local function nextParkCFrame(): CFrame
	local column = parkSpots % PARK_COLUMNS
	local row = parkSpots // PARK_COLUMNS
	parkSpots += 1
	local half = (PARK_COLUMNS - 1) / 2
	return CFrame.new((column - half) * PARK_SPACING, PARK_HEIGHT, (row - half) * PARK_SPACING)
end

local function addCopy(job: BuildJob)
	local pool = job.Pool
	job.Made += 1
	local copy, root = ModelTemplate.CloneWithRoot(job.Template)
	copy.Name = `{job.TypeId}_{job.Made}`
	local park = nextParkCFrame()
	parkCFrameOf[root] = park
	if copy:IsA("Model") then
		copy:PivotTo(park)
	else
		root.CFrame = park
	end
	copy.Parent = job.Folder
	local rigs = pool.Rigs
	if rigs then
		rigs[root] = buildRig(copy, root)
	end
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = root
end

local function runBuildQueue()
	while #buildQueue > 0 do
		local made = 0
		while made < COPIES_PER_FRAME and #buildQueue > 0 do
			local job = buildQueue[1]
			addCopy(job)
			made += 1
			if job.Made >= job.Copies then
				table.remove(buildQueue, 1)
			end
		end
		task.wait()
	end
	building = false
end

-- Boss animasyonları boss gelmeden iner: ilk saldırıda animasyon geç başlamasın.
local function preloadAnimations(template: Instance)
	local anims: { Instance } = {}
	for _, item in template:GetDescendants() do
		if item:IsA("Animation") then
			table.insert(anims, item)
		end
	end
	if #anims > 0 then
		task.spawn(function()
			ContentProvider:PreloadAsync(anims)
		end)
	end
end

-- Bir tip için havuzu kurar (zaten varsa bir şey yapmaz). Kopyalar sıradaki karelerde eklenir.
local function ensurePool(typeId: string)
	local folder = modelsFolder
	if pools[typeId] or folder == nil or Config.Units[typeId] == nil then
		return
	end
	local template, offset = buildTemplate(typeId)
	-- Aynı anda en fazla birkaç boss olur.
	local isBoss = Config.Bosses[typeId] ~= nil
	local copies = if isBoss then BOSS_COPIES else MAX_RENDERED
	if isBoss then
		preloadAnimations(template)
	end
	local animDistance = if isBoss then math.huge else SETTINGS.AnimationDistance
	-- Büyük mob uzaktan da görünür: yakın mobların 30 stud sınırında poz donmuş "kayan dev" kalmasın.
	local large = not isBoss and (topHeights[typeId] or 0) >= SETTINGS.LargeMobHeight
	if large then
		animDistance = SETTINGS.LargeAnimationDistance
	end
	if not isBoss and template:IsA("Model") then
		animDistance = tonumber(template:GetAttribute("AnimationDistance")) or animDistance
	end
	local bobHeight, bobSpeed, wobbleDeg = BOB_HEIGHT, BOB_SPEED, 0
	if template:IsA("Model") then
		bobHeight = tonumber(template:GetAttribute("BobHeight")) or bobHeight
		bobSpeed = tonumber(template:GetAttribute("BobSpeed")) or bobSpeed
		wobbleDeg = tonumber(template:GetAttribute("WobbleDeg")) or wobbleDeg
	end
	local attackRange, attackRepeat, attackSpeed, walkSpeed = 0, true, 1, 1
	local animated = false
	if template:IsA("Model") then
		attackRange = tonumber(template:GetAttribute("AttackRange")) or 0
		attackRepeat = template:GetAttribute("AttackRepeat") ~= false
		local params = (Config.Units[typeId] :: any).Params :: { [string]: number }?
		if params and params.TriggerRange then
			attackRange = params.TriggerRange
		end
		local impact = tonumber(template:GetAttribute("AttackImpactTime"))
		if params and params.FuseTime and params.FuseTime > 0 and impact then
			attackSpeed = impact / params.FuseTime
		end
		-- WalkMoveSpeed: Walk animasyonunun hazırlandığı yürüme hızı (stud/sn); mob daha hızlıysa Walk hızlanır.
		local walkRef = tonumber(template:GetAttribute("WalkMoveSpeed"))
		local moveSpeed = (Config.Units[typeId] :: any).MoveSpeed :: number?
		if walkRef and walkRef > 0 and moveSpeed and moveSpeed > 0 then
			walkSpeed = moveSpeed / walkRef
		end
		local anims = template:FindFirstChild("Animations")
		animated = anims ~= nil
			and (anims:FindFirstChild("Walk") ~= nil or anims:FindFirstChild("Idle") ~= nil)
			and template:FindFirstChildWhichIsA("Animator", true) ~= nil
	end
	local pool: TypePool = {
		Free = {},
		FreeCount = 0,
		Offset = offset,
		BobHeight = bobHeight,
		BobSpeed = bobSpeed,
		Wobble = math.rad(wobbleDeg),
		Rigs = if animated then {} else nil,
		AttackRangeSq = attackRange * attackRange,
		AttackRepeat = attackRepeat,
		AttackSpeed = attackSpeed,
		WalkSpeed = walkSpeed,
		AttackOnShot = template:GetAttribute("AttackOnShot") == true,
		AnimDistanceSq = animDistance * animDistance,
		Boss = isBoss,
		Large = large and animated,
		MoveSpeed = (Config.Units[typeId] :: any).MoveSpeed or 0,
	}
	pools[typeId] = pool
	local typeFolder = Instance.new("Folder")
	typeFolder.Name = typeId
	typeFolder.Parent = folder
	table.insert(
		buildQueue,
		{ Pool = pool, Template = template, Folder = typeFolder, TypeId = typeId, Made = 0, Copies = copies }
	)
	if not building then
		building = true
		task.spawn(runBuildQueue)
	end
end

-- Bir dalga tablosundaki bütün mob ve bossların havuzunu kurar (önce erken dalgalardakiler).
local function ensureWaveSet(waveSetId: string?)
	if waveSetId == nil then
		return
	end
	local waveSet = Config.Waves[waveSetId]
	if waveSet == nil then
		return
	end
	for _, wave in waveSet.Waves do
		for _, entry in wave.Mobs do
			ensurePool(entry.MobId)
		end
	end
	for _, boss in waveSet.Bosses or {} do
		ensurePool(boss.BossId)
	end
end

-- Run haritası belli olunca (sunucu ReplicatedStorage "Map" niteliğini yazar) o haritanın dalgaları;
-- Endless Night başlayınca ("EndlessWave") Endless dalgaları. Lobide ikisi de yok: hiç model kurulmaz.
local function syncPools()
	local mapId = ReplicatedStorage:GetAttribute("Map")
	if mapId == nil then
		return
	end
	local map = Maps.Resolve(mapId)
	ensureWaveSet(map.WaveSet)
	if ReplicatedStorage:GetAttribute("EndlessWave") ~= nil then
		ensureWaveSet(map.EndlessWaveSet or Config.EndlessNight.WaveSet)
	end
end

-- Dalga tablolarında olmayan bir tip geldi (Studio'da "spawn" komutu, bossun çağırdığı mob): bir kez uyar
-- ve havuzunu sonraki karede kur.
local function requestMissing(typeId: string)
	if warnedMissing[typeId] then
		return
	end
	warnedMissing[typeId] = true
	if Config.Units[typeId] == nil then
		return
	end
	if ReplicatedStorage:GetAttribute("Map") ~= nil then
		warn(`[MobRenderer] {typeId} haritanın dalga tablolarında yok; havuzu şimdi kuruluyor`)
	end
	task.defer(ensurePool, typeId)
end

-- Kemik animasyonu ------------------------------------------------------------------------
local function trackOf(rig: Rig, anim: Animation, looped: boolean, priority: Enum.AnimationPriority): AnimationTrack
	local track = rig.Tracks[anim]
	if track == nil then
		track = rig.Animator:LoadAnimation(anim)
		track.Looped = looped
		track.Priority = priority
		rig.Tracks[anim] = track
	end
	return track
end

-- Bu fazın animasyonları (fazın kendi klasörü yoksa bir öncekininki).
local function setOf(rig: Rig): AnimSet
	local sets = rig.Sets
	for phase = rig.Phase, 1, -1 do
		local set = sets[phase]
		if set then
			return set
		end
	end
	return sets[1]
end

local function stopTrack(track: AnimationTrack?, fade: number)
	if track and track.IsPlaying then
		track:Stop(fade)
	end
end

local function stopExtra(rig: Rig)
	stopTrack(rig.Extra, 0.1)
	rig.Extra = nil
	local part = rig.ExtraPart
	if part then
		part.Transparency = 1
		rig.ExtraPart = nil
	end
end

-- Büyük mob bütçe ya da mesafe dışına çıkınca: Walk/Idle o anki pozunda donar (durdurulursa model bağlama
-- pozuna, çoğu zaman T-poza döner ve uzaktan kayıyormuş gibi görünür). Yeniden yakınlaşınca kaldığı yerden sürer.
local function freezeRig(rig: Rig)
	local base = rig.Base
	if base and base.IsPlaying then
		base:AdjustSpeed(0)
	end
	stopTrack(rig.Action, 0)
	stopTrack(rig.Attack, 0)
	stopExtra(rig)
	rig.Action, rig.ReleaseTime = nil, nil
	rig.Active = false
end

-- Hiç yürümemiş büyük mob (havuzdan bütçe dışında çıktı): bağlama pozunda (T-poz) kalmasın diye Walk'un
-- rastgele bir anında donmuş durur. Bütçeye girince animateRig izi oradan yürütür.
local function poseRig(rig: Rig, phase: number)
	local walk = setOf(rig).Walk
	if walk == nil then
		return
	end
	local track = trackOf(rig, walk, true, Enum.AnimationPriority.Movement)
	track:Play(0, 1, 0)
	if track.Length > 0 then
		track.TimePosition = phase * track.Length
	end
	rig.Base = track
end

local function stopRig(rig: Rig)
	stopTrack(rig.Base, 0)
	stopTrack(rig.Action, 0)
	stopTrack(rig.Attack, 0)
	stopExtra(rig)
	rig.Base, rig.Action, rig.ReleaseTime = nil, nil, nil
	rig.Active = false
end

-- Görünüm (faz) değişir: o fazın parçası görünür, diğerleri gizlenir; izler yeni fazdan yüklenir.
local function setPhase(rig: Rig, phase: number)
	if rig.Phase == phase then
		return
	end
	rig.Phase = phase
	local shown = math.min(phase, #rig.PhaseParts)
	for i, part in rig.PhaseParts do
		part.Transparency = if i == shown then 0 else 1
	end
	stopRig(rig)
end

-- İlk karesinde bekleyen saldırı animasyonunu zamanı gelince yürütür (playAction).
local function startAction(rig: Rig, now: number)
	local startAt = rig.StartAt
	if startAt and now >= startAt then
		rig.StartAt = nil
		local action = rig.Action
		if action then
			action:AdjustSpeed(rig.StartSpeed)
		end
	end
end

-- Biten saldırı: son vuruştan sonra boss yürümeye başladıysa (ya da animasyon sonuna geldiyse) saldırı animasyonu
-- yumuşakça bırakılır. Yoksa boss, ayakları yere basılı dururken kayar.
local function releaseAction(rig: Rig, moving: boolean)
	local action, releaseTime = rig.Action, rig.ReleaseTime
	if action == nil or releaseTime == nil then
		return
	end
	local t = action.TimePosition
	local ending = action.Length > 0 and t >= action.Length - RELEASE_FADE
	if ending or (moving and t >= releaseTime) then
		stopTrack(action, RELEASE_FADE)
		rig.Action, rig.ReleaseTime = nil, nil
	end
end

-- Yakındaki mob: hareket ediyorsa Walk (yerel oyuncudan geri geri uzaklaşıyorsa Retreat), duruyorsa
-- Idle döner; yerel oyuncu AttackRange içindeyse Attack oynar.
-- groundSpeed: mobun ekrandaki gerçek hızı (stud/sn). Walk ve Retreat buna göre hızlanır/yavaşlar: yavaşlatılan,
-- itilen ya da kalabalıkta sıkışan mobun ayakları yerde kaymaz.
local function animateRig(
	rig: Rig,
	pool: TypePool,
	distSq: number,
	now: number,
	moving: boolean,
	retreating: boolean,
	groundSpeed: number
)
	rig.Active = true
	local set = setOf(rig)
	local base: Animation? = set.Walk
	local speed = pool.WalkSpeed
	local walking = true
	if retreating and set.Retreat then
		base, speed = set.Retreat, 1
	elseif not moving and set.Idle then
		base, speed, walking = set.Idle, 1, false
	end
	if walking and pool.MoveSpeed > 0 then
		speed *= math.clamp(groundSpeed / pool.MoveSpeed, WALK_RATE_MIN, WALK_RATE_MAX)
	end
	if base then
		local track = trackOf(rig, base, true, Enum.AnimationPriority.Movement)
		if rig.Base ~= track then
			-- Boss hiç oynamıyorduysa (yeni doğdu, faz değişti) geçiş yok: bağlama pozu (T-poz) görünmesin.
			local fade = if pool.Boss and rig.Base == nil then 0 else 0.15
			stopTrack(rig.Base, 0.15)
			track:Play(fade, 1, speed)
			rig.Base = track
		elseif math.abs(track.Speed - speed) > WALK_RATE_EPSILON then
			-- Donmuş (freezeRig) izi de buradan yeniden yürür.
			track:AdjustSpeed(speed)
		end
	end
	startAction(rig, now)
	releaseAction(rig, moving)
	local extra = rig.Extra
	if extra and not extra.IsPlaying then
		stopExtra(rig)
	end
	local attack = set.Attack
	if attack and distSq <= pool.AttackRangeSq and now >= rig.NextAttack then
		local track = trackOf(rig, attack, false, Enum.AnimationPriority.Action)
		rig.Attack = track
		track:Play(0.05, 1, pool.AttackSpeed)
		rig.NextAttack = if pool.AttackRepeat then now + math.max(track.Length, 0.3) + 0.2 else math.huge
	end
end

local function attackConfig(typeId: string, attackId: string): Types.BossAttack?
	local config = Config.Bosses[typeId]
	if config == nil then
		return nil
	end
	for _, attack in config.Attacks do
		if attack.Id == attackId then
			return attack
		end
	end
	return nil
end

-- Boss saldırısının toplam süresi (uyarı + ek vuruşlar + atılma); animasyon buna yakın hızda oynar.
-- everyDash: art arda atılmada (Hits > 1) her atılmanın yolu sayılır, yoksa sadece birininki.
local function attackDuration(typeId: string, attackId: string, everyDash: boolean): number?
	local attack = attackConfig(typeId, attackId)
	if attack == nil then
		return nil
	end
	local duration = attack.Telegraph + ((attack.Hits or 1) - 1) * (attack.HitInterval or 0.35)
	local dashSpeed = attack.DashSpeed
	if dashSpeed and dashSpeed > 0 then
		duration += attack.Range / dashSpeed * (if everyDash then attack.Hits or 1 else 1)
	end
	return duration
end

-- Sunucu 15 Hz: tam tick'e denk gelen uyarı süresi, sunucu saatindeki yuvarlama farkı yüzünden bir tick geç dolar
-- (BossRunner). ActionTime'lı animasyon ilk karesinde bu kadar bekler ki kılıç vuruşla aynı anda insin.
local function hitLag(attack: Types.BossAttack?): number
	if attack == nil then
		return 0
	end
	local ticks = attack.Telegraph * SETTINGS.TickRate
	return if math.abs(ticks - math.round(ticks)) < 1e-3 then 1 / SETTINGS.TickRate else 0
end

-- Boss saldırısı: o fazın "<saldırı ID>" animasyonu, varsa "<saldırı ID>_extra" de birlikte.
-- cut: önceki poz yok (faz bu anda değişti), animasyon geçişsiz başlar.
local function playAction(rig: Rig, typeId: string, attackId: string, cut: boolean)
	local set = setOf(rig)
	local anim = set.Actions[attackId]
	if anim == nil then
		return
	end
	local track = trackOf(rig, anim, false, Enum.AnimationPriority.Action)
	stopTrack(rig.Action, 0.1)
	stopExtra(rig)
	-- ActionTime varsa vuruş anları animasyonun içinde sabittir; yoksa animasyonun boyu saldırı süresine yayılır.
	local actionTime = tonumber(anim:GetAttribute("ActionTime"))
	local duration = attackDuration(typeId, attackId, actionTime ~= nil)
	local length = actionTime or track.Length
	local speed = 1
	if duration and duration > 0 and length > 0 then
		speed = math.clamp(length / duration, 0.6, 1.6)
	end
	local lag = if actionTime then hitLag(attackConfig(typeId, attackId)) else 0
	track:Play(if cut then 0 elseif actionTime then ACTION_FADE else 0.1, 1, if lag > 0 then 0 else speed)
	rig.Action = track
	rig.ReleaseTime = tonumber(anim:GetAttribute("ReleaseTime"))
	rig.StartAt = if lag > 0 then os.clock() + lag else nil
	rig.StartSpeed = speed
	local extraAnim = set.Actions[attackId .. "_extra"]
	if extraAnim then
		local extra = trackOf(rig, extraAnim, false, Enum.AnimationPriority.Action2)
		extra:Play(0.1, 1, speed)
		rig.Extra = extra
		local part = showPartOf(rig.Model, extraAnim)
		if part then
			part.Transparency = 0
			rig.ExtraPart = part
		end
	end
end

-- Faz geçişi: yeni fazın "PhaseTwo" animasyonu varsa görünüm değiştiği karede başlar.
local function playPhaseChange(rig: Rig)
	local anim = setOf(rig).Actions.PhaseTwo
	if anim == nil then
		return
	end
	local track = trackOf(rig, anim, false, Enum.AnimationPriority.Action)
	track:Play(0)
	rig.Action, rig.StartAt = track, nil
	rig.ReleaseTime = tonumber(anim:GetAttribute("ReleaseTime"))
end

-- Atama -------------------------------------------------------------------------------
local function returnToPool(pool: TypePool, root: BasePart)
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = root
	parkCount += 1
	parkQueue[parkCount] = root
end

-- dying: boss ölüm animasyonu (Death) varsa model yerinde kalır, animasyon bitince havuza döner.
local function release(visual: Visual, dying: boolean?)
	-- rendered dizisinden swap-remove
	local last = rendered[renderedCount]
	rendered[visual.Index] = last
	last.Index = visual.Index
	rendered[renderedCount] = nil
	renderedCount -= 1
	visualsBySlot[visual.Slot] = nil

	local pool = visual.Pool
	local root = visual.Root
	local rigs = pool.Rigs
	local rig = rigs and rigs[root]
	local death = if dying and rig and rig.Active then setOf(rig).Death else nil
	if rig and death then
		-- Saldırı yumuşakça ölüme geçer; altta duruş donuk kalır ve ölüm son karesinde donar: bağlama pozu
		-- (T-poz) ne başta ne sonda görünür.
		local track = trackOf(rig, death, false, Enum.AnimationPriority.Action4)
		stopTrack(rig.Action, DEATH_FADE)
		stopTrack(rig.Attack, DEATH_FADE)
		stopExtra(rig)
		rig.Action, rig.ReleaseTime = nil, nil
		rig.Active = false
		if rig.Base then
			rig.Base:AdjustSpeed(0)
		end
		rig.Dying = true
		track:Play(DEATH_FADE)
		local length = math.max(track.Length, 1)
		task.delay(length - 0.05, function()
			track:AdjustSpeed(0)
		end)
		task.delay(length + 0.5, function()
			rig.Dying = false
			stopTrack(track, 0)
			stopRig(rig)
			returnToPool(pool, root)
		end)
		return
	end
	if rig then
		stopRig(rig)
	end
	returnToPool(pool, root)
end

local function assign(mob: ClientMob)
	local pool = pools[mob.TypeId]
	if pool == nil then
		requestMissing(mob.TypeId)
		return
	end
	if pool.FreeCount == 0 or renderedCount >= renderCap then
		return
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1

	local delta = mob.Position - mob.PreviousPosition
	local yaw = if delta.Magnitude > 1e-3 then math.atan2(-delta.X, -delta.Z) else 0
	renderedCount += 1
	-- Kayıt tablosu slot başına bir kez yaratılır, sonra yeniden kullanılır.
	local visual = recordOf[mob.Slot]
	if visual == nil then
		visual = {
			Slot = mob.Slot,
			Uid = mob.Uid,
			Mob = mob,
			Root = root,
			Pool = pool,
			Index = renderedCount,
			Yaw = yaw,
			AimYaw = yaw,
			AimUntil = 0,
			Phase = 0,
			Animate = false,
		}
		recordOf[mob.Slot] = visual
	end
	local v = visual :: Visual
	v.Uid = mob.Uid
	v.Mob = mob
	v.Root = root
	v.Pool = pool
	v.Index = renderedCount
	v.Yaw = yaw
	v.AimUntil = 0
	v.Phase = (mob.Uid * 0.618) % 1
	v.Animate = false
	local rigs = pool.Rigs
	local rig = rigs and rigs[root]
	if rig then
		rig.NextAttack = 0
		setPhase(rig, bossPhaseOf[mob.Uid] or 1)
	end
	visual = v
	rendered[renderedCount] = visual
	visualsBySlot[mob.Slot] = visual
end

local function isCurrent(visual: Visual): boolean
	local mob = visual.Mob
	return mob.Alive and mob.Uid == visual.Uid
end

local function focusPosition(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character.PrimaryPart
	if root then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return camera and camera.Focus.Position
end

-- En yakın renderCap mobu seçer (bosslar her zaman), gerisini bırakır.
local function refreshSelection(focus: Vector3)
	local n = 0
	for _, mob in MobSyncController:GetMobs() do
		if mob.Alive then
			n += 1
			candidates[n] = mob
			local p = mob.Position
			local dx, dz = p.X - focus.X, p.Z - focus.Z
			-- Bosslar uzakta da her zaman çizilir (sıranın başına).
			distanceOf[mob] = if Config.Bosses[mob.TypeId] then -1 else dx * dx + dz * dz
		end
	end
	for i = n + 1, #candidates do
		candidates[i] = nil
	end
	-- Her zaman sıralı: kemik animasyonu bütçesi en yakınlara verilir (en fazla ~150 mob, saniyede 5 kez).
	table.sort(candidates, byDistance)

	table.clear(wanted)
	for i = 1, math.min(n, renderCap) do
		wanted[candidates[i].Slot] = true
	end
	local i = renderedCount
	while i >= 1 do
		local visual = rendered[i]
		if not isCurrent(visual) or not wanted[visual.Slot] then
			release(visual)
		end
		i -= 1
	end
	-- Kalite ayarı çizilen mob sınırını düşürdüyse animasyon bütçesi de aynı oranda düşer.
	local animBudget = math.floor(MAX_ANIMATED * renderCap / MAX_RENDERED)
	local largeBudget =
		math.max(math.min(1, MAX_ANIMATED_LARGE), math.floor(MAX_ANIMATED_LARGE * renderCap / MAX_RENDERED))
	local animated, animatedLarge = 0, 0
	for k = 1, math.min(n, renderCap) do
		local mob = candidates[k]
		local visual = visualsBySlot[mob.Slot]
		if visual == nil then
			assign(mob)
			visual = visualsBySlot[mob.Slot]
		end
		if visual then
			local pool = visual.Pool
			local animate = pool.Rigs ~= nil
				and distanceOf[mob] < pool.AnimDistanceSq
				and (pool.Boss or (if pool.Large then animatedLarge < largeBudget else animated < animBudget))
			if animate and not pool.Boss then
				if pool.Large then
					animatedLarge += 1
				else
					animated += 1
				end
			end
			visual.Animate = animate
		end
	end
end

-- Kare döngüsü --------------------------------------------------------------------------
-- FPS'i QualityCheckInterval'da bir ölçer, çizilen mob sınırını ayarlar.
local function updateQuality(frameDt: number)
	qualityTimer += frameDt
	qualityFrames += 1
	if qualityTimer < SETTINGS.QualityCheckInterval then
		return
	end
	local fps = qualityFrames / qualityTimer
	qualityTimer, qualityFrames = 0, 0
	if fps < SETTINGS.QualityLowFps and renderCap > MIN_RENDERED then
		renderCap = math.max(MIN_RENDERED, renderCap - SETTINGS.QualityStep)
	elseif fps > SETTINGS.QualityHighFps and renderCap < MAX_RENDERED then
		renderCap = math.min(MAX_RENDERED, renderCap + SETTINGS.QualityStep)
	end
end

-- Duraklama (seviye atlama vb., RunState "Paused"): bütün animasyon izleri yerinde donar, çizim beklemeye
-- alınır; devam edince izler kaldıkları hızla sürer.
local paused = false
local frozenTracks: { [AnimationTrack]: number } = {}
-- Boss sinematiği (BossCinematicController): dünya donar ama bosslar oynamaya devam eder.
local worldFrozen = false

local function setPaused(value: boolean)
	if value == paused then
		return
	end
	paused = value
	if value then
		for _, pool in pools do
			local rigs = pool.Rigs
			if rigs then
				for _, rig in rigs do
					for _, track in rig.Tracks do
						if track.IsPlaying then
							frozenTracks[track] = track.Speed
							track:AdjustSpeed(0)
						end
					end
				end
			end
		end
	else
		for track, speed in frozenTracks do
			track:AdjustSpeed(speed)
		end
		table.clear(frozenTracks)
	end
end

local function render(frameDt: number)
	if paused then
		return
	end
	updateQuality(frameDt)
	local focus = focusPosition()
	refreshTimer += frameDt
	if focus and refreshTimer >= SETTINGS.RenderRefreshInterval then
		refreshTimer = 0
		refreshSelection(focus)
	end

	local now = os.clock()
	local turn = math.min(frameDt * TURN_SPEED, 1)
	local n = 0
	local i = renderedCount
	while i >= 1 do
		local visual = rendered[i]
		i -= 1
		if not isCurrent(visual) then
			release(visual)
			continue
		end
		local mob = visual.Mob
		local alpha = math.clamp((now - mob.UpdateTime) / mob.Duration, 0, 1)
		local previous, current = mob.PreviousPosition, mob.Position
		local x = previous.X + (current.X - previous.X) * alpha
		local y = previous.Y + (current.Y - previous.Y) * alpha - ROOT_HEIGHT
		local z = previous.Z + (current.Z - previous.Z) * alpha

		local pool = visual.Pool
		local rigs = pool.Rigs
		local rig = rigs and rigs[visual.Root]

		-- Hareket yönüne dön (kısa yoldan). Geri çekilme animasyonu olan mob yerel oyuncudan
		-- uzaklaşırken yüzünü oyuncuya döner (geri geri yürür).
		local dx, dz = current.X - previous.X, current.Z - previous.Z
		local stepSq = dx * dx + dz * dz
		local moving = stepSq > MOVE_EPSILON_SQ
		local retreating = false
		if moving and focus and rig and rig.Sets[1].Retreat then
			retreating = dx * (focus.X - x) + dz * (focus.Z - z) < 0
		end
		if retreating and focus then
			dx, dz = focus.X - x, focus.Z - z
		end
		-- Duran boss saldırı boyunca saldırının yönüne, saldırı yokken yerel oyuncuya döner.
		local aimed = false
		if pool.Boss and not moving then
			if now < visual.AimUntil then
				aimed = true
			elseif focus then
				dx, dz = focus.X - x, focus.Z - z
			end
		end
		if aimed then
			local diff = (visual.AimYaw - visual.Yaw + math.pi) % (2 * math.pi) - math.pi
			visual.Yaw += diff * turn
		elseif dx * dx + dz * dz > 1e-4 then
			local target = math.atan2(-dx, -dz)
			local diff = (target - visual.Yaw + math.pi) % (2 * math.pi) - math.pi
			visual.Yaw += diff * turn
		end

		local roll = 0
		local near = false
		if worldFrozen and not pool.Boss then
			-- Sinematikte boss dışındaki moblar o anki pozunda durur.
			if rig and rig.Active then
				freezeRig(rig)
			end
		elseif focus then
			local fx, fz = x - focus.X, z - focus.Z
			local distSq = fx * fx + fz * fz
			if distSq < pool.AnimDistanceSq then
				near = true
				local wave = math.sin((now + visual.Phase) * pool.BobSpeed)
				y += math.abs(wave) * pool.BobHeight
				roll = wave * pool.Wobble
				if rig and visual.Animate then
					local groundSpeed = math.sqrt(stepSq) / mob.Duration
					animateRig(rig, pool, distSq, now, moving, retreating, groundSpeed)
				end
			end
		end
		if rig and rig.Active and not (near and visual.Animate) then
			if pool.Large then
				freezeRig(rig)
			else
				stopRig(rig)
			end
		end
		if rig and pool.Large and rig.Base == nil and not rig.Active then
			poseRig(rig, visual.Phase)
		end

		n += 1
		moveParts[n] = visual.Root
		moveCFrames[n] = CFrame.new(x, y, z) * CFrame.Angles(0, visual.Yaw, roll) * pool.Offset
	end

	for k = 1, parkCount do
		n += 1
		local root = parkQueue[k]
		moveParts[n] = root
		moveCFrames[n] = parkCFrameOf[root]
		parkQueue[k] = nil
	end
	parkCount = 0

	for k = n + 1, lastMoveCount do
		moveParts[k] = nil
		moveCFrames[k] = nil
	end
	lastMoveCount = n
	if n > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Boss efektleri (Util/<Boss>VFX) için bossun o anki görünümü: ayak konumu, yönü, kılıç ve diğer kemikler.
-- Boss görünmüyorsa (havuza döndü) nil döner; efekt kendini kapatır.
local function visualOf(uid: number): Visual?
	for i = 1, renderedCount do
		local visual = rendered[i]
		if visual.Uid == uid and isCurrent(visual) then
			return visual
		end
	end
	return nil
end

local function boneOf(uid: number, name: string): Bone?
	local visual = visualOf(uid)
	local rigs = visual and visual.Pool.Rigs
	local rig = visual and rigs and rigs[visual.Root]
	if rig == nil then
		return nil
	end
	local part = rig.PhaseParts[math.min(rig.Phase, #rig.PhaseParts)]
	local bone = part:FindFirstChild(name, true)
	return if bone and bone:IsA("Bone") then bone else nil
end

local function bossHandle(uid: number): CrescentMoonVFX.BossHandle
	return {
		Uid = uid,
		Pose = function(): (Vector3?, number?)
			local visual = visualOf(uid)
			if visual == nil then
				return nil, nil
			end
			return visual.Root.CFrame * visual.Pool.Offset:Inverse().Position, visual.Yaw
		end,
		Sword = function(): Bone?
			return boneOf(uid, "Sword")
		end,
		Bone = function(name: string): Bone?
			return boneOf(uid, name)
		end,
	}
end

-- Boss saldırısı geldi: o bossun modeli fazına geçer, saldırının animasyonunu ve varsa efektini oynar.
function onBossAction()
	local value = ReplicatedStorage:GetAttribute("BossAction")
	if type(value) ~= "string" then
		return
	end
	local uidText, phaseText, attackId, yawText = string.match(value, "^(%d+):(%d+):([%w_]*):%d+:?(-?%d*)$")
	local uid, phase = tonumber(uidText), tonumber(phaseText)
	if uid == nil or phase == nil or attackId == nil then
		return
	end
	local previousPhase = bossPhaseOf[uid]
	bossPhaseOf[uid] = phase
	for i = 1, renderedCount do
		local visual = rendered[i]
		if visual.Uid == uid then
			local typeId = visual.Mob.TypeId
			local aimDeg = tonumber(yawText)
			if aimDeg then
				-- Saldırı adı boşsa (art arda atılmada yeniden nişan) sadece yön değişir, süre uzamaz.
				visual.AimYaw = math.rad(aimDeg)
				if attackId ~= "" then
					visual.AimUntil = os.clock() + (attackDuration(typeId, attackId, true) or 1) + AIM_HOLD
				end
			end
			local rigs = visual.Pool.Rigs
			local rig = rigs and rigs[visual.Root]
			if rig then
				local wasActive = rig.Active
				setPhase(rig, phase) -- faz değiştiyse bütün izler durur
				if wasActive and attackId ~= "" then
					playAction(rig, typeId, attackId, not rig.Active)
				elseif wasActive and previousPhase and phase > previousPhase then
					playPhaseChange(rig)
				end
			end
			local vfx = BOSS_VFX[typeId]
			if vfx then
				vfx.OnAction(bossHandle(uid), attackId, attackConfig(typeId, attackId), phase, previousPhase)
			end
			return
		end
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Bir düşman mermisi çıktı (ProjectileRenderer): atış noktasındaki mobun Attack animasyonu oynar
-- (ör. Cannon Demon top atınca). Sadece Attack'ı olan ve AttackOnShot niteliği verilmiş tipler.
function MobRenderer.OnEnemyShot(_self: typeof(MobRenderer), x: number, z: number)
	local best: Visual? = nil
	local bestSq = SHOT_MATCH_RADIUS * SHOT_MATCH_RADIUS
	for i = 1, renderedCount do
		local visual = rendered[i]
		if visual.Pool.AttackOnShot and visual.Animate then
			local p = visual.Mob.Position
			local dx, dz = p.X - x, p.Z - z
			local d = dx * dx + dz * dz
			if d < bestSq then
				best, bestSq = visual, d
			end
		end
	end
	if best == nil then
		return
	end
	local rigs = best.Pool.Rigs
	local rig = rigs and rigs[best.Root]
	local attack = rig and rig.Active and setOf(rig).Attack
	if rig and attack then
		local track = trackOf(rig, attack, false, Enum.AnimationPriority.Action)
		rig.Attack = track
		track:Play(0.05, 1, best.Pool.AttackSpeed)
	end
end

function MobRenderer.GetStats(_self: typeof(MobRenderer))
	return { Rendered = renderedCount, Max = MAX_RENDERED, Cap = renderCap, Alive = MobSyncController:GetAliveCount() }
end

-- Sunucudaki mob Y'sinden (oyuncu kök yüksekliği) modelin tepesine kadar olan yükseklik.
function MobRenderer.GetHeadOffset(_self: typeof(MobRenderer), typeId: string): number
	return (topHeights[typeId] or ROOT_HEIGHT) - ROOT_HEIGHT
end

-- Boss sinematiği: true iken boss dışındaki moblar o anki pozunda donar (run sunucuda zaten durur).
function MobRenderer.SetWorldFrozen(_self: typeof(MobRenderer), value: boolean)
	worldFrozen = value
end

-- Bossun ekrandaki ayak konumu ve yönü (yaw); boss çizilmiyorsa nil.
function MobRenderer.GetBossPose(_self: typeof(MobRenderer), uid: number): (Vector3?, number?)
	return bossHandle(uid).Pose()
end

-- Sinematikte bossun bir animasyonunu oynatır: names sırasıyla denenir, modelde ilk bulunan oynar
-- (ör. { "Intro", "summon" }). Boss henüz çizilmediyse ya da animasyon yoksa false.
function MobRenderer.PlayBossAnimation(_self: typeof(MobRenderer), uid: number, names: { string }): boolean
	local visual = visualOf(uid)
	local rigs = visual and visual.Pool.Rigs
	local rig = visual and rigs and rigs[visual.Root]
	if rig == nil then
		return false
	end
	local set = setOf(rig)
	for _, name in names do
		local anim = set.Actions[name]
		if anim then
			local track = trackOf(rig, anim, false, Enum.AnimationPriority.Action)
			stopTrack(rig.Action, 0.1)
			stopExtra(rig)
			track:Play(0.15)
			rig.Action, rig.ReleaseTime, rig.StartAt = track, nil, nil
			return true
		end
	end
	return false
end

function MobRenderer:Init()
	local folder = Instance.new("Folder")
	folder.Name = "MobModels"
	folder.Parent = workspace
	modelsFolder = folder
	CrescentMoonVFX.Init()
	DemonLordVFX.Init()
	UpperMoonVFX.Init()
	syncPools()
	ReplicatedStorage:GetAttributeChangedSignal("Map"):Connect(syncPools)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWave"):Connect(syncPools)

	-- Ölen mob bir sonraki seçimi beklemeden kaybolsun.
	MobSyncController:OnDespawn(function(mob)
		local visual = visualsBySlot[mob.Slot]
		if visual and visual.Uid == mob.Uid then
			release(visual, Config.Bosses[mob.TypeId] ~= nil)
		end
	end)

	-- Boss saldırı animasyonu ve görünüm fazı (sunucu: BossRunner "BossAction" = "uid:faz:saldırı:sıra:yön").
	ReplicatedStorage:GetAttributeChangedSignal("BossAction"):Connect(onBossAction)
end

function MobRenderer:Start()
	local runState = ReplicatedStorage:WaitForChild("RunState")
	setPaused(runState:GetAttribute("Paused") == true)
	runState:GetAttributeChangedSignal("Paused"):Connect(function()
		setPaused(runState:GetAttribute("Paused") == true)
	end)
	-- MicroProfiler'da "Swarm.MobRenderer" olarak görünür.
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("Swarm.MobRenderer")
		render(dt)
		debug.profileend()
	end)
end

return MobRenderer
