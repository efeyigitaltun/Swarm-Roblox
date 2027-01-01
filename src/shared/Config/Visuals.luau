--!strict
-- İstemcinin çizebildiği mermi ve efekt görsellerinin listesi (Kişi 3 ile sözleşme).
-- Silah/Soul modülündeki VisualId ve EffectId bu listede olmalı; ağda sıra numarasıyla gider.
-- Model: ReplicatedStorage.Assets.Projectiles.<ad> / Assets.Effects.<ad>, kök parça "Root".
-- Model yoksa istemci basit bir yer tutucu çizer.
-- Mermi modelinin önü -Z'ye bakar. Efekt modeli dik durur, pivotu zemindedir, önü -Z'dir; Model'deki nitelikler:
--   Radius (sayı): model bu yarıçap için yapıldı; vuruş alanı değişince istemci modeli oranla büyütür. Yoksa büyümez.
--   Lift (sayı): zeminden yükseklik (stud); büyümeden etkilenmez.
-- Efektlerin büyüme, dönme ve sönmesi: client/Util/EffectMotion.
-- Büyüyen efektte sadece Root (tek MeshPart) olur. Çizgi efektleri (FireTrail, FireTongues, FireBurst, LightningArc) 1 stud uzunluğundadır,
-- pivotu ortasındadır; istemci çizginin boyuna uzatır. PetalBlade yaprak kümesidir, uçuş yönüne bakar.
-- BlossomBlade bütün halkadır (yaprak seli): istemci iç içe, ters dönen katmanlarla vuruş alanını doldurur.
-- Yeni ad SONA eklenir (sıra değişirse eski istemciler yanlış görsel çizer).
local Types = require(script.Parent.Parent.Types)

