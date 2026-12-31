--!strict
-- Ortak tipler. Sunucu ve istemci aynı tipleri kullanır.
-- Yeni içerik tipi eklerken önce burayı güncelleyin.
--
-- Düzen: her içerik tipinin iki parçası var.
--   *Config  -> src/shared/Config/<Tip>/<id>.luau   (sadece veri, Kişi 2 düzenler)
--   davranış -> src/server/<Tip>/<id>.luau          (kod; motorla sadece Context üzerinden konuşur)

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"

-- Oyuncu statlarının adları. Kart, ekipman ve Soul bonusları bu adlarla yazılır.
export type StatName =
	"MaxHealth"
	| "Damage"
	| "AttackSpeed"
	| "MoveSpeed"
	| "CritChance"
	| "CritDamage"
	| "DamageReduction"
	| "PickupRange"
	| "Luck"
	| "ProjectileCount"
	| "Area"
	| "HealthRegen" -- saniyede yenilenen can
	| "XpGain" -- toplanan XP çarpanı bonusu: 0.06 = +%6
	| "LifeSteal" -- verilen hasarın bu oranı kadar iyileşme (saniyelik sınır StatRules.LifeStealPerSecond)
	| "DodgeChance" -- gelen hasarı tamamen boşa çıkarma ihtimali
	| "DamageReflect" -- alınan hasarın bu katı yakındaki düşmanlara yansır (yarıçap StatRules.ReflectRadius)
	| "BossDamage" -- bosslara ek hasar: 0.1 = +%10
	| "Bounces" -- mermili silahların mermisine ek sekme hakkı (tam sayı)
	| "GoldGain" -- run sonu altına ek: 0.08 = +%8

-- Stat bonusu tablosu: { Damage = 0.1 } = +%10 hasar. Bonuslar toplanır.
export type StatBonuses = { [StatName]: number }

-- Hesaplanmış oyuncu statları (taban + kart + ekipman + Soul, tavanla sınırlı).
export type Stats = { [StatName]: number }

-- Statın nereden geldiği. Her kaynak ayrı tutulur, toplam StatService'te hesaplanır.
export type StatSource = "Cards" | "Equipment" | "Soul" | "Tree"

-- Stat kuralları (Config/StatRules): tavanlar ve karaktere uygulama.
export type StatRules = {
	-- Stat'ın ulaşabileceği en yüksek değer (toplam). Listede olmayan statın tavanı yok.
	Caps: { [StatName]: number },
	-- Stat'ın inebileceği en düşük değer (negatif bonuslar için). Listede olmayanın tabanı yok.
	Floors: { [StatName]: number },
	BaseWalkSpeed: number, -- run'da MoveSpeed 0'dayken karakter hızı (stud/sn); MoveSpeed 0.1 = +%10
	-- Tam sayı statlar: pasif kartta nadirlik çarpanı uygulanmaz (ProjectileCount, Bounces).
	IntegerStats: { [StatName]: boolean },
	LifeStealPerSecond: number, -- LifeSteal statının saniyedeki iyileşme sınırı (can)
	ReflectRadius: number, -- DamageReflect'in vurduğu yarıçap (stud)
	BounceRange: number, -- Bounces statıyla eklenen sekmenin hedef arama yarıçapı (silah kendi vermediyse)
	BounceFirstMultiplier: number, -- bütün sekme/zincirlerde 1. sekmenin hasarı (taban hasarın katı)
	BounceRestMultiplier: number, -- sonraki sekmelerin hasarı (taban hasarın katı)
}

------------------------------------------------------------------------
-- Silah
------------------------------------------------------------------------

-- Silahın bir seviyesinin denge verisi.
export type WeaponLevel = {
	Damage: number,
	Cooldown: number, -- saniye
	Projectiles: number,
	Range: number, -- stud
	Pierce: number?, -- mermi kaç moba çarpınca biter (yoksa 1)
	ProjectileSpeed: number?, -- stud/sn (yoksa anlık vuruş)
	Area: number?, -- alan hasarı yarıçapı (stud)
	Chains: number?, -- zincirleme vuruşta ilk hedeften sonra kaç kez atlar
	ChainRange: number?, -- zincirin bir sonraki hedefi arama yarıçapı (stud)
	StrikeInterval: number?, -- bulut silahlarında her bulutun iki yıldırımı arası (sn)
	WanderRadius: number?, -- bulutların oyuncu çevresinde dolaştığı alanın yarıçapı (stud)
	CloudSpeed: number?, -- bulutların dolaşma hızı (stud/sn)
	Angle: number?, -- yay vuruşunun açısı (derece, oyuncunun baktığı yöne ortalı); 360 = her yön
	Bounces: number?, -- mermi vurduktan sonra kaç kez sekebilir; -1 = Duration dolana kadar sınırsız
	BounceRange: number?, -- sekme hedefi arama yarıçapı (stud)
	Duration: number?, -- merminin en uzun ömrü (sn)
	MaxActive: number?, -- Duration'lı silahlarda aynı anda en fazla kaç atış uçabilir (yoksa 1)
	BossHitLimit: number?, -- bir atıştaki mermilerden aynı bossa en fazla kaçı hasar verir (yoksa sınırsız)
	Width: number?, -- dalga / çizgi vuruşunun genişliği (stud)
	Knockback: number?, -- vurulan mobun itildiği mesafe (stud; bosslar ve itilemez moblar etkilenmez)
	BurnDamage: number?, -- yanan izin her tikteki hasarı
	HitInterval: number?, -- aynı moba iki vuruş arası / yanma tik aralığı (sn)
	Slow: number?, -- yavaşlatma oranı (0.4 = %40 yavaş)
	SlowDuration: number?, -- yavaşlatmanın süresi (sn)
	PullRadius: number?, -- mobları kendine çektiği yarıçap (stud; Sand Tornado)
	PullSpeed: number?, -- çekme hızı (stud/sn; bosslar ve itilemez moblar çekilmez)
	ZigzagWidth: number?, -- zikzak giden parçanın yolundan iki yana en çok açılması (stud)
	ZigzagTime: number?, -- bir tam zikzak (sağ + sol) süresi (sn)
	OrbitRadius: number?, -- oyuncu çevresinde dönen parçaların yörünge yarıçapı (stud)
	OrbitSpeed: number?, -- yörünge hızı (tur/sn)
	SecondOrbitRadius: number?, -- varsa parçalar iki halkaya bölünür, ikinci halka bu yarıçapta ters döner
	Delay: number?, -- vuruşun yere düştükten kaç sn sonra patladığı
	Permanent: boolean?, -- parçalar hiç kaybolmaz (Cooldown kullanılmaz)
	LifeSteal: number?, -- isabet başına iyileşme (can)
	LifeStealPerSecond: number?, -- can çalmanın saniyedeki üst sınırı
	BurstInterval: number?, -- seri atışta iki mermi arası (sn)
	VolleyInterval: number?, -- ikinci saldırının (ör. Ice Age sarkıtları) aralığı (sn)
	VolleyDamage: number?, -- ikinci saldırının hasarı
	Spread: number?, -- yelpaze atışında iki mermi arası açı (derece)
	SplitCount: number?, -- patlayınca saçılan parça sayısı (Eruption)
	SplitArea: number?, -- parçanın patlama yarıçapı (stud)
	-- Evonun ikinci saldırısı olarak seri atış (Supernova: Bloodshot'ın serisi). Pierce, ProjectileSpeed ve
	-- BurstInterval seri mermilerine uygulanır.
	BurstDamage: number?, -- seri mermisinin hasarı
	BurstCount: number?, -- serideki mermi sayısı (ProjectileCount statı ekler)
	BurstCooldown: number?, -- seri bitince sonraki seriye kadar (sn)
	BurstRange: number?, -- seri menzili (stud)
	KillDamageBonus: number?, -- silahın öldürdüğü mob başına hasar artışı (0.0003 = %0.03; Pride Axe)
	KillDamageBonusMax: number?, -- KillDamageBonus'un tavanı (0.1 = %10)
	ExtraDamage: number?, -- ProjectileCount'tan gelen ek saplama / mızrağın hasar oranı (0.5 = yarısı)
	DotPerSecond: number?, -- vurulan düşmandaki kanama / zehir (saniyedeki hasar; üst üste binmez)
	DotDuration: number?, -- sn
	VolleyDuration: number?, -- salvonun sürdüğü süre (sn; Sin & Virtue)
	VolleyCount: number?, -- salvonun her halkasındaki mermi sayısı
	KillRadius: number?, -- silahın öldürdüğü düşman başına yarıçap artışı (stud; Last Chance)
	KillRadiusMax: number?, -- KillRadius'un tavanı (stud)
	RadiusPulse: number?, -- yarıçapın sürekli büyüyüp küçülme payı (0.3 = %30 altı ile %30 üstü arası; Last Chance)
	RadiusPulseTime: number?, -- bir büyüme + küçülme süresi (sn)
	SlashDamage: number?, -- mızrağın yana attığı kesiğin hasarı (Divine Rupture)
	SlashRange: number?, -- stud
	SlashWidth: number?, -- stud
	BeamDamage: number?, -- saplamanın ucundan çıkan lazerin hasarı (Elish)
	BeamRange: number?, -- stud
	ActivateRange: number?, -- stud; düşman bu mesafedeyken ateşlenir (yoksa Range)
	BeamWidth: number?, -- stud
	TrailDuration: number?, -- lazerin yerde bıraktığı izin ömrü (sn)
	TrailDamage: number?, -- izin üstündeki düşmana HitInterval'da bir verdiği hasar
}

export type WeaponConfig = {
	Id: string, -- "weapon_kunai"
	DisplayNameKey: string, -- lokalizasyon anahtarı
	DescriptionKey: string,
	ModelName: string, -- ReplicatedStorage.Assets altındaki model adı
	IconAssetId: string,
	Rarity: Rarity, -- seviye kartının çerçeve rengi (sadece görsel); evo, temel silahınkini alır
	IsStarter: boolean, -- yeni hesapta sahip olunan 3 basic silahtan biri mi
	MaxLevel: number,
	Levels: { WeaponLevel }, -- uzunluğu MaxLevel ile aynı
	EvolvesInto: string?, -- evrimleşmiş silahın ID'si; silah MaxLevel'e gelince şartsız evrim kartı çıkar
	IsEvolution: boolean?, -- kart havuzunda çıkmaz, sadece evrimle gelir
}

------------------------------------------------------------------------
-- Pasif kart
------------------------------------------------------------------------

export type PassiveCardConfig = {
	Id: string, -- "passive_move_speed"
	DisplayNameKey: string,
	DescriptionKey: string,
	IconAssetId: string,
	MaxLevel: number?, -- yoksa sınırsız (statların tavanı yine StatRules'tan gelir)
	-- Seviye başına eklenen bonus. Seviye 3 = 3 x StatPerLevel.
	StatPerLevel: StatBonuses,
}

------------------------------------------------------------------------
-- Mob ve boss
------------------------------------------------------------------------

export type MobConfig = {
	Id: string, -- "mob_slime"
	ModelName: string,
	MaxHealth: number, -- taban; oyuncu sayısı ve zorluk çarpanları ayrıca uygulanır
	MoveSpeed: number, -- stud/sn
	ContactDamage: number,
	HitboxRadius: number, -- stud
	XpDrop: number,
	GoldDrop: number,
	-- Davranış modülünün denge parametreleri (src/server/Mobs/<id>.luau varsa). Ör. { DashInterval = 4 }
	Params: { [string]: number }?,
	-- true: diğer moblar bunu itemez (kalabalıkta yerinden oynamaz, itişmede diğerleri kenara çekilir).
	-- İleride geri itme (knockback) eklenirse bu mob ondan da etkilenmez.
	Unpushable: boolean?,
	-- Sürü halinde doğuş: dalga bu mobu seçince ardışık PackSize tanesi aynı noktanın çevresinde doğar.
	PackSize: number?,
}

-- Motorun mob ve boss için ortak kullandığı alanlar (Config.Units = Mobs + Bosses).
export type UnitConfig = {
	Id: string,
	ModelName: string,
	MaxHealth: number,
	MoveSpeed: number,
	ContactDamage: number,
	HitboxRadius: number,
	XpDrop: number,
	GoldDrop: number,
	Unpushable: boolean?, -- bkz. MobConfig.Unpushable
}

export type BossAttack = {
	Id: string, -- davranış modülünün tanıdığı saldırı adı ("slam", "charge")
	Cooldown: number,
	Damage: number,
	Range: number,
	Telegraph: number, -- saniye: hasardan önce oyuncuya gösterilen uyarı süresi
	-- Uyarının yerdeki şekli (yoksa "Circle"): Circle = boss çevresinde Range yarıçaplı halka,
	-- Line = hedefe doğru Range boyunda, Width genişliğinde şerit, Cone = hedefe doğru Range yarıçaplı,
	-- Angle derecelik koni. Yön uyarı başlarken kilitlenir (boss.State.AimDir), vuruş o yöne gelir.
	Shape: ("Circle" | "Line" | "Cone")?,
	Width: number?, -- Line: şerit genişliği (stud)
	Angle: number?, -- Cone: koninin açısı (derece)
	-- Çoklu vuruş (kombo): ilk vuruştan sonra HitInterval sn arayla toplam Hits vuruş; boss bu sırada durur.
	Hits: number?,
	HitInterval: number?,
	-- Atılma: uyarı bitince boss kilitli yönde DashSpeed stud/sn hızla Range kadar koşar. Saldırı
	-- fonksiyonu atılma boyunca her tick çağrılır (yolda çarptığı oyunculara hasar için). Hits > 1 ise
	-- atılma bitince hedefe yeniden döner ve HitInterval sn uyarıdan sonra tekrar atılır.
	DashSpeed: number?,
	Count: number?, -- birden çok hedef noktası olan saldırılarda (ör. kan dikenleri) nokta sayısı
	-- true: çoklu vuruşlu saldırı (Hits) tek bir süreli alan gibi çizilir: ilk vuruşta alan,
	-- (Hits - 1) x HitInterval boyunca yerde kalır (vuruş başına ayrı uyarı yerine).
	Persist: boolean?,
	-- Zıplayıp vurma: uyarı başlarken iniş noktası hedef oyuncunun yerine kilitlenir (Width yarıçaplı halka).
	-- Uyarının son LeapTime sn'sinde boss havadadır (State.Airborne, temas hasarı vermez), yay çizerek iniş noktasına
	-- gider; uyarı bitince iner ve saldırı fonksiyonu çağrılır.
	LeapTime: number?,
	TargetRandom: boolean?, -- true: hedef rastgele bir oyuncu (menzil yine en yakın oyuncuya göre)
	-- Kombonun son vuruşu (Hits > 1) farklıysa: son vuruşun hasarı, koni açısı ve menzili.
	FinalDamage: number?,
	HitMultipliers: { number }?, -- çok vuruşlu saldırıda vuruş sırasına göre hasar payı (ör. { 1, 0.6, 0.3 })
	FinalAngle: number?,
	FinalRange: number?,
	-- true: hedef en uzaktaki oyuncu; Range da ona olan mesafeyle karşılaştırılır (uzakta durmayı cezalandırır).
	TargetFarthest: boolean?,
	-- Çoklu vuruşta (Hits) boss vuruşlar arasında durmaz, hızının bu katıyla kovalar; alan bossla gider.
	MoveMultiplier: number?,
	-- Mermili saldırılar (ör. yumruk yağmuru): merminin hızı ve gidebileceği yol. Range kullanma mesafesidir;
	-- uyarı şeridi ProjectileRange boyunda çizilir.
	ProjectileSpeed: number?,
	ProjectileRange: number?,
	ProjectileRadius: number?, -- mermi saldırılarında tek merminin yarıçapı (stud; vuruş genişliği)
	Stun: number?, -- vurulan oyuncu bu kadar sn hareket edemez (sersemletme)
	Recovery: number?, -- saldırı bitince boss bu kadar sn yeni saldırı başlatmaz (kovalamaya devam eder)
	-- Bu saldırı bitince davranış State.FollowUpTarget'a bir oyuncu yazdıysa o oyuncuya hemen bu saldırı
	-- (bekleme süresine bakılmaz; ör. Demon Lord dikenden sersemleyene atılır). Fazın listesinde olması gerekmez.
	FollowUp: string?,
	ContactGrace: number?, -- davranış destekliyorsa: vuruştan (atılmada her tick) sonra bu kadar sn temas hasarı yok
}

export type BossPhase = {
	HealthPercent: number, -- bu fazın başladığı can oranı (1 = başlangıç)
	MoveSpeedMultiplier: number,
	CooldownMultiplier: number?, -- bu fazda saldırı bekleme süreleri çarpanı (yoksa 1); uyarı süresi değişmez
	EnterInvulnerable: number?, -- faza girerken bu kadar sn hasar almaz (boss çubuğunda gösterilir)
	EnterHealTo: number?, -- faza girerken dokunulmazlık boyunca can kademeli bu orana dolar (0.75 = max canın %75'i)
	EnterAttack: string?, -- faza girerken bir kez, beklemeden yapılan saldırı (ör. faz geçişi karşı saldırısı); ilk fazda doğuşta
	RegenMultiplier: number?, -- bu fazda can yenileme çarpanı (BossConfig.Regen varsa; yoksa 1)
	Attacks: { string }, -- bu fazda kullanılan BossAttack ID'leri
}

export type BossConfig = {
	Id: string, -- "boss_stone_golem"
	DisplayNameKey: string,
	ModelName: string,
	Kind: "MidBoss" | "MainBoss",
	MaxHealth: number,
	MoveSpeed: number,
	ContactDamage: number,
	HitboxRadius: number,
	XpDrop: number,
	GoldDrop: number,
	ChestDrops: number, -- ara boss 2, main boss 3 (zorluk çarpanı ayrıca)
	Attacks: { BossAttack },
	Phases: { BossPhase }, -- HealthPercent'e göre azalan sırada
	-- Can yenileme (isteğe bağlı). Son Window sn'de takımın verdiği hasar oyuncu başına
	-- ThresholdPerPlayer'ı geçerse yenileme PauseTime sn durur; yarısının altındaysa FastMultiplier
	-- kat hızlanır; arada Rate'le yeniler. Bir fazda en fazla MaxPerPhase oranında can geri kazanılır.
	Regen: BossRegen?,
	-- Zorluğa göre değişiklik (isteğe bağlı), anahtar Difficulty modu Id'si ("Hard", "Insane"). O modda
	-- Attacks'taki saldırıların verilen alanları değişir, Phases verilmişse faz listesinin yerine geçer.
	-- Boss canı ve hasarı ayrıca zorluk çarpanlarıyla çarpılır (Config/Difficulty).
	DifficultyOverrides: { [string]: BossDifficultyOverride }?,
}

-- Bir saldırının zorluğa göre değişen alanları (verilmeyenler aynı kalır).
export type BossAttackPatch = {
	Cooldown: number?,
	Damage: number?,
	Range: number?,
	Telegraph: number?,
	Width: number?,
	Angle: number?,
	Hits: number?,
	HitInterval: number?,
	Count: number?,
}

export type BossDifficultyOverride = {
	Attacks: { [string]: BossAttackPatch }?, -- saldırı ID'si -> değişen alanlar
	Phases: { BossPhase }?, -- verilirse fazların tamamı bu listeyle değişir
	HealthMultiplier: number?, -- bu zorlukta bossun taban canı bununla çarpılır (Difficulty.BossHealth'e ek)
}

export type BossRegen = {
	Rate: number, -- saniyede max canın oranı (0.002 = %0.2)
	FastMultiplier: number,
	Window: number, -- sn
	ThresholdPerPlayer: number, -- Window içindeki hasar, oyuncu başına
	PauseTime: number, -- sn
	MaxPerPhase: number, -- max canın oranı
}

------------------------------------------------------------------------
-- Soul
------------------------------------------------------------------------

-- Q yeteneği ya da ulti. Oyuncu tuşla (telefonda düğmeyle) kullanır; bekleme süresini motor tutar.
export type SoulAbility = {
	Cooldown: number, -- sn; run başında hazırdır
	IconAssetId: string?, -- yetenek düğmesindeki ikon (art/yetenekler); yoksa genel Q / ulti simgesi
	OncePerRun: boolean?, -- true: run başına bir kez (Cooldown kullanılmaz)
	Damage: number?,
	Range: number?, -- stud; verilmezse yetenek menzile bakmaz (bütün takım)
	Duration: number?, -- sn
	DamagePerTier: number?, -- Tier başına hasar artışı: 0.1 = Tier 2'de +%10, Tier 3'te +%20
	Shield: number?, -- emilen hasar (geçici kalkan)
	ReviveHealth: number?, -- dirilenin canı, en yüksek canının oranı
	SelfRevive: boolean?, -- ulti: takım arkadaşı yokken düşen oyuncu kendiliğinden dirilir (kullanım hakkı harcanır)
	ReviveProtection: number?, -- sn, dirilenin hasar almadığı süre
	Radius: number?, -- stud; etkinin alanı (Range kullanma mesafesiyken)
	DamagePerSecond: number?, -- süren alan ya da yanma
	SpreadRange: number?, -- stud; etkinin başka düşmana sıçrama mesafesi
	Weaken: number?, -- etkilenen düşmanın aldığı hasar artışı (0.4 = %40)
	BossWeaken: number?, -- Weaken'in bosslardaki değeri
	Hits: number?, -- art arda vuruş sayısı
	Targets: number?, -- en fazla vurulan düşman
	FreezeTime: number?, -- sn; düşmanlar bu kadar donar (boss donmaz)
	Push: number?, -- stud; düşmanları iter
	CastTime: number?, -- sn; etkiden önceki hazırlık
	LeapHeight: number?, -- stud; sıçramanın tepe yüksekliği
	HoldTime: number?, -- sn; atılmanın sonunda oyuncu kıpırdamadan durur
	AirSpeed: number?, -- stud/sn; havadayken hareket tuşlarıyla kayma hızı
	SelfSlow: number?, -- hazırlık sırasında oyuncunun hız kaybı (0.5 = %50)
	Angle: number?, -- derece; öndeki yayın açıklığı
	Interval: number?, -- sn; tekrarlanan etkinin aralığı
	Pull: number?, -- stud/sn; düşmanları içine çeker
	Slow: number?, -- değdiği düşmanın hız kaybı (0.4 = %40; bosslar ve itilemez moblar yavaşlamaz)
	SlowDuration: number?, -- sn
	Width: number?, -- stud; öndeki şeridin genişliği
	TrailDuration: number?, -- sn; yerde kalan izin ömrü
	BurnPerSecond: number?, -- değdiği düşmanı yakar
	BurnDuration: number?, -- sn
	AttackSpeed: number?, -- Duration boyunca stat bonusu
	MoveSpeed: number?,
	DamageBonus: number?, -- Duration boyunca hasar bonusu
	HealPerSecond: number?,
	HealthCost: number?, -- etki bitince kaybedilen can (en yüksek canın oranı; öldürmez)
	BossFreezeTime: number?, -- sn; bossların durma süresi
	Allies: number?, -- çağrılan asker sayısı
	AllyInterval: number?, -- sn; askerlerin vuruş aralığı
	BossDamage: number?, -- çağrılan bossun vuruşu
	BossInterval: number?, -- sn
	BossRadius: number?, -- stud; çağrılan bossun vuruş alanı
	DamageReduction: number?, -- Duration boyunca alınan hasarın azalması (0.5 = yarısı; stat tavanından ayrı)
	Protection: number?, -- sn; atılma ya da sıçrama bittikten sonra hasar almama süresi (atılırken de almaz)
	BlastRadius: number?, -- stud; yeteneğin bittiği yerdeki patlama
	BlastDamage: number?,
	ProjectileSpeed: number?, -- stud/sn
	BlueRange: number?, -- stud; The Honored One Mavi'sinin çekim noktasının uzaklığı
	SceneTime: number?, -- sn; ultiyi atanın gördüğü sahne (run durmaz; sahnede ve hemen sonrasında hasar almaz)
	SceneColor: Color3?,
	SceneAnimationId: string?, -- sahnede karakterin oynadığı animasyon (Kişi 3); yoksa sadece kamera
}

-- Kendiliğinden çalışan pasifin sayıları (sürekli stat veren pasifler Tiers ile verilir). Alan adları Soul'un davranış
-- modülünde okunur; süreler sn, uzaklıklar stud, oranlar 0.1 = %10.
export type SoulPassive = { [string]: number }

export type SoulConfig = {
	Id: string, -- "soul_crow_ninja"
	DisplayNameKey: string,
	DescriptionKey: string, -- ön ek: metinler <DescriptionKey>.Passive, varsa .Skill ve .Ultimate (Util/SoulInfo)
	ModelName: string,
	IconAssetId: string,
	Rarity: Rarity,
	-- Tier başına stat bonusları. Tier N'de 1..N toplanır.
	Tiers: { StatBonuses },
	ShardCostPerTier: { number }, -- Tier N'yi açmak için gereken shard; uzunluğu Tiers ile aynı, ilki 0
	-- Skill ve Ultimate için src/server/Souls/<id>.luau içinde aynı adlı fonksiyon, Passive için en az bir pasif kancası olmalı.
	Passive: SoulPassive?,
	Skill: SoulAbility?, -- Q (Rare ve üstü)
	Ultimate: SoulAbility?, -- R (Epic ve üstü)
}

------------------------------------------------------------------------
-- Sunucu çalışma zamanı
------------------------------------------------------------------------

-- Sunucuda bir mob: Instance değil, düz tablo.
-- Tablolar havuzdan gelir: ölen mob silinmez, temizlenip yeniden kullanılır.
-- Mob tablosunu bir tick'ten sonrasına saklamayın; Alive false olduysa başka bir moba dönüşmüş olabilir.
export type Mob = {
	Slot: number, -- havuzdaki kalıcı yeri (1..MaxMobs); ağ paketlerinde mobu bu tanımlar
	Uid: number, -- her doğuşta yeni ve tekil (ağ kimliği); havuzdan tekrar çıkınca değişir
	TypeId: string,
	Position: Vector3,
	Health: number,
	MaxHealth: number,
	TargetUserId: number?,
	Alive: boolean,
	SpawnTime: number, -- run saatinde doğduğu an
	NextContactTime: number, -- bir sonraki temas hasarının en erken zamanı
	State: { [string]: any }, -- davranış modülünün mob başına verisi; doğuşta temizlenir
}

-- Bir dalga: StartTime..EndTime arasında aktif. Aynı anda birden fazla dalga aktif olabilir.
export type WaveEntry = {
	MobId: string,
	Weight: number, -- bu dalgada seçilme ağırlığı
}

export type Wave = {
	StartTime: number, -- run başından saniye
	EndTime: number,
	SpawnsPerSecond: number,
	MaxAlive: number, -- bu dalganın kendi doğurduğu moblar için üst sınır
	Mobs: { WaveEntry },
}

-- Run'ın boss zaman çizelgesi: Time sn'de BossId doğar. Kind = "MainBoss" olan boss ölünce run kazanılır.
export type BossSpawn = {
	Time: number, -- run başından saniye
	BossId: string,
	Difficulties: { string }?, -- verilirse boss sadece bu zorluklarda gelir (Config/Difficulty Id'leri)
	PauseSpawnsBefore: number?, -- boss gelmeden önceki bu kadar sn yeni mob doğmaz (boss öncesi nefes)
}

export type WaveSetConfig = {
	Id: string, -- "waves_test"
	Waves: { Wave },
	Bosses: { BossSpawn }?, -- Time'a göre artan sırada; yoksa run boss'suz (sonsuz) sürer
	-- Dakikaya göre mob güçlenmesi (bosslar hariç). Can: doğuşta ×(1 + HealthPerMinute × dakika), sonra sabit.
	-- Hasar: vuruş anında ×(1 + DamagePerMinute × dakika). Zorluk ve oyuncu sayısı çarpanlarına eklenir (çarpılır).
	HealthPerMinute: number?,
	DamagePerMinute: number?,
}

-- Run sonu özeti (sunucu -> istemci, RunEnded). Altın oyuncuya özel: öldüğü ana kadar kazandığı.
-- Hata kaydı (Config/ErrorLog): sunucu ve istemci hataları toplanır, sunucular arası özet test panelinde.
export type ErrorLogSettings = {
	Enabled: boolean,
	StoreName: string, -- MemoryStoreSortedMap adı (sürümlü)
	Expiration: number, -- sn; bir hata bu kadar süre tekrar görülmezse özetten düşer
	FlushInterval: number, -- sn; sunucu biriktirdiğini bu aralıkla özete yazar
	MaxUnique: number, -- sunucu başına tutulan farklı hata sayısı (fazlası sayılır ama yazılmaz)
	MaxMessageLength: number, -- mesaj bu uzunlukta kesilir
	MaxShown: number, -- panelde gösterilen hata sayısı
	IncludeWarnings: boolean, -- sunucu warn() çıktıları da toplanır
	ClientBatch: number, -- istemci bir pakette en fazla bu kadar hata gönderir
	ClientSendInterval: number, -- sn; istemci en sık bu aralıkla gönderir
	ClientMaxPerSession: number, -- istemci oturum başına en fazla bu kadar farklı hata gönderir
	Ignore: { string }, -- bu düz metinleri içeren mesajlar toplanmaz (Roblox'un kendi gürültüsü)
}

export type ErrorLogEntry = {
	Kind: string, -- "Server" | "Warning" | "Client"
	Message: string, -- sayılar "#" ile değiştirilmiş, kesilmiş
	Source: string, -- script adı / ilk satır
	Count: number,
	Last: number, -- os.time()
}

-- Lobideki bir liderlik tablosu (Config/Leaderboard Boards).
export type LeaderboardBoard = {
	Id: string, -- "Survival" | "Kills"; nitelik adlarında kullanılır (Board_<Id>, BoardBest_<Id>)
	Stat: string, -- "EndlessWave" (Endless Night'ta ulaşılan dalga) | "RunKills" (run'daki öldürme)
	StoreName: string, -- OrderedDataStore adı; asla değişmez
	MaxValue: number, -- bundan büyük değer yazılmaz
	BoardName: string, -- pano parçası Workspace.Lobby.<BoardName>
	GuiName: string, -- istemcinin kurduğu SurfaceGui'nin adı
	Position: Vector3, -- yer tutucu panonun merkezi
	Facing: Vector3, -- yer tutucu panonun ön yüzünün baktığı yön (XZ)
	TitleKey: string,
	ValueKey: string, -- "{0}" = skor
	EmptyKey: string,
	YouKey: string, -- "{0}" = oyuncunun bu haftaki en iyisi
	YouNoneKey: string,
}

export type LeaderboardSettings = {
	TopCount: number,
	RefreshInterval: number,
	ShowBoard: boolean, -- false: lobide pano çizilmez (skorlar yine yazılır)
	BoardSize: Vector3,
	Boards: { LeaderboardBoard },
}

-- Tablodaki bir sıra (istemciye giden).
export type LeaderboardEntry = {
	Rank: number,
	UserId: number,
	Name: string,
	Value: number,
}

-- Arayüz sesleri (Config/Sounds). Sadece istemci; alanların açıklaması Config dosyasında.
export type SoundConfig = {
	Id: string, -- "rbxassetid://..."; boşsa ses atlanır
	Volume: number,
	MinInterval: number?, -- sn
	Voices: number?,
	PitchVariance: number?,
	Speed: number?, -- çalma hızı (varsayılan 1)
	StartAt: number?, -- sn; dosyanın bu anından başlar
	EndAt: number?, -- sn; dosyanın bu anında kısılarak biter
	FadeTime: number?, -- sn; EndAt'ten önceki kısılma (varsayılan 0.6; kısa seslerde küçük olmalı)
	ReplacesClick: boolean?,
	Bass: number?, -- dB; bu sesin bası (düşük frekans) bu kadar artar (0..10)
}

-- Boss giriş/ölüm sinematiği (Config/BossCinematics). Süreler denge değildir ama run'ı durdurur.
export type BossCinematicBoss = {
	IntroAnimation: string?, -- modelde "Intro" animasyonu yoksa oynayan saldırı animasyonu (Animations içindeki ad)
	Color: Color3?, -- VFX ve isim yazısının rengi
	SkipIntro: boolean?, -- true: bu bossta giriş sinematiği yok
	SkipDeath: boolean?, -- true: bu bossta ölüm sinematiği yok
}

export type BossCinematicSettings = {
	Enabled: boolean,
	IntroDuration: number, -- sn; run bu kadar durur
	DeathDuration: number,
	DefaultColor: Color3,
	Bosses: { [string]: BossCinematicBoss }, -- boss ID -> ayar; listede olmayan boss varsayılanla oynar
}

-- Oyun müzikleri (Config/Music). Sadece istemci; alanların açıklaması Config dosyasında.
export type MusicTrack = {
	Id: string, -- "rbxassetid://..."; boşsa müzik atlanır
	Volume: number, -- genel yüksekliğin üstüne çarpan
}

export type MusicStage = {
	From: number, -- ana boss'un geliş zamanının oranı (0..1)
	Track: string,
}

-- Ayarlar ekranı (Config/Settings).
export type PlayerSettingItem = {
	Id: string, -- profilde tutulur, değişmez
	Kind: "Volume" | "Toggle",
	Default: number | boolean,
}
export type PlayerSettingsConfig = {
	VolumeStep: number, -- yüzde
	Items: { PlayerSettingItem },
}

export type MusicSettings = {
	Enabled: boolean,
	Volume: number,
	DuckVolume: number,
	DuckTime: number, -- sn
	FadeIn: number, -- sn
	FadeOut: number, -- sn
	Crossfade: number, -- sn
	BossFadeOut: number, -- sn
	BossGap: number, -- sn
	VictoryQuiet: number, -- sn
	Tracks: { [string]: MusicTrack },
	Lobby: { string },
	Stages: { MusicStage },
	Endless: { string },
	Bosses: { [string]: string }, -- boss ID'si -> müzik
	MidBoss: string,
	MainBoss: string,
}

export type SoundSettings = {
	MasterVolume: number,
	Sounds: { [string]: SoundConfig },
	ChestSounds: { [string]: string }, -- sandık nadirliği -> kapak açılınca çalan ses
	ChestOpenings: { [string]: string }, -- sandık nadirliği -> açılışın başından sonuna çalan ses (varsa ChestSounds çalmaz)
	SoulSounds: { [string]: string }, -- Soul nadirliği -> ses
	SoulRevealDelay: number, -- sn
	EquipSounds: { [string]: string }, -- ekipman yuvası -> ses
	HurtVoice: string, -- varsayılan HurtVoices anahtarı
	HurtVoices: { [string]: { string } },
	HurtVoiceWords: { [string]: { string } }, -- HurtVoices anahtarı -> karakter parçasının adındaki kelimeler
	HurtMinInterval: number, -- sn
	WeaponVolume: number, -- tüm silah seslerinin çarpanı (0..1)
	TeammateVolume: number, -- takım arkadaşının silah seslerinin çarpanı (0..1)
	MaxWeaponSounds: number, -- aynı anda çalan en fazla silah sesi
	WeaponTreble: number, -- dB; tüm silah seslerinin tizi bu kadar değişir (negatif = kısık, -30..0)
	WeaponSoundGap: number, -- sn; bir silahın aynı anının en kısa tekrar aralığı
	WeaponSoundGaps: { [string]: { [string]: number } }, -- silah ID'si -> an -> WeaponSoundGap yerine geçen aralık
	WeaponSounds: { [string]: { [string]: { string } } }, -- silah ID'si -> an -> sırayla çalan sesler
	ChargeLead: number, -- sn; Charge sesi atıştan bu kadar önce
	BossVolume: number, -- tüm boss seslerinin çarpanı (0..1)
	BossSoundGap: number, -- sn; aynı saldırının sesinin en kısa tekrar aralığı
	BossSounds: { [string]: { [string]: { string } } }, -- boss ID'si -> saldırı ID'si -> sırayla çalan sesler
	BossLayers: { [string]: { [string]: { string } } }, -- aynı düzen; BossSounds sesiyle aynı anda, üstüne çalar
	AbilityVolume: number, -- tüm Soul yetenek seslerinin çarpanı (0..1)
	AbilitySounds: { [string]: { [string]: { string } } }, -- Soul ID'si -> an -> sırayla çalan sesler
	PassiveSoundGap: number, -- sn; bir Soul'un pasif sesinin en kısa tekrar aralığı
	PassiveSharedGap: number, -- sn; oyuncunun herhangi iki pasif sesi arasındaki en kısa süre
	PassiveAlwaysHeard: { [string]: boolean }, -- pasif sesi iki aralığa da takılmayan Soul'lar
}

-- Mobların üstünde uçan hasar sayıları (Config/DamageNumbers). Sadece görsel; denge değil.
export type DamageNumberSettings = {
	Enabled: boolean,
	ShowTeammates: boolean, -- false: oyuncu sadece kendi hasarını görür
	MaxPerTick: number, -- sunucu: oyuncu başına bir tick'te gönderilen en fazla sayı (kritler önce)
	MaxVisible: number, -- istemci: ekrandaki en fazla sayı (havuz boyu; dolunca en eskisi yeniden kullanılır)
	Lifetime: number, -- sn
	RiseHeight: number, -- ömrü boyunca yükseldiği stud
	HeightOffset: number, -- mob modelinin tepesinden ne kadar yukarıda doğar (stud)
	Spread: number, -- üst üste binmesin diye yatayda rastgele kayma (stud)
	TextSize: number,
	CritTextSize: number,
	Color: Color3,
	CritColor: Color3,
	TeammateColor: Color3,
	StrokeColor: Color3,
}

export type EndlessSettings = {
	Enabled: boolean,
	XpScale: number, -- Endless Night'ta moblardan düşen XP çarpanı (0 = XP yok, seviye atlanmaz)
	GoldScale: number, -- Endless Night'ta moblardan düşen altın çarpanı (0 = altın yok, sadece ödül çarpanı büyür)
	WaveSet: string, -- Config/Waves
	WaveLength: number,
	CheckpointEvery: number,
	MultiplierPerWave: number, -- dalga başına ödül çarpanı artışı
	MaxMultiplier: number, -- ödül çarpanının tavanı
	HealthPerWave: number,
	DamagePerWave: number,
	SpawnRatePerWave: number,
	FastSpeed: number, -- x2 hız düğmesi açıkken dalga saatinin hız çarpanı (1 = kapalı)
	FastVoteRatio: number, -- 0..1; x2 hızın açılması için gereken oy oranı (portaldan çıkmamış oyuncular)
	PortalName: string,
	PortalOffset: Vector3,
	PortalRadius: number,
	PortalPromptHold: number, -- sn; çıkış portalında "Çık"a (E) basılı tutma süresi (0 = tek basış)
}

-- Run haritaları (Config/Maps). Harita modeli (Kişi 3) Workspace'te ya da ServerStorage.Maps'te
-- `ModelName` adıyla durur; içinde oyuncu doğma parçası (Lobby.RunSpawnName), mob doğma noktaları
-- (MobSpawnName) ve boss doğma noktası (BossSpawnName) aranır.
-- Mobların bulunabileceği alan (XZ kutusu, eksenlere hizalı). Moblar bunun dışında doğmaz ve dışına çıkamaz.
export type MapArea = {
	Center: Vector3, -- kutunun merkezi (Y kullanılmaz)
	Size: Vector3, -- X ve Z kenarları (stud; Y kullanılmaz)
	Round: boolean?, -- true: kutu yerine içine sığan daire
}

export type MapPlaceholder = {
	Origin: Vector3, -- yer tutucu arenanın merkezi (zemin hizası)
	Size: number, -- kare zeminin kenarı (stud)
}

export type MapConfig = {
	Id: string, -- "map_endless_keep"; kayıtlarda / TeleportData'da tutulur, değişmez
	NameKey: string, -- Localization anahtarı
	ModelName: string,
	WaveSet: string, -- Config/Waves: bu haritanın dalgaları ve bossları
	EndlessWaveSet: string?, -- Endless Night dalgaları; yoksa Config/EndlessNight.WaveSet
	Placeholder: MapPlaceholder?, -- model yoksa kurulacak düz arena (yoksa kurulmaz)
	-- Mob alanı. Haritada MobAreaName adlı bir parça varsa o kullanılır; yoksa bu; yer tutucu
	-- arenada zemin. Hiçbiri yoksa moblar sınırsız (oyuncunun etrafındaki halka).
	MobArea: MapArea?,
	-- MobArea'nın ölçüldüğü andaki model pivotu (dosyadaki konum). Model başka yere konursa (Insert from
	-- File modeli kameranın önüne taşıyabilir) alan da aynı kadar kaydırılır. Yoksa MobArea dünya koordinatıdır.
	ModelPivot: Vector3?,
}

-- Config/Skies: SkyService'in Lighting.Sky'a, Lighting'e ve Lighting.Atmosphere'e yazdığı özellikler.
export type SkyBox = {
	SkyboxFt: string,
	SkyboxBk: string,
	SkyboxLf: string,
	SkyboxRt: string,
	SkyboxUp: string,
	SkyboxDn: string,
	SunTextureId: string,
	MoonTextureId: string,
	CelestialBodiesShown: boolean,
	StarCount: number,
	SunAngularSize: number,
	MoonAngularSize: number,
}

export type SkyLighting = {
	ClockTime: number, -- 0..24; gece ~0
	Brightness: number,
	ExposureCompensation: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShift_Top: Color3,
	GeographicLatitude: number, -- güneşin yatıklığı (gölgelerin yönü)
}

export type SkyAtmosphere = {
	Color: Color3,
	Decay: Color3,
	Density: number,
	Haze: number,
	Glare: number,
	Offset: number,
}

-- Ekran efektleri: Lighting'deki ColorCorrection (EndlessKeepGrade), Bloom ve SunRays.
export type SkyEffects = {
	Grade: { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 },
	Bloom: { Intensity: number, Size: number, Threshold: number },
	SunRays: { Intensity: number, Spread: number },
}

export type SkyProfile = {
	Sky: SkyBox,
	Lighting: SkyLighting,
	Atmosphere: SkyAtmosphere,
	Effects: SkyEffects,
}

export type SkySettings = {
	Lobby: SkyProfile, -- lobide ve gökyüzü verilmemiş run haritalarında
	LobbyNight: SkyProfile, -- Studio'da lobinin gecesini denemek için (Workspace "SwarmLobbyNight")
	Maps: { [string]: SkyProfile }, -- Config/Maps Id -> o haritanın run'ındaki gökyüzü
}

-- Config/MapEffects: bir run haritasının istemcide çizilen canlı efektleri (MapEffectsController).
export type WaterLayer = {
	Name: string, -- haritadaki MeshPart'ın adı
	Transparency: number,
	LowTransparency: number, -- düşük detayda (telefon, düşük grafik kalitesi); 1 = çizilmez
	Tile: number, -- dokunun bir tekrarı (stud); katman bu kadar kayınca başa döner
	Velocity: Vector2, -- kayma hızı (stud/sn; X, Z)
}

export type MapEffectProfile = {
	SurfaceClearance: number, -- stud; kamera su yüzeyine bundan fazla yaklaşamaz (altındaki yansıma görünmesin)
	Water: { WaterLayer },
	Embers: { Name: string, Rate: number, LowRate: number }, -- ParticleEmitter'lı parça ve saniyedeki köz
	Ripple: {
		Template: string, -- haritadaki halka MeshPart'ı
		Stride: number, -- stud; bu kadar yürüyünce bir halka çıkar
		Life: number, -- sn
		StartRadius: number,
		EndRadius: number,
		Transparency: number, -- halkanın çıktığı andaki saydamlığı
		Color: Color3,
	},
	Boundary: {
		Radius: number, -- arena sınırı (stud); merkez MobArea parçasıdır
		Near: number, -- sınıra bu kadar yaklaşınca parıltı başlar
		Spread: number, -- parıltının oyuncunun iki yanına yayılması (stud)
		Height: number,
		Transparency: number, -- sınıra değerken en belirgin hâli
		Color: Color3,
	},
}

export type MapEffectSettings = {
	LowQualityLevel: number, -- oyuncunun elle seçtiği grafik kalitesi bu ve altındaysa düşük detay
	Maps: { [string]: MapEffectProfile }, -- Config/Maps Id
}

export type MapSettings = {
	Default: string, -- seçim yapılmamışsa
	StorageName: string, -- kullanılmayan harita modellerinin durduğu ServerStorage klasörü
	MobSpawnName: string, -- haritadaki mob doğma noktası parçalarının adı
	BossSpawnName: string, -- boss doğma noktası parçasının adı
	MobAreaName: string, -- haritadaki mob alanı parçasının adı (görünmez kutu; Kişi 3)
	PlayerSpawnAtCenter: boolean, -- oyuncu doğma noktası mob alanının ortasına taşınır
	MobSpawnMaxDistance: number, -- doğma noktası oyuncudan en fazla bu kadar uzakta seçilir (stud)
	Maps: { MapConfig },
}

export type RunSummary = {
	-- Complete: rehberin kısa ilk run'ı süresinde bitti. Escaped: Endless Night'tan portalla çıktı.
	-- Fallen: Endless Night'ta düştü (son checkpoint ödülü).
	Result: "Victory" | "Defeat" | "Complete" | "Escaped" | "Fallen",
	EndlessWave: number?, -- Endless Night'ta ulaşılan dalga (Escaped / Fallen)
	Multiplier: number?, -- uygulanan ödül çarpanı (Escaped / Fallen)
	Time: number, -- sn
	Kills: number, -- takımın öldürdüğü mob + boss
	Level: number, -- takım seviyesi
	Gold: number, -- bu oyuncunun kazandığı, profile yazılan
	ReturnIn: number, -- sn; lobiye dönüşe kalan süre
	Difficulty: string, -- oynanan zorluk modu ID'si
	Map: string?, -- oynanan harita ID'si
	Unlocked: string?, -- bu run'la açılan yeni zorluk modu ID'si (varsa)
	Chests: { [string]: number }, -- bu oyuncunun kazandığı chest'ler (tip ID -> adet), profile yazıldı
	-- Yenilgi ekranı (takım düştü): ödül gösterilir ama henüz yazılmadı; biri dirilirse run sürer.
	-- Kalan süre ReplicatedStorage "DefeatAt" / "DefeatHeld" niteliklerinde.
	Pending: boolean?,
}

-- Swarm motorunun genel ayarları (src/shared/Config/Swarm.luau).
-- Lobi ve run'a geçiş (Config/Lobby).
export type LobbyPortal = {
	Id: string, -- "portal_1"; parça adı ve TeleportData'da kullanılır
	Position: Vector3, -- lobi haritasındaki yeri (zemin hizası)
	Difficulty: string, -- bu portaldan girilen run'ın zorluk modu (Config.Difficulty.Modes[i].Id)
}

-- Hile koruması ayarları (Config/Security).
export type RemoteLimit = {
	Rate: number, -- saniyede izin verilen istek (ortalama)
	Burst: number, -- art arda izin verilen en fazla istek
}

export type SecuritySettings = {
	-- İstemci -> sunucu remote'ları. Burada olmayan remote'a gelen her istek ihlal sayılır.
	Remotes: { [string]: RemoteLimit },
	ViolationWindow: number, -- sn; ihlaller bu pencerede sayılır
	KickAfterViolations: number, -- pencerede bu kadar ihlal olursa oyuncu atılır (0 = atma)
	SpeedCheckInterval: number, -- sn; oyuncu hız kontrolü aralığı
	SpeedTolerance: number, -- WalkSpeed çarpanı (gecikme ve itmeler için pay)
	SpeedSlack: number, -- stud; her kontrolde ek pay
	SpeedStrikes: number, -- art arda bu kadar aşımda oyuncu son geçerli yerine geri alınır
	TeleportDistance: number, -- stud; izinden bu kadar fazla tek sıçrama ışınlanmadır, hemen geri alınır
	-- sn; sunucu oyuncuyu ışınlayınca istemcinin yeni yeri kabul etmesi için beklenen süre. Bu sürede
	-- istemciden gelen eski konum (gecikme) geçerli sayılmaz; süre dolunca oyuncu hedefe yeniden konur.
	TeleportGrace: number,
	TeleportRetries: number, -- istemci hedefi kabul etmezse en fazla kaç kez yeniden konur
	-- Test paneli (bedava sandık, bilet, altın, parça): Studio'da herkese, yayınlanmış oyunda sadece
	-- oyunun sahibine ve bu listedeki UserId'lere açık. Kapalı alfadan önce liste boşaltılır.
	TesterUserIds: { number },
	TestPanelForEveryone: boolean, -- true: test paneli herkese açık (sadece kapalı test; yayından önce false)
	TestGrants: { Chests: number, Tickets: number, Gold: number, Shards: number, ReviveStones: number, Weapons: number },
}

-- Zorluk modu (Config/Difficulty). Çarpanlar Normal'e göre.
export type DifficultyMode = {
	Id: string, -- "Easy"; kayıtta bu tutulur, asla değişmez
	NameKey: string, -- görünen ad (Strings)
	MobHealth: number, -- mob ve boss canı
	MobDamage: number, -- moblardan oyuncuya gelen hasar (BossDamage yoksa bosslardan da)
	BossDamage: number?, -- bosslardan oyuncuya gelen hasar (yoksa MobDamage)
	BossHealth: number?, -- boss canı (yoksa MobHealth)
	BossCooldown: number?, -- boss saldırı bekleme süreleri çarpanı (yoksa 1); uyarı süreleri değişmez
	BossSpeed: number?, -- boss hareket hızı çarpanı (yoksa 1)
	Gold: number, -- run altını
	Chests: number, -- chest sayısı (F3-4)
}

export type DifficultySettings = {
	-- Sırayla: ilki baştan açık; bir modu zaferle bitirmek sıradakini açar.
	Modes: { DifficultyMode },
}

export type LobbyZone = {
	Id: string, -- "zone_gacha" (Soul Tapınağı), "zone_shop" (Mağaza) ...; istemci ekranı bu ID ile bağlar
	NameKey: string, -- bölgenin üstündeki yazı (Localization anahtarı)
	Position: Vector3, -- yer tutucu diskin yeri (model varsa modelin yeri kullanılır)
	Color: Color3, -- yer tutucu diskin rengi
}

export type LobbySettings = {
	MapModelName: string?, -- lobi haritası: Workspace kökündeki Model (run sunucusunda silinir)
	MapClientModule: string?, -- ReplicatedStorage'daki istemci mesh modülü (lobide bir kez çağrılır; run'da silinir)
	MapSigns: { [string]: string }, -- lobi haritasındaki sabit yazı -> metin anahtarı (istemci oyuncunun dilinde çizer)
	SpawnPosition: Vector3, -- lobi doğma noktası (Workspace.Lobby'de SpawnLocation yoksa yer tutucu burada)
	WalkSpeed: number, -- lobide taban yürüme hızı (stud/sn); run'daki StatRules.BaseWalkSpeed
	Portals: { LobbyPortal },
	Zones: { LobbyZone }, -- lobideki bölgeler (Soul Tapınağı, Mağaza, Envanter, Sandık, Ödül ...)
	ZoneRadius: number, -- bölge yuvarlağının yarıçapı (stud, XZ)
	ZoneLabelHeight: number, -- yer tutucu bölgenin adının zeminden yüksekliği (stud)
	PortalRadius: number, -- portal alanının yarıçapı (stud, XZ)
	PortalPrompt: boolean, -- true: alana girmek yetmez, etkileşim tuşuna (ProximityPrompt "Katıl") basılır
	PortalPromptHold: number, -- sn; tuşu basılı tutma süresi (0 = tek basış)
	MaxPlayers: number, -- bir portaldan aynı run'a giden en fazla oyuncu (1..4)
	MinPlayers: number, -- geri sayımın başlaması için gereken oyuncu
	Countdown: number, -- sn; MinPlayers dolunca başlar
	FullCountdown: number, -- sn; portal dolunca geri sayım buna kısalır
	TeleportRetries: number, -- teleport başarısız olursa tekrar deneme sayısı
	RunWaitTime: number, -- run sunucusu: beklenen oyuncular gelmezse run bu kadar sn sonra yine başlar
	InviteTimeout: number, -- sn; parti daveti bu sürede kabul edilmezse düşer
	PartyRequestLimit: number, -- bir oyuncunun PartyRequestWindow sn içinde gönderebileceği en fazla parti isteği
	PartyRequestWindow: number,
	ResultScreenTime: number, -- run sunucusu: run bitince sonuç ekranı bu kadar sn kalır, sonra lobiye dönülür
	ReviveShieldTime: number, -- sn; dirilen oyuncu bu süre hasar almaz (ForceField)
	SpawnShieldTime: number, -- sn; arenaya konan oyuncu bu süre hasar almaz (harita yüklenirken)
	-- stud; run'da oyuncu doğma noktasının bu kadar altına düşerse (zeminden geçti) arenaya geri konur
	FallRecoverDepth: number,
	ReviveWindow: number, -- sn; herkes düşünce yenilgi ekranından önce diriltme için beklenen süre
	RevivePromptHold: number, -- sn; diriltme taşı satın alma penceresi açıkken sayacın en fazla durduğu süre
	ReviveReceiptWait: number, -- sn; satın aldıktan sonra dirilene kadar sayacın en fazla durduğu süre
	ReviveSafeRadius: number, -- stud; dirilme yeri seçilirken bu yarıçaptaki mob sayısı en aza indirilir
	ReviveSearchRings: { number }, -- stud; çapanın çevresinde denenen halkaların yarıçapları
	ReviveSearchGrid: number, -- mob alanına yayılan aday ızgarasının bir kenarı (1 = ızgara yok)
	ReviveEdgeMargin: number, -- stud; mob alanının kenarına bundan yakın yerde dirilinmez
	ReviveCenterWeight: number, -- alanın kenarındaki aday bu kadar mob varmış gibi cezalanır (orta 0)
	RunSpawnName: string, -- run başında oyuncuların konduğu haritadaki parça (Kişi 3 ile sözleşme)
}

-- Lobideki antrenman alanı (Config/Training).
export type TrainingSettings = {
	Enabled: boolean,
	ZoneId: string, -- girince ışınlayan lobi bölgesi (Config/Lobby Zones)
	DummyMobId: string, -- kukla (Config/Mobs)
	ArenaPosition: Vector3, -- zeminin ortası (dünya)
	ArenaSize: number, -- kare zeminin bir kenarı (stud)
	SpawnOffset: Vector3, -- oyuncunun geldiği yer, ArenaPosition'a göre
	DummyOffset: Vector3, -- kuklanın yeri, ArenaPosition'a göre
	ReturnOffset: Vector3, -- çıkışta konulan yer, bölgenin merkezine göre
	ReenterDelay: number, -- sn; ışınlamadan sonra bölgenin beklediği süre
	DpsWindow: number, -- sn; DPS penceresi
	StatsInterval: number, -- sn; göstergenin güncellenme aralığı
	DummyHitDamage: number, -- "kukla vursun" açıkken bir vuruşun taban hasarı
	DummyHitInterval: number, -- sn; vuruş aralığı
	OncePerRunCooldown: number, -- sn; run'da bir kez olan ulti alanda bu kadar sonra yeniden hazır olur
	DownProtection: number, -- sn; canı biten oyuncunun canı dolar ve bu süre hasar almaz
}

-- Hesap / profil başlangıç değerleri (Config/Account).
-- Soul roll (gacha) ayarları: Config/Gacha.
export type GachaPity = {
	Rarity: Rarity, -- bu nadirlik ya da üstü
	Every: number, -- en geç bu kadar roll'da bir gelir (ör. 10 roll'da en az bir Epic)
}
export type GachaBanner = {
	Id: string, -- "banner_standard"
	DisplayNameKey: string,
	-- Nadirlik ağırlıkları. Soul'u olmayan nadirlik çekilişe girmez; oranlar kalanlara göre yeniden
	-- hesaplanır ve UI'a o yüzdeler gider (Progression/Gacha.Odds).
	RarityWeights: { [Rarity]: number },
	Pity: { GachaPity },
	-- Roll başına bilet. Biletler Robux ile satıldığı için biletle roll "ücretli rastgele ürün"dür:
	-- PolicyService kısıtlı oyuncuda kapalıdır (ComplianceService).
	TicketCost: number,
	GoldCost: number?, -- roll başına altın; nil = altınla roll yok
	MultiCount: number, -- çoklu roll'da kaç roll (ör. 10)
}
export type GachaSettings = {
	DefaultBanner: string,
	Banners: { [string]: GachaBanner },
	-- Zaten sahip olunan Soul çıkarsa o nadirliğin shard'ından bu kadar verilir.
	DuplicateShards: { [Rarity]: number },
}

-- Run sonu chest'leri (Config/Chests).
export type ChestType = {
	Id: string, -- "chest_common"; kayıtta bu tutulur, asla değişmez
	Rarity: Rarity, -- görünen ad Rarity.<nadirlik>; açınca bu nadirlikte bir ekipman garantidir (F3-5)
	Bonus: { [Rarity]: number }?, -- fazladan item'lar: her nadirlik ayrı çekilir, 0.25 = %25 şansla bir tane
	-- item'a ek silahlar: Chances[i] en az i silah çıkma şansı (artmaz), her birinin nadirliği ağırlıklı çekilir
	Weapon: { Chances: { number }, Rarities: { [Rarity]: number } },
	Weight: number, -- çekilme ağırlığı (oransal)
	IconAssetId: string, -- "rbxassetid://0" = henüz yüklenmedi, ikon gizli
}
export type ChestSettings = {
	RoundLength: number, -- sn; run bu uzunlukta raundlara bölünür
	Sources: { Round: number, MidBoss: number, MainBoss: number }, -- chest puanı (zorlukla çarpılır)
	Types: { [string]: ChestType },
	FirstRoundChest: string, -- ilk raundu tamamlayamayana verilen garanti chest tipi
}

-- Ekipman (Config/Items, Config/Equipment).
export type EquipmentSlot = "Head" | "Body" | "Hands" | "Feet" | "Ring" | "Amulet"
export type ItemConfig = {
	Id: string, -- "item_ring_lotus_ring"; kayıtta bu tutulur, asla değişmez
	Rarity: Rarity?, -- item'ın tek nadirliği (tier); sadece Retired olanlarda boş olabilir
	Slot: EquipmentSlot,
	DisplayNameKey: string,
	IconAssetId: string,
	ModelName: string?, -- karakterde görünen model (assets/Items); sadece VisibleSlots yuvalarında
	Retired: boolean?, -- true: sandıktan çıkmaz, eski kayıtlarda çalışmaya devam eder
	StatPool: { StatName }, -- item'ın statları; nadirlik baştan kaç tanesinin kullanılacağını belirler
}
export type StatRange = { Min: number, Max: number }
export type EquipmentSettings = {
	Slots: { EquipmentSlot },
	VisibleSlots: { EquipmentSlot }, -- kuşanılınca karakterde görünen yuvalar
	StatsPerRarity: { [Rarity]: number },
	RarityPower: { [Rarity]: number },
	StatRanges: { [StatName]: StatRange }, -- Sıradan, Seviye 1 aralığı
	LevelPower: number, -- seviye başına taban değere eklenen oran
	MaxLevel: number,
	UpgradeCost: { Base: number, Growth: number, Rarity: { [Rarity]: number } },
	SellGold: { [Rarity]: number },
	SellRefund: number, -- yükseltmeye harcanan altının satışta geri dönen oranı
	Copies: { [Rarity]: { number } }, -- seviye atlamak için gereken kopya: 2. seviyeden MaxLevel'a kadar
	Weapons: { -- silahın kalıcı seviyesi (Progression/WeaponLevel)
		DamagePerLevel: number,
		CostRarity: { [Rarity]: number },
		CopyGold: { [Rarity]: number },
	},
}
-- Profildeki item (kısa format). Seed item'ın kimliğidir (profilde tekil). Aynı item tekrar çıkınca Copies artar.
export type Item = {
	Id: string,
	Rarity: Rarity,
	Level: number,
	Seed: number,
	Copies: number, -- yedek kopyalar (item'ın kendisi hariç)
}
-- Profildeki silahın kalıcı seviyesi ve yedek kopyaları; kayıt yoksa seviye 1, kopya 0.
export type WeaponProgress = { Level: number, Copies: number }

-- Pasif ağaç (Config/PassiveTree).
-- Stat dışı ağaç ödülleri (düğüm başına; toplam = açılmış düğümlerin toplamı).
export type TreePerk =
	"CardRerolls" -- run başına kart yenileme hakkı (kart ekranında "Yenile")
	| "CardBanishes" -- run başına kartı havuzdan çıkarma hakkı (o run boyunca bir daha çıkmaz)
	| "BonusChestChance" -- run sonunda +1 chest ihtimali (0.05 = %5)
	| "OfflineGoldPerHour" -- oyunda değilken saatte kazanılan altın (lobiye girince verilir)
	| "DailyLoginGold" -- günlük giriş ödülüne eklenen altın
	| "FriendGoldBonus" -- run'da Roblox arkadaşın varsa run altınına oran (0.05 = +%5)
export type TreeDirection = "Left" | "Right" | "Up" | "Down" | "UpLeft" | "UpRight" | "DownLeft" | "DownRight"
-- Bir dal: aynı ödülü veren art arda düğümler (Hasar I, Hasar II ...). Config/init dalları düğümlere açar.
export type PassiveTreeBranch = {
	Key: string, -- düğüm ID'leri "node_<Key>_<kademe>"; Key ve kademe yayınlandıktan sonra değişmez
	NameKey: string, -- dalın adı; ekranda sonuna kademe numarası (1, 2 ...) eklenir
	Tiers: number, -- kaç kademe
	NumberOffset: number?, -- görünen numaraya eklenen (Silah Yuvası III'ten başlar: 2)
	From: string?, -- hangi dalın Key'inden çıkar (nil = ortadaki Yetenek Ağacı); o dal listede önce yazılır
	FromTier: number?, -- From dalının kaçıncı kademesinden çıkar (varsayılan 1)
	Direction: TreeDirection, -- ekranda hangi yöne uzar (her kademe bitişik bir altıgen)
	FirstStep: TreeDirection?, -- ilk kademe başka yöne (komşu altıgen doluysa)
	BaseCost: number, -- 1. kademenin altın fiyatı
	CostGrowth: number, -- her kademede fiyat çarpanı (1.2 = %20 pahalanır)
	Costs: { number }?, -- kademe fiyatları elle (verilirse BaseCost/CostGrowth yerine)
	Stats: StatBonuses?, -- kademe başına stat bonusu
	Perks: { [TreePerk]: number }?, -- kademe başına stat dışı ödül
	WeaponSlots: number?, -- kademe başına ek silah yuvası
	SoulSlots: number?, -- kademe başına ek Soul slotu
	Ids: { [number]: string }?, -- eski (yayınlanmış) düğüm ID'leri: kademe -> ID
}
-- Açılmış düğüm (Config/init üretir; dalın bir kademesi).
export type PassiveTreeNode = {
	Id: string, -- "node_xxx"; kayıtta bu tutulur, asla değişmez
	NameKey: string,
	Branch: string, -- dalın Key'i
	Tier: number, -- daldaki kademe (1..)
	Number: number, -- görünen numara (Tier + NumberOffset)
	Cost: number, -- altın
	Requires: { string }, -- önce açılması gereken düğümler (listede bundan önce)
	Column: number, -- ekrandaki sütun (ortası 0, sola eksi)
	Row: number, -- ekrandaki satır (ortası 0, yukarı eksi)
	Stats: StatBonuses?, -- kalıcı stat bonusu
	Perks: { [TreePerk]: number }?,
	WeaponSlots: number?, -- ek silah yuvası
	SoulSlots: number?, -- ek Soul slotu
}
-- Config/PassiveTree dosyasının kendisi.
export type PassiveTreeConfig = {
	Branches: { PassiveTreeBranch },
	MaxSoulSlots: number, -- Soul slotu tavanı (ağaç + satın alma)
	OfflineMaxHours: number, -- çevrimdışı altının en fazla kaç saati sayılır
	OfflineMinMinutes: number, -- bundan kısa aralar sayılmaz (run'a gidip gelmek gibi)
}
-- Config.PassiveTree (dallar düğümlere açılmış hali).
export type PassiveTreeSettings = PassiveTreeConfig & {
	Nodes: { PassiveTreeNode },
}

-- Mağaza (Config/Shop).
export type ProductGrant = {
	Tickets: number?,
	Chests: { [string]: number }?,
	ReviveStones: number?,
	SoulSlots: number?,
}
export type ShopProduct = {
	Key: string,
	ProductId: number, -- Developer Product ID (0 = henüz oluşturulmadı)
	NameKey: string,
	DescKey: string,
	Grant: ProductGrant,
	Limit: number?,
	Requires: string?,
	PaidRandom: boolean?,
	BlockedByPass: string?,
	IconAssetId: string?, -- mağaza kartındaki ikon; yoksa sandık veren üründe sandığın ikonu ("rbxassetid://0" = gizli)
}
export type ShopGamePass = {
	Key: string,
	GamePassId: number, -- 0 = henüz oluşturulmadı
	NameKey: string,
	DescKey: string,
	GoldBonus: number?,
	SoulSlots: number?,
	AutoRoll: boolean?,
	IconAssetId: string?, -- mağaza kartındaki ikon ("rbxassetid://0" = gizli)
}
export type ShopSettings = {
	ReviveProduct: string, -- run'da ölüp taşı olmayana açılan ürün (Grant.ReviveStones vermeli)
	Products: { ShopProduct },
	GamePasses: { ShopGamePass },
}

export type DailyReward = {
	Gold: number?,
	RollTickets: number?,
	Chests: { [string]: number }?, -- chest ID (Config/Chests) -> adet
}
-- Ödül kodları ve topluluk ödülü (Config/Community).
export type CommunitySettings = {
	GroupId: number, -- Roblox grubu
	GroupReward: DailyReward, -- gruba üye olana bir kez
	CodesConfigKey: string, -- Creator Hub > Configs'teki JSON kaydının adı
	MaxCodeLength: number,
	MaxCodeReward: { Gold: number, RollTickets: number, Chests: number }, -- tek kodun üst sınırı
}
export type DailyQuestKind = "Kills" | "Runs" | "RunMinutes" | "OpenChests" | "SoulRolls"
export type DailyQuest = {
	Id: string, -- "quest_..." (profilde tutulur, değişmez)
	Kind: DailyQuestKind,
	Target: number,
	Reward: DailyReward,
}
export type DailySettings = {
	LoginRewards: { DailyReward }, -- giriş serisinin günleri (sonra baştan döner)
	QuestsPerDay: number,
	Quests: { DailyQuest },
}

export type AchievementKind =
	"Kills"
	| "Runs"
	| "RunMinutes"
	| "OpenChests"
	| "SoulRolls"
	| "Victories"
	| "EndlessWave"
	| "SoulsOwned"
	| "DifficultiesCleared"
export type AchievementConfig = {
	Id: string, -- "ach_..." (profilde tutulur, değişmez)
	NameKey: string,
	Kind: AchievementKind,
	Target: number,
	Reward: DailyReward,
}
export type AchievementSettings = {
	Achievements: { AchievementConfig },
}

export type OnboardingSettings = {
	FreeRollBanner: string, -- bedava ilk roll'un banner'ı (Config/Gacha)
	FreeRollMinRarity: Rarity, -- bedava ilk roll en az bu nadirlikte
	FirstRunTime: number, -- sn; herkes rehberdeyse ilk run bu süre sonunda "Complete" ile biter
	FirstRunDifficulty: string, -- rehberin götürdüğü portalın zorluk modu
	FirstRunChest: string, -- ilk run'da hiç chest kazanılmadıysa verilen chest (Config/Chests)
}

export type AccountSettings = {
	StartingWeapons: { string }, -- yeni hesabın sahip olduğu silahlar (evrim olmayan)
	StartingEquippedWeapon: string, -- run'a bununla girilir; StartingWeapons içinde olmalı
	MaxItems: number, -- profildeki en fazla ekipman item'ı (kayıt boyutu sınırı)
}

export type SwarmSettings = {
	TickRate: number, -- saniyede mob güncellemesi
	MaxMobs: number, -- sunucudaki canlı mob üst sınırı (havuz boyutu)
	SpawnRadiusMin: number, -- oyuncudan bu kadar uzakta doğar (stud)
	SpawnRadiusMax: number,
	SpawnSafeDistance: number, -- hiçbir oyuncunun bu kadar yakınında mob doğmaz (stud)
	SpawnContactGrace: number, -- dalga mobu doğduktan sonra bu kadar sn temas hasarı vermez
	DespawnDistance: number, -- tüm oyunculardan bu kadar uzaklaşan mob geri yakına alınır
	ContactRange: number, -- mob Hitbox'ına eklenen temas payı (stud)
	ContactDamageInterval: number, -- aynı mobun iki temas hasarı arası (saniye)
	GridCellSize: number, -- uzamsal ızgara kare boyu (stud); en büyük mob Hitbox çapından küçük olamaz
	SeparationStrength: number, -- 0..1: bir geçişte çakışmanın ne kadarı çözülür (1 = tamamı)
	SeparationIterations: number, -- tick başına itişme geçişi sayısı (kalabalıkta sıkışmayı azaltır)
	DefaultWaveSet: string,
	-- İstemci çizimi (MobRenderer)
	MaxRenderedMobs: number, -- istemci başına aynı anda çizilen en fazla mob; en yakınlar önce
	-- Kalite ayarı (istemci): FPS düşükse çizilen mob sayısı MinRenderedMobs'a kadar iner, yükselince geri çıkar.
	MinRenderedMobs: number,
	QualityLowFps: number, -- bunun altında çizilen mob sayısı QualityStep kadar azalır
	QualityHighFps: number, -- bunun üstünde QualityStep kadar artar (MaxRenderedMobs'a kadar)
	QualityStep: number,
	QualityCheckInterval: number, -- sn; FPS bu aralıkla ölçülür
	RenderRefreshInterval: number, -- hangi mobların çizileceği kaç saniyede bir yeniden seçilir
	AnimationDistance: number, -- bu mesafeden (stud) uzaktaki moblarda animasyon kapalı
	MobModelScale: number, -- normal mob modellerinin görsel büyütmesi (bosslar ve vuruş alanı hariç)
	BossModelScale: number, -- boss modellerinin görsel büyütmesi (vuruş alanı hariç)
	-- Kemik animasyonu aynı anda en fazla bu kadar (en yakın) mobda oynar. Kalite ayarı çizilen mob
	-- sayısını düşürünce bu sınır da aynı oranda düşer.
	MaxAnimatedMobs: number,
	LargeMobHeight: number, -- istemci model boyu (stud) bu ve üstüyse mob büyük sayılır (aşağıdaki iki ayar)
	LargeAnimationDistance: number, -- büyük mobların animasyonu bu mesafeye (stud) kadar oynar
	MaxAnimatedLargeMobs: number, -- aynı anda animasyonlu en fazla büyük mob (küçüklerin bütçesinden ayrı)
	InterpolationSnapDistance: number, -- istemci: tick'te bundan uzun sıçrayan mob kaydırılmaz, yerine konur
	-- Mermiler
	MaxProjectiles: number, -- sunucuda aynı anda uçan en fazla mermi (havuz boyutu)
	DefaultWeapon: string, -- profilde kuşanılmış silah yoksa run başında verilen silah
	MainBossStopsWaves: boolean, -- true: ana boss gelince yeni dalga mobu doğmaz (sahadakiler kalır)
	-- Ara boss doğduktan sonra Duration sn (run saati) dalga mobu doğuş hızı RateMultiplier, dalga sınırı
	-- (MaxAlive) MaxAliveMultiplier ile çarpılır.
	MidBossSpawnSlowdown: { Duration: number, RateMultiplier: number, MaxAliveMultiplier: number },
	MinBossGap: number, -- bir boss öldükten sonra sıradakinin en erken gelişi (sn)
	BossWaveHold: number, -- sıradaki boss gelemiyorsa dalga saati Time'ından bu kadar sn önce bekler
	PlayerScaling: PlayerScaling,
}

-- Oyuncu sayısına göre çarpanlar: her liste 4 elemanlı, [n] = run'da n oyuncu varken.
-- Doğuş anında uygulanır (oyuncu çıkarsa yeni doğanlar azalır, var olanlar değişmez).
export type PlayerScaling = {
	MobHealth: { number }, -- mob canı
	BossHealth: { number }, -- boss canı
	SpawnRate: { number }, -- dalga SpawnsPerSecond
	MaxAlive: { number }, -- dalga MaxAlive (havuz sınırı MaxMobs yine geçerli)
}

-- İstemcinin çizebildiği görsel adları (Config/Visuals). Ağda dizideki sıra numarasıyla gider.
export type VisualSettings = {
	ShotHits: { [string]: string }, -- mermi adı -> çarptığı düşmanda çizilen efekt
	ArrowChargeTime: number, -- sn; Quincy / Echo Arrow oku atıştan bu kadar önce oyuncunun yanında belirir (sadece görsel)
	Projectiles: { string },
	Effects: { string },
}

-- Run içi ilerleme: takım XP'si, seviye atlama ve kart seçimi (Config/Progression).
export type ProgressionSettings = {
	XpBase: number, -- 1 -> 2 için gereken XP
	XpPerLevel: number, -- her seviyede gereken XP'ye eklenen miktar
	XpScalePerExtraPlayer: number, -- 1'den fazla her oyuncu için gereken XP çarpanına eklenir (0.5 = +%50)
	PickTimeout: number, -- saniye; seçmeyen oyuncuya rastgele kart
	CardOptions: number, -- seviye başına sunulan kart sayısı
	EvolveSceneTime: number, -- saniye; evrim sahnesi sürerken run bekler
	NewWeaponWeight: number, -- yeni silah kartının çekiliş ağırlığı (pasif kart = 1)
	UpgradeWeaponWeight: number, -- silah yükseltme kartının çekiliş ağırlığı (pasif kart = 1)
	MaxWeapons: number, -- run'da aynı anda taşınabilecek silah
	-- Bu seviyeye kadarki (dahil) her teklifte en az 1 silah kartı (yeni, yükseltme ya da evo) olur.
	EarlyWeaponGuaranteeLevels: number,
	-- Oyuncu bir silahını evrimleştirdiyse bu seviyeye kadar (dahil) yükseltme kartı ağırlığı
	-- EarlyEvolvedUpgradeMultiplier ile çarpılır (erken ikinci evo nadir olsun).
	EarlyEvolvedLevels: number,
	EarlyEvolvedUpgradeMultiplier: number,
	-- Erken dönemde (ilk evo'dan önce FirstEvoLevels'a kadar, sonra EarlyEvolvedLevels'a kadar) yükseltme
	-- kartı ağırlığı. Sonrasında UpgradeWeaponWeight kullanılır.
	EarlyUpgradeWeaponWeight: number,
	-- İlk evo kuralı: oyuncunun evosu yokken bu seviyeye kadar (dahil) öncü silahın (en yüksek seviyeli)
	-- yükseltme kartı her teklifte FirstEvoUpgradeChance[yuva sayısı] ihtimalle doğrudan konur.
	FirstEvoLevels: number,
	FirstEvoUpgradeChance: { number }, -- indeks = silah yuvası (1..); fazlası son değeri kullanır
	-- Bir silahın ulaşabileceği en yüksek seviye. Evrimin 1. seviyesi numara almaz; evrimler tek seviyelidir
	-- (MaxLevel = 1), yani evrimden sonra seviye yoktur.
	WeaponMaxLevel: number,
	MaxOrbs: number, -- yerdeki en fazla XP orb'u (dolunca değer var olan orb'a eklenir)
	BossXpVacuum: boolean, -- boss gelince haritadaki tüm XP orb'ları toplanır
	MainBossBonusLevels: number, -- ana boss gelince verilen bedava seviye (0 = yok)
	-- Kart nadirliği: taban ağırlıklar ve nadirliğin pasif kart bonusuna çarpanı
	RarityWeights: { [Rarity]: number },
	RarityBonusMultiplier: { [Rarity]: number },
	-- Luck etkisi: nadirlik sırası k (Common = 0) olan ağırlık (1 + Luck * LuckRarityScaling)^k ile çarpılır
	LuckRarityScaling: number,
}

-- Seviye atlayınca sunulan bir kart.
export type CardKind = "NewWeapon" | "UpgradeWeapon" | "Evolve" | "Passive"
export type CardOption = {
	Kind: CardKind,
	Id: string, -- silah veya pasif kart ID'si (Evolve'da evrimleşecek silah)
	Level: number, -- seçilirse ulaşılacak seviye
	Rarity: Rarity?, -- sadece pasif kartlarda (bonus çarpanı); silah kartının rengi Config.Weapons[id].Rarity
}
-- Kart ekranındaki kalan haklar (pasif ağaçtan; run başına). CardOffer ile istemciye gider.
export type CardCharges = { Rerolls: number, Banishes: number }

-- Hasarın kaynağı: analitik, krit hesabı ve ödül paylaşımı için.
export type DamageSource = {
	Owner: Player?,
	SourceId: string, -- "weapon_kunai", "soul_crow_ninja", "boss_stone_golem"
	LifeSteal: number?, -- her isabette sahibi bu kadar iyileşir (Bloodshot)
	LifeStealPerSecond: number?, -- can çalmanın saniyedeki üst sınırı (oyuncu başına)
	Raw: boolean?, -- true: sahibin Damage/krit/boss statları uygulanmaz, can çalmaz (hasar yansıtma)
	-- Vuran mob ve o andaki Uid'si (oyuncuya hasarda). Mob tabloları havuzdan gelir: Uid değiştiyse başka bir mobdur.
	Mob: Mob?,
	MobUid: number?,
}

-- Oyuncunun yanında savaşan mob: ctx.SummonAlly ve ctx.ConvertMob.
export type AllySpec = {
	Group: string, -- ctx.CountAllies bununla sayar
	Duration: number, -- sn
	Damage: number, -- taban hasar; sahibin statları uygulanır
	Interval: number, -- sn; vuruş aralığı
	Radius: number?, -- stud; verilirse vuruş alana yayılır
	AttackId: string?, -- boss ise vururken oynatılan saldırı animasyonu
	EffectId: string, -- altındaki gölge
	Source: DamageSource,
}

-- Süreli hasar (yanma, zehir): ctx.BurnMob.
export type BurnSpec = {
	Kind: string, -- aynı Kind üst üste binmez, süresi yenilenir
	DamagePerSecond: number,
	Duration: number, -- sn
	Source: DamageSource,
	EffectId: string?, -- yanan mobun altında tekrar eden efekt
}

export type ProjectileSpec = {
	Origin: Vector3,
	Direction: Vector3, -- XZ düzleminde yön (normalize edilir)
	Speed: number, -- stud/sn
	Range: number, -- bu kadar yol alınca biter
	Pierce: number, -- kaç moba çarpınca biter
	Damage: number, -- TABAN hasar; Damage statı ve krit vuruşta DealDamage'de uygulanır
	HitRadius: number, -- merminin yarıçapı; mobun HitboxRadius'una eklenir
	VisualId: string, -- istemcinin çizeceği görsel (Assets/Projectiles/<VisualId>)
	Bounces: number?, -- delme hakkı bitince en yakın vurulmamış moba kaç kez seker (math.huge = süre dolana kadar)
	BounceRange: number?, -- sekme hedefi arama yarıçapı (stud); sekmeden sonraki uçuş menzili de bu
	BossHitLimit: number?, -- aynı atıştan aynı bossa en fazla kaç mermi hasar verir (VolleyHits ile birlikte)
	VolleyHits: { [number]: number }?, -- aynı atıştaki mermilerin paylaştığı sayaç: boss Uid -> vuruş
	Lifetime: number?, -- saniye; dolunca mermi biter (yoksa sadece menzil bitirir)
	NoHit: boolean?, -- true: mobla çarpışmaz, sadece görsel uçar (hasarı silah kendisi verir; Lava Staff topu)
	OnlyTargetUid: number?, -- varsa mermi sadece bu Uid'li moba çarpar, diğerlerinin içinden geçer (Quincy Arrow)
	OnHit: ((mob: Mob) -> ())?, -- vuruştan (hasardan) sonra çağrılır (Echo Arrow yankısı)
}

-- Mobun oyuncuya attığı mermi (EnemyProjectiles). Yarıçapı içine giren ilk oyuncuya hasar verip biter.
export type EnemyProjectileSpec = {
	Origin: Vector3,
	Direction: Vector3, -- XZ düzleminde yön (normalize edilir)
	Speed: number, -- stud/sn
	Range: number, -- bu kadar yol alınca biter
	Damage: number, -- taban hasar; zorluk çarpanı ve oyuncunun DamageReduction'ı DamagePlayer'da
	HitRadius: number, -- merminin yarıçapı (stud); oyuncu gövdesine eklenir
	VisualId: string, -- istemcinin çizeceği görsel (Config.Visuals.Projectiles'ta olmalı)
	-- Aynı tabloyu paylaşan mermiler (bir salvo) bir oyuncuya en fazla bir kez vurur; diğerleri içinden geçer.
	HitGroup: { [Player]: boolean }?,
}

-- Sadece görsel efekt (alan vuruşu, patlama). Oyun mantığı yok.
export type EffectSpec = {
	EffectId: string, -- istemcinin çizeceği efekt (Assets/Effects/<EffectId>)
	Position: Vector3,
	Radius: number, -- stud; Length varsa çizginin yarım genişliği
	Direction: Vector3?, -- XZ yönü: modelin önü (-Z) buraya bakar (kesik, dalga). Verilmezse dönmez.
	-- Verilirse efekt, Position'dan Direction boyunca bu kadar uzanan tek bir çizgidir (Sun Axe ateşi). Anchor ile kullanılmaz.
	Length: number?,
	-- Verilirse efekt Duration sn boyunca bu hızla (XZ, stud/sn) kayar (dalga, hortum, bulut). Anchor ile kullanılmaz.
	Velocity: Vector3?,
	Duration: number?, -- sn (en fazla 5); sadece Velocity ile
	-- Yolu değişen, kısa aralıkla yenilenen efektte hep aynı numara verilir (Core/EffectTrack): istemci yeni parça
	-- çizmek yerine aynı parçanın yolunu düzeltir. Sadece Velocity ile.
	Track: number?,
	-- Verilirse efekt bu oyuncuya bağlı çizilir: ekranda kaldığı sürece karakteriyle birlikte hareket eder
	-- (etrafında dönen ya da elinden çıkan görseller için). Yerde kalması gereken efektlerde verilmez.
	Anchor: Player?,
}

-- Oyuncunun çevresinde dönen görseller (Petal Blades). Silah bunu kısa aralıklarla yeniler: istemci aynı parçaları
-- sürekli kendisi döndürür, yenilenmezse kaldırır.
export type OrbitSpec = {
	EffectId: string, -- parçanın efekti (Assets/Effects/<EffectId>)
	Owner: Player,
	Radius: number, -- stud; bir parçanın alanı
	Angle: number, -- rad; ilk parçanın şu anki açısı (x = cos, z = sin)
	Spin: number, -- rad/sn
	Count: number,
	OrbitRadius: number, -- stud
	SecondCount: number, -- ters dönen iç halka (0 = yok)
	SecondOrbitRadius: number,
}

-- Boss saldırısından önce yere çizilen uyarı (sadece görsel). Süre boyunca içi dolar, bitince kaybolur.
export type TelegraphSpec = {
	Shape: "Circle" | "Line" | "Cone",
	Position: Vector3, -- Circle: merkez; Line/Cone: başlangıç noktası (boss)
	Direction: Vector3, -- Line/Cone: XZ yönü (birim); Circle'da kullanılmaz
	Length: number, -- Circle: yarıçap; Line: boy; Cone: yarıçap (stud)
	Width: number, -- Line: genişlik (stud); Cone: açı (derece); Circle'da kullanılmaz
	Duration: number, -- saniye
}

-- Motor bağlamı: içerik modüllerinin motorla konuşmasının TEK yolu.
-- İçerik modülü servis require etmez, Instance yaratmaz, RemoteEvent kullanmaz.
-- SwarmService (F1-2/F1-3) ve hasar sistemi (F1-6) bunu doldurur; testler sahte bir Context verir.
export type Context = {
	-- Konuma XZ düzleminde en yakın canlı mob (uzamsal ızgaradan). Menzilde yoksa nil.
	FindNearestMob: (position: Vector3, range: number) -> Mob?,
	-- Yarıçap içindeki canlı moblar (XZ düzleminde); sonuç `out` tablosuna yazılır (döngüde tablo yaratmamak için).
	FindMobsInRadius: (position: Vector3, radius: number, out: { Mob }) -> number,
	-- Hasar ver. baseDamage TABAN hasardır: sahibin Damage statı ve krit burada, sunucuda uygulanır.
	-- Silah modülü stats.Damage ile kendisi çarpmaz. Verilen gerçek hasarı döner.
	DealDamage: (mob: Mob, baseDamage: number, source: DamageSource) -> number,
	-- Oyuncuya hasar ver (mob teması, boss saldırısı). DamageReduction burada uygulanır.
	DamagePlayer: (player: Player, baseDamage: number, source: DamageSource) -> (),
	StunPlayer: (player: Player, duration: number) -> (), -- oyuncu bu kadar sn hareket edemez
	-- Oyuncuyu iyileştirir (MaxHealth'i geçmez, ölüyü diriltmez); gerçek iyileşen miktarı döner.
	HealPlayer: (player: Player, amount: number) -> number,
	-- Geçici kalkan: amount kadar hasarı emer, duration sn sonra biter. Üst üste binmez, büyük olan kalır.
	ShieldPlayer: (player: Player, amount: number, duration: number) -> (),
	-- Süreli stat bonusu. Aynı id üst üste binmez, süresi yenilenir. Bonus tablosu sabit olmalı (her çağrıda yaratmayın).
	BuffPlayer: (player: Player, id: string, bonuses: StatBonuses, duration: number) -> (),
	-- Oyuncuyu duration sn'de direction yönünde distance kadar taşır (duvardan geçmez). height: sıçramanın tepesi.
	-- steer: oyuncunun havadayken kendi hareket tuşlarıyla kayma hızı (stud/sn).
	-- hold: vardığı yerde kıpırdamadan durduğu süre (sn). Bitiş noktasını döner.
	DashPlayer: (
		player: Player,
		direction: Vector3,
		distance: number,
		duration: number,
		height: number?,
		steer: number?,
		hold: number?
	) -> Vector3,
	-- Alandaki düşman mermilerini yok eder.
	CutEnemyProjectiles: (position: Vector3, radius: number) -> (),
	-- Oyuncu duration sn hasar almaz.
	ProtectPlayer: (player: Player, duration: number) -> (),
	-- En yüksek canın ratio kadarını kaybettirir; 1 canın altına indirmez, hasar sayılmaz.
	DrainHealth: (player: Player, ratio: number) -> (),
	-- Takımın run seviyesi (antrenman alanında 1).
	GetRunLevel: () -> number,
	-- Oyuncunun canı, en yüksek canının oranı (0..1); karakter yoksa 0.
	GetHealthRatio: (player: Player) -> number,
	-- Oyuncunun Soul'unun run boyunca yaşayan serbest durum tablosu (Source alanı: Soul'un hasar kaynağı).
	GetSoulState: (player: Player) -> { [string]: any },
	-- En önce düşen takım arkadaşını owner'ın yanında diriltir. "NoneDead": düşen yok, "Solo": takım arkadaşı yok.
	ReviveTeammate: (owner: Player, health: number, protection: number) -> "Revived" | "NoneDead" | "Solo",
	-- Mobu XZ'de offset kadar iter (harita alanına kırpılır). Bosslar ve itilemez moblar etkilenmez.
	PushMob: (mob: Mob, offset: Vector3) -> (),
	-- Mobun hızını duration sn boyunca factor ile çarpar (0.6 = %40 yavaş). Bosslar ve itilemez moblar etkilenmez.
	SlowMob: (mob: Mob, factor: number, duration: number) -> (),
	-- Mob duration sn hareket edemez ve saldıramaz. Boss sadece bossDuration verilirse o kadar durur.
	FreezeMob: (mob: Mob, duration: number, bossDuration: number?) -> (),
	-- duration sn boyunca yeni düşman doğmaz: dalga mobu, sıradaki boss, bossun çağırdıkları.
	PauseSpawns: (duration: number) -> (),
	-- Konumda oyuncunun yanında savaşan bir mob doğurur (boss ID'si de olur). Olmadıysa false.
	SummonAlly: (typeId: string, position: Vector3, spec: AllySpec) -> boolean,
	-- Düşmanı oyuncunun yanına geçirir (boss geçmez); süresi bitince ölür. Olmadıysa false.
	ConvertMob: (mob: Mob, spec: AllySpec) -> boolean,
	CountAllies: (owner: Player, group: string) -> number,
	-- Bu run'da bu boss öldürüldü mü.
	WasBossKilled: (bossId: string) -> boolean,
	-- Mob duration sn boyunca bütün oyunculardan bonus kadar fazla hasar alır (0.4 = %40). Bosslara da işler.
	WeakenMob: (mob: Mob, bonus: number, duration: number) -> (),
	-- Süreli hasar. Bosslara da işler.
	BurnMob: (mob: Mob, spec: BurnSpec) -> (),
	IsBurning: (mob: Mob, kind: string) -> boolean,
	-- Sunucu tarafında simüle edilen mermi; istemciye sadece görsel gider.
	SpawnProjectile: (spec: ProjectileSpec, source: DamageSource) -> (),
	-- Sadece görsel efekt (alan hasarını göstermek için). Hasar vermez.
	SpawnEffect: (spec: EffectSpec) -> (),
	DrawOrbit: (spec: OrbitSpec) -> (),
	-- Boss saldırısı uyarısı (yerde, Duration boyunca dolan şekil). Hasar vermez.
	SpawnTelegraph: (spec: TelegraphSpec) -> (),
	-- Dövüş sesi (Config.Sounds.Sounds adı): herkese gider, istemci sahibine göre yüksekliği seçer. Sahibi nil ise
	-- boss sesidir, herkes duyar. Sadece ses.
	PlaySound: (owner: Player?, name: string) -> (),
	-- Boss'un mob çağırması: konumda (harita alanına kırpılır) dalga dışı bir mob doğurur. Havuz doluysa false.
	SpawnMob: (mobId: string, position: Vector3) -> boolean,
	-- Mobun oyuncuya attığı mermi (sunucuda simüle edilir, istemciye sadece görsel gider).
	SpawnEnemyProjectile: (spec: EnemyProjectileSpec, source: DamageSource) -> (),
	-- Mobu ödülsüz kaldırır (XP, altın, öldürme sayısı yok). Kendini patlatan moblar için.
	DespawnMob: (mob: Mob) -> (),
	-- Oyuncunun hesaplanmış statları (Damage, AttackSpeed, ProjectileCount ...).
	GetStats: (player: Player) -> Stats,
	-- Oyuncu karakterinin kök konumu; karakter yoksa nil.
	GetPlayerPosition: (player: Player) -> Vector3?,
	-- Oyuncunun baktığı yön (XZ düzleminde birim vektör); karakter yoksa nil.
	GetPlayerFacing: (player: Player) -> Vector3?,
	-- Bu run'daki canlı oyuncular.
	GetPlayers: () -> { Player },
	-- Run'ın başından beri geçen süre (saniye).
	Now: () -> number,
}

return nil