local visuals: Types.VisualSettings = {
	ShotHits = {
		BloodShot = "BloodSpark",
		QuincyArrow = "LightImpact",
		EchoArrow = "LightImpact",
		Icicle = "IceImpact",
		TwinBullet = "TwinHit",
		TwinBulletRed = "TwinHitRed",
		VirtueBullet = "TwinHit",
		SinBullet = "TwinHitRed",
		HornetStinger = "HornetHit",
	},
	-- Quincy / Echo Arrow oku atıştan bu kadar sn önce belirip şarj olur. Atış hızını değiştirmez.
	ArrowChargeTime = 1,
	Projectiles = {
		"Kunai",
		"Shuriken",
		"CannonBall", -- Cannon Demon'un topu (mob mermisi)
		"BloodShot", -- Bloodshot kan mermisi
		"Icicle", -- Ice Age buz sarkıtı
		"Crescent", -- The Demon of the Crescent Moon hilal kesiği (boss mermisi)
		"BossFist", -- Upper Moon Warrior yumruk yağmuru mermisi (~4 stud çap)
		"QuincyArrow", -- Quincy Arrow oku
		"LavaBall", -- Lava Staff lav topu (hedef noktaya uçar, orada patlar)
		"EchoArrow", -- Echo Arrow oku
		"LavaShard", -- Eruption lav parçası (küçük top)
		"CrescentGreatSlash", -- The Demon of the Crescent Moon tek büyük yarım ay kesik (~38 stud; yoksa büyütülmüş Crescent)
		"CrescentSlash", -- The Demon of the Crescent Moon kesik barajı hilali (~19 stud; yoksa büyütülmüş Crescent)
		"CrescentBarrage", -- The Demon of the Crescent Moon her yöne hilal yağmuru (~12 stud; yoksa büyütülmüş Crescent)
		"GiantArrow", -- Vengeful Shinobi dev oku (6 stud geniş, 16 stud uzun)
		"SpiralShuriken", -- Dattebayo dev shurikeni (10 stud çap)
		"RedOrb", -- The Honored One Kırmızı küresi (4 stud çap)
		"TwinBullet", -- Cain & Abel sağ tabanca mermisi (sarı, çok sayıda)
		"HornetStinger", -- Hornet zehirli dikeni
		"RaikoRocket", -- Raiko füzesi (çarpınca "RaikoBlast")
		"Longinus", -- Longinus mızrağı giderken (~6.5 stud geniş vuruş; dönüşü LonginusBack)
		"RuptureSlash", -- Divine Rupture yan kesiği (9 stud geniş)
		"EnumaThrust", -- Enuma saplaması (oyuncudan ileri, 14-18 stud)
		"ElishBeam", -- Elish lazeri (istemci silahın namlusundan uzanan ışın olarak çizer)
		"BlueOrb", -- The Honored One Mavi küresi (4 stud çap), çekim noktasına uçar
		"BlueOrbHold", -- aynı küre çekim noktasında dururken (modeli yoksa BlueOrb kullanılır)
		"SlayerOrbRise", -- The Slayer kızıl kara deliği havaya atılırken (5 stud çap; yüksekliği istemci çizer)
		"SlayerMeteor", -- aynı küre meteor gibi düşerken (modeli yoksa SlayerOrbRise kullanılır)
		"ElishTrail", -- Elish lazerinin yerdeki yanık izi (tek parça; istemci Root'un Z boyunu lazer boyuna uzatır)
		"TwinBulletRed", -- Cain & Abel sol tabanca mermisi (kırmızı)
		"VirtueBullet", -- Sin & Virtue sağ tabanca mermisi (sarı, daha küçük)
		"SinBullet", -- Sin & Virtue sol tabanca mermisi (kırmızı, daha küçük)
		"DivineRupture", -- Divine Rupture mızrağı giderken (Longinus: evrimden önceki)
		"LonginusBack", -- Longinus dönerken: ucu önde, oyuncunun soluna uçar (ışığı arkasında)
		"RuptureBack", -- Divine Rupture mızrağı dönerken
		"ElishThrust", -- Elish ek saplaması (ana atışta saplama çizilmez, silah lazer atar)
		"LonginusTurn", -- en uzak noktada ucu yukarıdan aşıp ters döner; modeli LonginusHeld (istemci: SHOT_FLIPS)
		"RuptureTurn", -- aynısı, Divine Rupture
		"SunAxe", -- Sun Axe: balta oyuncunun yanında belirir, çizgi boyunca fırlar (sadece görsel; istemci: SHOT_THROWS)
		"PrideAxe", -- aynısı, Pride Axe
	},
	Effects = {
		"SpiritPulse", -- silah kaldırıldı; sıra kaymasın diye ad listede kalıyor
		"BossTelegraph", -- kullanılmıyor (boss uyarıları artık TELEGRAPH kaydıyla çiziliyor); sıra kaymasın diye listede
		"ArcSlash",
		"MoonSlash",
		"Lightning", -- yıldırım vuruşu (Position = vurulan mob)
		"StormCloud", -- dolaşan fırtına bulutu (Position = bulut, Radius = altındaki yıldırım alanı)
		"BloatWarning", -- Bloated Spider patlamadan önce uyarı halkası (Radius = patlama alanı)
		"BloatExplosion", -- Bloated Spider patlaması (Radius = patlama alanı)
		"AquaWave", -- Aqua Splash dalgası (Position = dalga ortası, Radius = yarım genişlik)
		"FireTrail", -- Sun Axe çizgisi ve yanan izi (tek çizgi: Length = boy, Radius = yarım genişlik)
		"SandTornado", -- Sand Tornado hortumu (Position = hortum, Radius = vuruş alanı)
		"PetalBlade", -- Petal Blades yaprağı (Position = yaprak, Radius = vuruş alanı)
		"FireBurst", -- Pride Axe alevleri: çizgi boyunca sırayla fışkırır, sonra alçak yanar (istemci 4 studluk parçalarla döşer)
		"IceTrail", -- Ice Walker buz izi parçası (Radius = parça yarıçapı)
		"BloodStar", -- Supernova kan yıldızı, patlamadan önce (Radius = patlama alanı)
		"BloodNova", -- Supernova patlaması (Radius = patlama alanı)
		"LavaBurst", -- Lava Staff topunun patlaması (Radius = patlama alanı)
		"LavaPool", -- Lava Staff yanan lav birikintisi (Radius = birikinti alanı)
		"ArrowEcho", -- Echo Arrow yankı vuruşu (Position = hedef)
		"BeastClaw", -- Desert Bandit pençesi (Position = vurulan mob)
		"DomainSlash", -- Simple Domain User çemberi (Position = oyuncu, Radius = kesilen alan)
		"SaltSplash", -- Greatest Psychic tuz serpmesi (Position = oyuncu, Radius = yavaşlayan alan)
		"HolyWater", -- Goddess of Water iyileştirmesi (Position = oyuncu, Radius = iyileşen alan)
		"DemonFire", -- Demon Girl ateşi, yanan düşmanın altında tekrar eder
		"BloodHammer", -- Blood Fiend kan çekici (Position = inişi, Radius = vuruş alanı)
		"BlackFlame", -- Crow Ninja kara alevi: yanan alan ve yanan düşman (tekrar eder; Util/PrinceVFX)
		"RedMoon", -- Crow Ninja illüzyonu, ulti boyunca tekrar eder (Position = alanın ortası, Radius = alan)
		"ThunderDash", -- Thunderclap atılması (Anchor = oyuncu, Direction = yol, Radius = yolun boyu): şimşek ve kesikler (Util/ThunderclapVFX)
		"StingerStab", -- Insect Pillar saplaması (Position = vurulan mob, Direction = saplayanın yönü, Radius = hedefin boyuna göre; Util/InsectPillarVFX)
		"PoisonMark", -- Insect Pillar zehri, zehirli düşmanın altında tekrar eder
		"ChantCircle", -- Crimson Archwizard büyü çemberi, okurken tekrar eder (Position = oyuncu; Util/ArchwizardVFX çizer)
		"CrimsonExplosion", -- Crimson Archwizard patlaması (Radius = vuruş alanı; Util/ArchwizardVFX çizer)
		"IceBloom", -- Half-Cold Half-Hot buzu (Position = öndeki alanın ortası, Direction = bakılan yön; Util/HalfColdVFX çizer)
		"FireBloom", -- Half-Cold Half-Hot ateşi: aynı alan (Util/HalfColdVFX çizer) ve yanan düşman (model, tekrar eder)
		"HandBloom", -- Devil Child elleri (tutulan düşman ya da ezilen alan; Util/DevilChildVFX çizer)
		"SpinSlash", -- Humanity's Strongest kesiği (Position = vurulan mob, Direction = kesenin yönü; Radius = hedefin boyuna göre; Util/StrongestVFX çizer)
		"SweatBlast", -- Blast God pasif patlaması (Radius = vuruş alanı; Util/BlastGodVFX çizer)
		"HowitzerBlast", -- Blast God inişi (Radius = vuruş alanı; Util/BlastGodVFX çizer)
		"TripleSlash", -- Pirate Hunter Q'sunda kesilen her düşmanda bir kez, üç paralel kesik (Util/PirateHunterVFX)
		"SwordTornado", -- Pirate Hunter kılıç hortumu, tekrar eder (Radius = çekim alanı; Util/PirateHunterVFX)
		"FlameDash", -- Flame Pillar'ın yanan izi (yol boyunca halkalar, tekrar eder; Util/FlamePillarVFX)
		"FlameCharge", -- Flame Pillar ultisi (Anchor = oyuncu, Radius = alanın boyu; tekrar eder): kılıç savurma ve oyuncuya dolanan ateş ejderhası (Util/FlamePillarVFX)
		"WhipSpin", -- Love Pillar kırbaç turu (Position = oyuncu, Radius = vuruş alanı)
		"FoodPlate", -- Mr. Prince yemeği, yerdeyken tekrar eder (Util/PrinceVFX)
		"FireKick", -- Mr. Prince tekmesi (Position = vurulan mob; Util/PrinceVFX)
		"BurningStep", -- Mr. Prince yanan zemini ve yanan düşman (tekrar eder; Util/PrinceVFX)
		"GodspeedSpark", -- Godspeed Assassin elektriği (Position = çarpılan mob)
		"MagicBeam", -- The Slayer ışını (ışın boyunca halkalar)
		"Hellfire", -- The Slayer meteorunun yanan alanı, tekrar eder (Radius = yanan alan)
		"ChakraShare", -- Dattebayo güç paylaşımı, tekrar eder (Position = güç alan oyuncu)
		"SpiralShuriken", -- Dattebayo shurikeninin patlaması (Radius = vuruş alanı)
		"GreatCleave", -- The Black Swordsman biçişi (Position = öndeki alanın ortası)
		"BerserkAura", -- The Black Swordsman zırhı, ulti boyunca tekrar eder (Position = oyuncu)
		"LightningBurst", -- Vengeful Shinobi elektrik patlaması (Radius = vuruş alanı)
		"LightningDash", -- Vengeful Shinobi atılması (yol boyunca halkalar)
		"GiantArrow", -- kullanılmıyor (dev ok artık mermi); sıra kaymasın diye listede
		"BlueVoid", -- The Honored One Mavi, çekerken tekrar eder (Position = çekim noktası)
		"RedBurst", -- The Honored One Kırmızı (Radius = vuruş alanı)
		"EndlessVoid", -- The Honored One ultisi (Position = oyuncu; etki bütün haritada, Radius sadece çizim)
		"ShadowAura", -- Shadow Monarch askerinin altındaki gölge, tekrar eder
		"ShadowSlam", -- Shadow Monarch bossunun vuruşu (Radius = vuruş alanı)
		"ShearCut", -- Grand Shears / Blood Shears kesişi (Position = kesilen yarım dairenin ortası)
		"Bleed", -- Blood Shears kanaması, kanayan düşmanın altında tekrar eder
		"RaikoBlast", -- Raiko füzesinin zehirli patlaması (Radius = vuruş alanı)
		"HeavenSpear", -- Spear of Heaven zincirli mızrak ucu (yörüngede döner, ucu dışarı bakar)
		"SlayerOrb", -- The Slayer şarjda başının üstünde büyüyen kızıl kara delik (oyuncuyu izler)
		"HellBurst", -- The Slayer meteorunun patlaması (Radius = vuruş alanı); sonra Hellfire yanar
		"TsunamiWave", -- Tsunami dalgası (AquaWave gibi; çok daha geniş, kendi modeli)
		"BlossomBlade", -- Blossom Ring yaprak seli: tek halka modeli, istemci iç içe katmanlarla çizer (ORBIT_TIDES)
		"LightningArc", -- Thunderbolt / Storm Cloud zinciri: önceki düşmandan sıradakine çizgi (ucunda LightningContact)
		"LightningContact", -- zincirin çarptığı düşman; istemci LightningArc'ın ucuna çizer
		"DesertStorm", -- Desert Storm hortumu (SandTornado gibi; kum rüzgârlı kendi modeli)
		"FireTongues", -- Sun Axe / Pride Axe yanan çizgisinin alevleri (FireTrail'in üstüne, aynı çizgi)
		"BloodSpark", -- Bloodshot / Supernova mermisi çarpınca (ShotHits) ve çıkarken (istemci çizer)
		"LightCharge", -- Quincy Arrow atılırken parlama (istemci çizer)
		"EchoCharge", -- Echo Arrow atılırken parlama (istemci çizer)
		"LightImpact", -- Quincy / Echo Arrow oku çarpınca (ShotHits)
		"IceImpact", -- Ice Age sarkıtı çarpınca (ShotHits)
		"DesertDust", -- Desert Storm hortumunun dibindeki kum halkası (istemci çizer: Util/EffectLayers)
		"QuincyDraw", -- Quincy Arrow atıştan önce oyuncunun yanında şarj olan oku (izsiz; Radius = ok sayısı, 0 = atıldı)
		"EchoDraw", -- Echo Arrow'un şarj olan oku (QuincyDraw gibi)
		"LightningRing", -- yıldırımın yere çarptığı yerde açılan halka (istemci çizer)
		"LightningSparks", -- yıldırımın yerden sıçrattığı kıvılcımlar (istemci çizer)
		"TwinFlash", -- Cain & Abel / Sin & Virtue sarı mermi atılırken namlu parlaması (istemci çizer)
		"TwinFlashRed", -- aynısı, kırmızı mermi
		"TwinHit", -- Cain & Abel / Sin & Virtue sarı mermisi çarpınca (ShotHits)
		"TwinHitRed", -- aynısı, kırmızı mermi
		"HornetHit", -- Hornet iğnesi çarpınca (ShotHits)
		"SpearBurst", -- Longinus fırlarken (istemci), en uzak noktada ve ele dönünce (sunucu)
		"SpearBurstGold", -- aynısı, Divine Rupture
		"SpearRing", -- Longinus uçarken arkasında açılan halkalar (istemci çizer)
		"SpearRingGold", -- aynısı, Divine Rupture
		"EnumaWeapon", -- Enuma: oyuncunun yanındaki silah; her atışta bir kayıt, geri tepmeyi istemci çizer (Util/RecoilWeapon)
		"ElishWeapon", -- aynısı, Elish
		"EnumaMuzzle", -- Enuma saplanırken namlu patlaması (istemci çizer)
		"ElishMuzzle", -- Elish lazeri çıkarken namlu patlaması (istemci çizer)
		"EnumaHit", -- Enuma saplamasının vardığı yer (istemci çizer)
		"ElishHit", -- Elish ek saplamasının vardığı yer (istemci çizer)
		"BloodCut", -- Blood Shears kesişi; ShearCut gibi, kırmızı makasla (hareketi istemci çizer: Util/ShearCut)
		"ShearBladeR", -- aşağıdakiler makasın parçaları (Util/ShearCut): sağ bıçak
		"ShearBladeL", -- sol bıçak ve perno
		"ShearSweepR", -- bıçağın ardındaki ışık
		"ShearSweepL",
		"ShearArc", -- kesilen yarım dairenin kenarı
		"ShearSnip", -- kapanış parıltısı
		"BloodBladeR",
		"BloodBladeL",
		"BloodGlowR", -- kırmızı makasın ışıyan ağzı
		"BloodGlowL",
		"BloodSweepR",
		"BloodSweepL",
		"BloodArc",
		"BloodSnip",
		"ChanceSpear", -- Last Chance mızrağı (HeavenSpear gibi)
		"HeavenChain", -- aşağıdakiler mızrağın parçaları (Util/ChainSpear): zincir, geçtiği yay, ışıyan işaretler
		"HeavenTrail",
		"ChanceChain",
		"ChanceTrail",
		"ChanceGlow",
		"LonginusHeld", -- Longinus atılmadığı sürece oyuncunun yanında süzülür (Util/HeldSpear; yarıçap = durum)
		"RuptureHeld", -- aynısı, Divine Rupture
		"TsunamiRoll", -- aşağıdakiler Tsunami dalgasının katmanları (Util/EffectLayers): önde yuvarlanan köpük
		"TsunamiFoam", -- sırttan tepeye akan köpük
		"TsunamiSpray", -- tepeden sıçrayan damlalar
		"TsunamiWake", -- dalganın geçtiği yerde kalan köpük
		"AquaRoll", -- Aqua Splash dalgasının aynı katmanları
		"AquaFoam",
		"AquaSpray",
		"AquaWake",
		"BlastGodLeap", -- Blast God Q'su (Anchor = oyuncu): eldivenler, sıçrama hareketi ve avuç ateşi (Util/BlastGodVFX)
		"DevilChildCast", -- Devil Child Q'su (Anchor = oyuncu): hareket ve omuzdaki hayalet eller (Util/DevilChildVFX)
		"HalfColdCast", -- Half-Cold Half-Hot Q'su (Anchor = oyuncu): hareket, buz ve ateş eldiveni (Util/HalfColdVFX)
		"StrongestCast", -- Humanity's Strongest Q'su (Anchor = oyuncu, Direction = hedefe, Radius = hedefe uzaklık): halatlar, uçuş, dönüş, çift kılıç (Util/StrongestVFX)
		"StrongestFinish", -- Humanity's Strongest'ın son kesiği (SpinSlash gibi, daha büyük; Util/StrongestVFX)
		"ThunderCast", -- Thunderclap Q'su (Anchor = oyuncu, Radius = atılma sayısı): çömelme, katana ve kın (Util/ThunderclapVFX)
		"InsectCast", -- Insect Pillar Q'su (Anchor = oyuncu, Direction = en yakın hedefe, Radius = menzil): saplama hareketi, ince kılıç, zehir süresince küçülen tüylü kanatlar (Util/InsectPillarVFX)
		"CrowCast", -- Crow Ninja Q'su (Anchor = oyuncu, Direction = aleve, Radius = aleve uzaklık): göze el götürme, kısa kılıç, bakış çizgisi (Util/CrowNinjaVFX)
		"CrowMoonCast", -- Crow Ninja ultisi (Anchor = oyuncu, Radius = alan): duruş, parlayan göz (Util/CrowNinjaVFX)
		"CrowSeal", -- Crow Ninja ultisinde donan düşmanın altındaki mühür, alan sönünce söner (Util/CrowNinjaVFX)
		"FlameSlash", -- Flame Pillar Q'su (Anchor = oyuncu, Direction = yol, Radius = yolun boyu): alevli kılıç, atılma, kesik (Util/FlamePillarVFX)
		"GodspeedCast", -- Godspeed Assassin Q'su (Anchor = oyuncu, Direction = ilk hedefe, Radius = uzaklığı): iki elin arasını saran şimşek, hedefe boşalma (Util/GodspeedVFX)
		"GodspeedChain", -- Q zinciri: bir hedeften sıradakine çizgi (Util/GodspeedVFX)
		"GodspeedRush", -- Godspeed Assassin ultisi (Anchor = oyuncu, Radius = çarpma alanı): yıldırım formu, yarısında insan formu (Util/GodspeedVFX)
		"PirateDash", -- Pirate Hunter Q'su (Anchor = oyuncu, Direction = yol, Radius = yolun boyu): kılıçlar, atılma, havada kalan kesik çizgileri (Util/PirateHunterVFX)
		"PirateCharge", -- Pirate Hunter Q'sunun duruşu (Anchor = oyuncu): kılıçlar kalkık, büyüyen aura (Util/PirateHunterVFX)
		"PirateSpin", -- Pirate Hunter ultisi (Anchor = oyuncu, Direction = hortuma, Radius = uzaklığı): dönerek savurma (Util/PirateHunterVFX)
		"PrinceKick", -- Mr. Prince tekmesi (Anchor = oyuncu, Direction = hedefe, Radius = uzaklığı): alevli bacak ve hedefe uçan hilal (Util/PrinceVFX)
		"PrinceBlaze", -- Mr. Prince ultisi (Anchor = oyuncu, Radius = yanan alan): bacağını tutuşturma, ulti boyunca yanan bacak (Util/PrinceVFX)
		"LoveCast", -- Love Pillar Q'su (Anchor = oyuncu, Radius = menzil): dönerek art arda savurma, kırbaç kılıç (Util/LovePillarVFX)
		"LoveRush", -- Love Pillar ultisi (Anchor = oyuncu, Radius = menzil): güçlenme pozu, ulti boyunca bedenin çevresinde süzülen namlu (Util/LovePillarVFX)
	},
}

return visuals
