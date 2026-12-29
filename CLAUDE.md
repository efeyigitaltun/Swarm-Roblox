# Swarm

Roblox için anime temalı, co-op (1–4 oyuncu) swarm survivor oyunu. Oyuncular dalga dalga gelen yüzlerce moba karşı otomatik ateş eden silahlarla hayatta kalır, seviye atlayınca kart seçer, run sonunda altın ve chest kazanır. Meta: Soul gacha, ekipman, pasif ağaç, Endless Night modu.

Ekip: Kişi 1 (sistem mimarı, motor/ağ/kayıt/ekonomi), Kişi 2 (içerik: silah, kart, mob, boss, Soul, denge), Kişi 3 (model, UI, VFX). Bu dosya herkesin ve herkesin Claude'unun ortak kural kitabıdır.

## Komutlar

```
rokit install          # rokit.toml'daki araçları kurar (Rojo, Wally, StyLua, Selene)
wally install          # paketleri Packages/ ve ServerPackages/ altına indirir
rojo serve             # Studio'daki Rojo eklentisiyle canlı senkron
rojo build -o Swarm.rbxl
rojo sourcemap -o sourcemap.json   # luau-lsp için
stylua src             # format
selene src             # lint
```

**Rojo uyarısı (7.7.1, Windows):** `rojo serve` açıkken git dal değiştirmek veya PR birleştirmek bir klasörü kısa süre silebilir ve Rojo çöker (`change_processor.rs` NotFound). Dal değiştirdikten sonra `rojo serve`'i yeniden başlatın ve Studio'da Rojo eklentisinden Disconnect + Connect yapın. Claude dal değiştirmeden önce kullanıcıya haber verir.

PR'a girmeden önce `stylua --check src`, `selene src`, `python tools/check_ambiguous_calls.py src`, `python tools/check_localization.py src` ve `python tools/export_localization.py --check` temiz olmalı (son kontrol: `(` ile başlayan satır Luau'da önceki satırın çağrısı sayılır; değeri önce bir local'e atayın). Claude'un `.luau` düzenlemelerinden sonra hook bunu otomatik çalıştırır.

## Harita ve ışık kurulumu (Endless Keep)

Kullanıcı "haritayı çek / kur" derse bunu yapın. Ayrıntı: `maps/README.md`.

- **Işık ve atmosfer** `default.project.json` içindeki `Lighting` düğümünde: özellikler, `Sky`, `Atmosphere`, `Bloom`, `SunRays`, `DepthOfField`, `EndlessKeepGrade`. Değerler lobinindir; run'da haritanın gökyüzü, ışığı ve efektleri `Config/Skies`'tan `SkyService` ile yazılır. `rojo serve` + Connect ile otomatik gelir. Tek istisna: `Lighting.Technology` eklentiyle ayarlanamaz; Studio'da Lighting > Technology = `ShadowMap` elle bir kez yapılır.
- **Harita** `maps/EndlessKeep.rbxm` (Union'larla optimize, ~3.800 part, 20 ışık). Union geometrisi `rojo serve` ile **gelmez**, haritayı `default.project.json`'a eklemeyin, Rojo ile canlı senkronlamayın.
- **Kod + ışık + harita birlikte:** `rojo build build.project.json -o Swarm.rbxl`, sonra bu place'i Studio'da açıp `rojo serve` ile kodu senkronlayın. `build.project.json` = `default.project.json` + `Workspace.EndlessKeep` + `Technology`. `default.project.json`'daki Lighting değişirse ikisini de güncelleyin.
- **Var olan place'e:** Workspace köküne Insert from File ile `maps/EndlessKeep.rbxm` (adı `EndlessKeep` kalır; `MapService` onu `Config/Maps` `ModelName` ile Workspace kökünde arar).
- Kişi 3'ün kendi ana place'ine (Anime Sürüsü) Rojo bağlanmaz: Sky ID'leri farklı hesapta, ışığı ezer.

## Klasör yapısı

```
src/
  shared/                  -> ReplicatedStorage.Shared (sunucu + istemci)
    Types.luau             ortak tipler (WeaponConfig, SoulConfig, MobConfig, Stats ...)
    Config/                TÜM denge verisi. Kod yok, sadece veri.
      init.luau            kayıt defteri + doğrulama: Config.Weapons[id], .Passives, .Souls, .Mobs, .Bosses
      Weapons/  Passives/  Souls/  Mobs/  Bosses/  Waves/  Items/
      Swarm.luau           motor ayarları (TickRate, MaxMobs, doğuş yarıçapı ...)
      Visuals.luau         istemcinin çizebildiği mermi/efekt görsel adları (Kişi 3 ile sözleşme)
      Progression.luau     XP eğrisi, kart seçimi, kart nadirliği ve Luck etkisi
      Difficulty.luau      zorluk modları (Easy/Normal/Hard/Insane çarpanları; sırayla açılır)
      Gacha.luau           Soul roll: banner'lar, nadirlik ağırlıkları, pity, roll maliyeti, kopya shard'ı
      Chests.luau          run sonu chest'leri: raund uzunluğu, kaynak puanları (raund, ara/ana boss), chest tipi ağırlıkları, ilk raund garantisi
      Equipment.luau       ekipman: 6 yuva, nadirliğe göre stat sayısı/gücü, stat aralıkları, yükseltme ve satış fiyatı
      PassiveTree.luau     pasif ağaç dalları (ortadan dört kol + çapraz yan dallar, çoğu 15 kademe): kademe fiyatı, yön, kademe başına stat / yuva / Perks (kart yenileme-sürgün, ekstra sandık, çevrimdışı ve günlük altın, arkadaş bonusu); Config/init dalları düğümlere açar
      Daily.luau           günlük ödül ve görevler: giriş serisi ödülleri, görev havuzu (tür, hedef, ödül), günde kaç görev
      Community.luau       ödül kodları ve topluluk (Roblox grubu) ödülü: grup, ödül, kod başına üst sınır; kodların kendisi Creator Hub Configs'te (docs/odul-kodlari.md), depoya yazılmaz
      Onboarding.luau      yeni oyuncu rehberi: bedava roll banner'ı ve en düşük nadirlik, kısa ilk run süresi, ilk run chest'i
      Achievements.luau    başarımlar: ID, ad anahtarı, tür (öldürme, run, zafer, Endless dalgası, Soul sayısı ...), hedef, ödül
      Leaderboard.luau     lobideki haftalık tablolar (hayatta kalma, öldürme): OrderedDataStore adları, ilk kaç sıra, yenileme aralığı, pano yerleri
      Maps.luau            run haritaları: ID, ad anahtarı, model adı, dalga tablosu (WaveSet), Endless dalgaları, yer tutucu arena; mob/boss doğma noktası parça adları
      EndlessNight.luau    Endless Night: ana boss sonrası sonsuz dalgalar (dalga uzunluğu, dalga başına güç artışı), checkpoint aralığı, ödül çarpanı, çıkış portalı
      ErrorLog.luau        hata kaydı (beta): toplama aralığı, sınırlar, yok sayılan mesajlar
      Shop.luau            mağaza: Developer Product'lar (ID, ne verdiği, limit) ve Game Pass'ler (VIP altın, Soul slotu, otomatik roll)
      Skies.luau           gökyüzü, gün saati ve ekran efektleri: lobide gündüz (LOBBY_IS_NIGHT ile gece, gülen ay), haritaya göre run (Endless Keep = Infinity Castle panoraması); SkyService Lighting'e yazar
      PlayerStats.luau     oyuncu taban statları
      StatRules.luau       stat tavanları/tabanları, taban yürüme hızı
      Lobby.luau           lobi yerleşimi (doğma noktası, oda pedleri, bölgeler), lobide yürüme hızı (`WalkSpeed`), geri sayım, run sunucusunda bekleme
      Account.luau         yeni hesabın başlangıcı ve profil sınırları
      Security.luau        hile koruması: remote hız sınırları (`Remotes`), oyuncu hız kontrolü, test paneli erişimi (`TesterUserIds`, `TestPanelForEveryone`)
      CardImages.luau      seviye kartı görselleri: silah ikonları (`WeaponIcons`) ve pasif ikonları (`PassiveIcons`), asset ID'leri
      SoulScreen.luau      Soul çağırma ekranı: nadirlik renkleri, 3D sahnenin yeri, animasyon süreleri
      UiImages.luau        arayüz görsellerinin asset ID'leri (Soul ekranı, lobi menüsü, parti, envanter)
      DamageNumbers.luau   mobların üstündeki hasar sayıları (sadece görsel; tick başına ve ekranda en fazla kaç sayı)
      Sounds.luau          arayüz sesleri: asset ID'leri (Hidora Games grubuna yüklü olmalı), ses yüksekliği, çalma aralığı, nadirliğe/yuvaya göre hangi ses
      Music.luau           müzikler: asset ID'leri, genel yükseklik, geçiş süreleri, hangi müzik ne zaman (lobi, run aşaması, boss, Endless Night)
      Training.luau        lobideki antrenman alanı: giriş bölgesi, alanın yeri ve boyu, kuklanın yeri, DPS penceresi
      Settings.luau        Ayarlar ekranının listesi: ayar ID'si, türü (ses çubuğu ya da aç/kapat), varsayılanı
      BossCinematics.luau  boss giriş/ölüm sinematiği: süreler (run bu kadar durur), boss başına giriş animasyonu ve renk
    Progression/           Maps (harita bulma, varsayılana düşme, sıradaki), CardRarity (Luck'a göre nadirlik çekme, oranlar), Difficulty (mod açılma kuralı), Gacha (Soul roll, pity, gösterilen oranlar), Chests (chest tipi çekme, oranlar, sayı), Equipment (item statları tohumdan, yükseltme/satış fiyatı), PassiveTree (düğüm açma kuralı, görünürlük, Perks, etkin silah ve Soul yuvası), Onboarding (rehber adımları), PlayerSettings (oyuncu ayarının geçerli değeri ve varsayılanı)
    Stats/                 StatCalculator (taban + kaynaklar, tavanlarla), StatText (stat bonuslarının görünen metni)
    Localization/          Strings (anahtar -> İngilizce metin, ana dil), Translations/tr (Türkçe, aynı dosya adları), Text.Get / Text.Format (oyuncunun dilinde)
    Net/                   Remotes (RemoteEvent'ler), MobProtocol ve ProjectileProtocol (buffer paket formatları)
  server/                  -> ServerScriptService.Server
    Main.server.luau       tek giriş noktası, servisleri sırayla Init + Start eder
    Core/                  içerik altyapısı: WeaponBase, Behaviors (mob/boss/Soul tanım tipleri), Content (kayıt defteri), ServerRole (lobi mi run mı), Analytics (analitik olayları), RewardLedger (run ödül defteri, oyuncu başına), MobSlow (mob yavaşlatma), PlayerSpeed (oyuncu yürüme hızı: lobi ve run tabanı ayrı), RangedMovement (menzilli mobların ortak mesafe koruma hareketi), PromoCodes (ödül kodu kayıtlarını okuma ve denetleme), EffectTrack (hareket eden efektlerin takip numarası), PlayerAttack (oyuncu saldırısının stat kuralları: hasar, krit, mermi; run ve antrenman ortak)
    Swarm/                 motor parçaları: MobPool (havuz), WaveDirector (dalga doğuşu), SpatialGrid (uzamsal ızgara), ProjectileSystem (sunucu mermileri), XpOrbs (XP orb'ları), BossRunner (boss fazları ve uyarılı saldırıları)
    Services/              ComplianceService (PolicyService: ücretli rastgele ürün kısıtı), GachaService (Soul roll), SoulService (Soul kuşanma, slotlar, parçayla Tier açma; yetenek run'da SwarmService'te, antrenman alanında TrainingService'te), EquipmentService (sandık açma, ekipman kuşanma/yükseltme/satma, otomatik altına çevirme), PassiveTreeService (pasif ağaç: altınla düğüm açma, kalıcı stat ve yuvalar), TestService (test paneli: bedava sandık/bilet/altın/parça; Studio, oyunun sahibi ve `Config/Security` `TesterUserIds`), SecurityService (remote hız sınırı, oyuncu hız kontrolü), ErrorLogService (sunucu hata/uyarıları ve istemci hataları; aynı hata tek satırda sayılır, sunucular arası özet MemoryStore `ErrorLog_v1`'de; test panelindeki "Hata kaydı" ve `SwarmDebugCommand:Invoke("errors")`), SwarmService (15 Hz mob döngüsü + Context), StatService (oyuncu statları: taban + kart + ekipman + Soul + pasif ağaç), ProgressionService (takım XP'si, seviye atlama, kart seçimi), MatchService (run yaşam döngüsü: başlangıç, zafer/yenilgi, ödül, lobiye dönüş), LobbyService (portallar + TeleportAsync), PartyService (lobide parti: davet, lider, Roblox Party), DataService, ShopService (mağaza: ProcessReceipt idempotent, kayıt yazılınca onay; Game Pass etkileri), SettingsService (Ayarlar ekranı: oyuncunun seçimlerini denetleyip profilde `Settings`'e yazar), TrainingService (lobide antrenman alanı: `zone_dojo`ya giren boş alana ışınlanır, bütün silah ve evrimleri, bütün Soul'ların pasif / Q / ultisini kuklada dener, isterse kukla ona vurur; run motorundan ayrı, tek kuklalı sade bir Context; ödül ve kayıt yok; `Config/Training`), LeaderboardService (lobide iki haftalık tablo, `Config/Leaderboard` `Boards`: en uzun hayatta kalma = Endless Night dalgası, OrderedDataStore `EndlessWeekly_v1`; bir run'da en çok öldürme, `KillsWeekly_v1`; kapsam `week_<n>`, Pazartesi 00:00 UTC döner), AchievementService (başarımlar: profilde `Stats` sayaçları ve alınanlar; Soul dex: sahip olunan + run'da takım arkadaşında görülen `SeenSouls`), DailyService (günlük giriş serisi ve 3 günlük görev; gün sunucunun UTC saatiyle döner), CommunityService (ödül kodları: liste ConfigService'ten, hesap başına bir kez; topluluk ödülü: üyeliği sunucu sorar), OnboardingService (yeni oyuncu rehberi: silah kuş, bedava roll, kısa ilk run, chest aç; lobide silah kuşanma), MapService (haritalar: açılışta depoya alır, lobide seçim, run'da tek haritayı etkinleştirir ve doğma noktalarını okur), PlayerCollisionService (oyuncular birbirinin içinden geçer: "Players" çarpışma grubu), AvatarVoiceService (hasar sesi: Roblox karakterinin parça adlarına göre erkek/kadın seti, `Config/Sounds` `HurtVoiceWords`; oyuncunun `HurtVoice` niteliği)
    Net/                   MobReplicator (mob doğum/ölüm + toplu konum), ProjectileReplicator (mermi/efekt görseli)
    Dev/                   sadece Studio'da çalışan hata ayıklama araçları (gerçek oyunda çalışmaz)
    Weapons/  Mobs/  Bosses/  Souls/  içerik davranış modülleri (ID ile adlandırılır)
    Data/                  Schema.luau, Migrations.luau
  client/                  -> StarterPlayerScripts.Client
    Main.client.luau       tek giriş noktası, controller'ları sırayla başlatır
<<<<<<< HEAD
    Controllers/           MobSyncController (mob verisini alır), MobRenderer, ProjectileRenderer, OrbRenderer, DamageNumberRenderer (hasar sayıları, havuzlu), LanguageController (oyuncunun dili), RoomController (lobi oda ekranı: harita, zorluk, Başlat, geri sayım), UIController (HUD + kart seçimi + altın), PartyController (parti ekranı, lobideki parti düğmesi, gelen davet kartı), GachaController (Envanter penceresinin Soul tarafı: oranlar, şerit, sonuç, yuvalar, kuşanma), SoulController (Ruhlar ekranı), EquipmentController (Envanter ekranı: ekipman ve başlangıç silahı kuşanma, eşyayı karakterde gizleme), ChestController (Sandıklar ekranı: seçme, otomatik satış, açılma animasyonu, çıkanlar), PassiveTreeController (Pasif ağaç ekranı), ShopController (Mağaza ekranı), DailyController (Günlük ekranı), LeaderboardController (lobideki haftalık tablolar), LobbyMapController (lobi haritasının mesh modülünü bir kez çağırır), LobbyMistController (lobi sisi ve zirve bulutları yavaşça süzülür), LobbySceneController (yüzen koi balıkları, gökyüzü bulutları, lobiye giriş kamerası), LobbySkyController (lobide güneş, gece ayı ve ışık süzmeleri), AchievementController (Başarımlar ve Soul dex ekranı), TrainingController (antrenman alanı: silah, Soul ve seviye seçimi, Q / ulti düğmeleri, DPS göstergesi), OnboardingController (yeni oyuncu rehberi), TestController (test paneli ve hata kaydı, sadece test edenler), ErrorReportController (istemci hatalarını seyrek ve toplu sunucuya gönderir), RunController (boss can çubuğu, düşme ve izleme, run sonu ekranı), BossCinematicController (boss giriş/ölüm sinematiği: kamera, şeritler, isim, VFX; `Config/BossCinematics`), SoundController (düğme, panel, ölüm/diriltme, seviye, raund ve boss sesleri), MusicController (müzikler: lobi, run aşaması, boss, Endless Night; geçişler ve kart seçerken kısılma; `Config/Music`), SettingsController (Ayarlar ekranı, lobide ve run'da: müzik ve efekt sesi, hasar sayıları, sarsıntı, gölge ve ışıltı)
    Util/                  ModelTemplate (havuz için model hazırlama), UiBuild (UI bağlama: Kişi 3'ün şablonu ya da yer tutucu), LobbyZones (lobi bölgeleri: girince ekran açılır, menü düğmesi ışınlar), TelegraphRenderer (boss saldırı uyarıları, havuzlu), ArrowCharge (Quincy / Echo Arrow okunun atıştan önce oyuncunun yanındaki şarjı), RecoilWeapon (Enuma / Elish: oyuncunun yanında duran, atınca geri tepen silah), ShearCut (Grand / Blood Shears: açılıp kapanan dev makas), EffectLayers (Aqua Splash, Tsunami ve Desert Storm'un ek katmanları: köpük, damla, dış hortum, kum halkası), ChainSpear (Spear of Heaven / Last Chance: zincir ve iz), HeldSpear (Longinus / Divine Rupture: atılana kadar oyuncunun yanında süzülür), SoulInfo (Soul açıklama kartı: pasif, Q, ulti; fareyle üzerine gelince, telefonda "i" ya da uzun basma), DesignKit (Figma tasarımını koddan kurma: çerçevesiz ekran (`kit.screen`), gruplar, yazı, renkli kart (`kit.tile`), düğme (`kit.gloss`, `kit.soft`), koyu kutu (`kit.slate`), çubuk, PC/telefon yerleşimi), LobbyMenu (lobinin sağ menü düğmeleri), FullScreen (lobi penceresi açıkken diğer ekranları gizler; `FullScreen.Bind(gui, pencere)`, aynı anda tek pencere), EquipmentView (Envanter ekranının parçaları), ChestView (Sandıklar ekranı), ChestArt (sandık kareleri ve altlıkları), ChestScene (Sıradan, Nadir, Destansı ve Efsanevi sandığın arka planı ve açılış sahnesi), ChestLegendary (Efsanevi açılış: tilkinin yolculuğu ve salon; verisi ChestLegendaryData), ShopView (Mağaza ve oran penceresi), CodesView (Günlük ekranının Kodlar sekmesi), SoulDetail (Soul'un yetenek sayfası), TreeView (Pasif Ağaç ekranı), RoomView (oda ekranı), PartyView (parti ekranı ve davet kartı), EmoteMirror (atılan emote'u sahnedeki karaktere yansıtır), RunView (boss çubuğu, düşme ve sonuç ekranı), TeamStage (oda ve sonuçta takımın karakterleri), CharacterCopy (oyuncunun karakterinin ViewportFrame kopyası), HudView (run HUD'ı, bildirim, yetenek düğmesi), CardStage (kart seçim ekranı ve kart animasyonları), EvolveScene (evrim seçilince oynayan sahne), Motion (kare kare animasyon hesapları, yıldız havuzu), SoulScreenView (Soul çağırma ekranının parçaları), SoulStage (envanterdeki karakter: ViewportFrame, yutma animasyonu), SettingsStore (oyuncunun ayarları istemcide: `IsOn`, `Volume`, `Observe`; değişikliği sunucuya yazdırır), Sfx (arayüz sesi çalma: `Sfx.Play("LevelUp")`, sesler `Config/Sounds`)
=======
    Controllers/           MobSyncController (mob verisini alır), MobRenderer, ProjectileRenderer, OrbRenderer, DamageNumberRenderer (hasar sayıları, havuzlu), LanguageController (oyuncunun dili), RoomController (lobi oda ekranı: harita, zorluk, Başlat, geri sayım), UIController (HUD + kart seçimi + altın), PartyController (lobi parti paneli), GachaController (Envanter penceresinin Soul tarafı: oranlar, şerit, sonuç, yuvalar, kuşanma), SoulController (Ruhlar ekranı), EquipmentController (Envanter ekranı: ekipman ve başlangıç silahı kuşanma, eşyayı karakterde gizleme), ChestController (Sandıklar ekranı: seçme, otomatik satış, açılma animasyonu, çıkanlar), PassiveTreeController (Pasif ağaç ekranı), ShopController (Mağaza ekranı), DailyController (Günlük ekranı), LeaderboardController (lobideki haftalık tablolar), LobbyMapController (lobi haritasının mesh modülünü bir kez çağırır), LobbyMistController (lobi sisi ve zirve bulutları yavaşça süzülür), LobbySceneController (yüzen koi balıkları, gökyüzü bulutları, lobiye giriş kamerası), LobbySkyController (lobide güneş, gece ayı ve ışık süzmeleri), AchievementController (Başarımlar ve Soul dex ekranı), TrainingController (antrenman alanı: silah, Soul ve seviye seçimi, Q / ulti düğmeleri, DPS göstergesi), OnboardingController (yeni oyuncu rehberi), TestController (test paneli ve hata kaydı, sadece test edenler), ErrorReportController (istemci hatalarını seyrek ve toplu sunucuya gönderir), RunController (boss can çubuğu, düşme ve izleme, run sonu ekranı), BossCinematicController (boss giriş/ölüm sinematiği: kamera, şeritler, isim, VFX; `Config/BossCinematics`), SoundController (düğme, panel, ölüm/diriltme, seviye, raund ve boss sesleri), MusicController (müzikler: lobi, run aşaması, boss, Endless Night; geçişler ve kart seçerken kısılma; `Config/Music`), SettingsController (Ayarlar ekranı, lobide ve run'da: müzik ve efekt sesi, hasar sayıları, sarsıntı, gölge ve ışıltı)
    Util/                  ModelTemplate (havuz için model hazırlama), UiBuild (UI bağlama: Kişi 3'ün şablonu ya da yer tutucu), LobbyZones (lobi bölgeleri: girince ekran açılır, menü düğmesi ışınlar), TelegraphRenderer (boss saldırı uyarıları, havuzlu), ArrowCharge (Quincy / Echo Arrow okunun atıştan önce oyuncunun yanındaki şarjı), RecoilWeapon (Enuma / Elish: oyuncunun yanında duran, atınca geri tepen silah), ShearCut (Grand / Blood Shears: açılıp kapanan dev makas), EffectLayers (Aqua Splash, Tsunami ve Desert Storm'un ek katmanları: köpük, damla, dış hortum, kum halkası), ChainSpear (Spear of Heaven / Last Chance: zincir ve iz), HeldSpear (Longinus / Divine Rupture: atılana kadar oyuncunun yanında süzülür), SoulInfo (Soul açıklama kartı: pasif, Q, ulti; fareyle üzerine gelince, telefonda "i" ya da uzun basma), DesignKit (Figma tasarımını koddan kurma: çerçevesiz ekran (`kit.screen`), gruplar, yazı, renkli kart (`kit.tile`), düğme (`kit.gloss`, `kit.soft`), koyu kutu (`kit.slate`), çubuk, PC/telefon yerleşimi), LobbyMenu (lobinin sağ menü düğmeleri), FullScreen (lobi penceresi açıkken diğer ekranları gizler; `FullScreen.Bind(gui, pencere)`, aynı anda tek pencere), EquipmentView (Envanter ekranının parçaları), ChestView (Sandıklar ekranı), ChestArt (sandık kareleri ve altlıkları), ChestScene (Sıradan, Nadir, Destansı ve Efsanevi sandığın arka planı ve açılış sahnesi), ChestLegendary (Efsanevi açılış: tilkinin yolculuğu ve salon; verisi ChestLegendaryData), ShopView (Mağaza ve oran penceresi), CodesView (Günlük ekranının Kodlar sekmesi), SoulDetail (Soul'un yetenek sayfası), TreeView (Pasif Ağaç ekranı), RoomView (oda ekranı), RunView (boss çubuğu, düşme ve sonuç ekranı), TeamStage (oda ve sonuçta takımın karakterleri), TeamScene (onun verisi: diziliş, haritaya özel sahneler `SETS`, yere göre duruşlar), CharacterCopy (oyuncunun karakterinin ViewportFrame kopyası), HudView (run HUD'ı, bildirim, yetenek düğmesi), CardStage (kart seçim ekranı ve kart animasyonları), EvolveScene (evrim seçilince oynayan sahne), Motion (kare kare animasyon hesapları, yıldız havuzu), SoulScreenView (Soul çağırma ekranının parçaları), SoulStage (envanterdeki karakter ve sunak, iki sekmede ortak: ViewportFrame, yutma animasyonu), TabSlide (Ekipman / Soul'lar sekme geçişi), EmoteMirror (atılan emote'u envanterdeki karaktere yansıtır), SettingsStore (oyuncunun ayarları istemcide: `IsOn`, `Volume`, `Observe`; değişikliği sunucuya yazdırır), Sfx (arayüz sesi çalma: `Sfx.Play("LevelUp")`, sesler `Config/Sounds`)
>>>>>>> origin/main
    Dev/                   sadece Studio'da çalışan istemci hata ayıklama araçları
assets/                    -> ReplicatedStorage.Assets (Kişi 3'ün .rbxm modelleri)
maps/                      harita .rbxm'leri (EndlessKeep, KasumiLobby = lobi, `Config/Lobby` `MapModelName`); Rojo ağacında değil, elle ya da build.project.json ile girer (maps/README.md)
art/                       kaynak görseller (kart çerçeveleri, silah ikonları, gökyüzü, UI kiti); Rojo ağacında değil, Roblox'a yüklenip asset ID ile girer (art/README.md)
docs/                      UI sözleşmesi, performans ölçümleri, kapsam belgesi, art stili
tools/                     CI kontrolleri (belirsiz çağrı, lokalizasyon) ve lokalizasyon CSV dışa aktarımı
Packages/, ServerPackages/ Wally çıktısı, git'e girmez
```

Her içerik klasöründe bir `_Template.luau` vardır. Yeni içerik bu şablon kopyalanarak eklenir; `_` ile başlayan modülleri yükleyiciler atlar.

### İçerik modülü sözleşmesi

| Tip | Config (veri) | Davranış (kod) | Zorunlu mu |
| --- | --- | --- | --- |
| Silah | `Config/Weapons/<id>` (`WeaponConfig`) | `server/Weapons/<id>`: `WeaponBase.define({ Id, Fire })` | evet |
| Pasif kart | `Config/Passives/<id>` (`PassiveCardConfig`) | yok, stat sistemi uygular | - |
| Ekipman | `Config/Items/<id>` (`ItemConfig`: yuva + stat havuzu) | yok, statlar chest'ten çıkınca tohumdan üretilir | - |
| Mob | `Config/Mobs/<id>` (`MobConfig`) | `server/Mobs/<id>`: `Behaviors.mob({ Id, Tick })` | hayır (yoksa düz kovalar) |
| Boss | `Config/Bosses/<id>` (`BossConfig`) | `server/Bosses/<id>`: `Behaviors.boss({ Id, Attacks })` | evet, her saldırı ID'si için |
| Soul | `Config/Souls/<id>` (`SoulConfig`) | `server/Souls/<id>`: `Behaviors.soul({ Id, Activate })` | sadece `Ability` varsa |

- Davranış modülleri motorla **sadece** `Types.Context` (`ctx`) üzerinden konuşur: `FindNearestMob`, `FindMobsInRadius`, `DealDamage`, `DamagePlayer`, `StunPlayer`, `PushMob`, `SlowMob`, `SpawnProjectile`, `SpawnEffect`, `SpawnTelegraph`, `SpawnMob`, `SpawnEnemyProjectile`, `DespawnMob`, `GetStats`, `GetPlayerPosition`, `GetPlayerFacing`, `GetPlayers`, `Now` (tam liste ve açıklamalar: `Types.Context`). Servis require etmez, Instance yaratmaz, RemoteEvent kullanmaz. Bu sayede sahte bir `ctx` ile test edilebilir.
- `DealDamage`'e her zaman taban hasar verilir; Damage statı ve krit sadece orada, sunucuda uygulanır. Davranışın denge sayıları da Config'te: silah için `Levels`, mob için `Params`, Soul için `Ability`, boss için `Attacks`. Davranış dosyasında sadece görsel/geometrik sabitler olur.
- Açılışta `Config` ve `Core/Content` her şeyi doğrular (ID = dosya adı, önek, seviye uzunlukları, evrim bağlantıları, eksik davranış). Hata mesajı `[Config] <id>: ...` veya `[Content] <id>: ...` olarak konsola düşer.
- Örnekler: `weapon_kunai` (+ evrimi `weapon_kunai_storm`), pasif kart `passive_swift_feet`, `mob_slime`, `mob_dasher`, `boss_stone_golem`, `soul_crow_ninja`.

### Silah, evo, mob ve boss kuralları (Kişi 2 kararları)

- **Silah seviyesi ve evo:** her kart silahı 5 seviyedir (`MaxLevel = 5`). 5. seviyede yalnızca evo kartı çıkar. Evo tek seviyedir (`IsEvolution = true`, `MaxLevel = 1`): bir daha seviye almaz, kart havuzunda kendi başına çıkmaz. Planda 28 silah var ve hepsinin evosu olacak; ilk sürümde 10. Nadirlik yükseldikçe silah güçlenir; Mythic silah yok.
- **Yuva ve sınırlar:** oyuncu 2 silah yuvasıyla başlar, güçlendirmeyle en fazla 6 olur (kurulu ve çalışıyor, değiştirmeyin). Pasif çeşidinde ve evo sayısında sabit sınır yok; evo sayısını kart oranları dengeler (`Config/Progression`). Hedef: ilk 10 turda ilk evo şansı %50-60, ilk 12 turda en fazla 1 evo, run sonunda ortalama 3-4 evo.
- **DPS hedefleri** (Sv5, bonussuz, sabit 120 mobluk test alanı, 15 Hz, birçok rastgele dizilimin ortalaması; ayrıca üstüne gelen kalabalıkta da bakılır): silahlarda Common ~100, Uncommon ~130, Rare ~160, Epic ~200; evolarda Uncommon ~290, Rare ~350, Epic ~440. Config dosyasının başındaki yorumda ölçülen değer yazılır.
- **Sürekli çalışan silahlar** (dönen yapraklar, kalıcı hortumlar): `Fire` false döner ve kendi zamanlayıcısını tutar; Config'teki `Cooldown` sadece güncelleme aralığıdır. Aynı mobu tekrar vuran silahlar `Weapons/_MobHitTimer` kullanır; saldırı hızı statı bu aralığı da kısaltır.
- **Mob hareketi:** hareket eden her mob davranışı hızını `MobSlow.Factor(mob, now)` ile çarpar. İtme ve yavaşlatma (`PushMob`, `SlowMob`) bosslara ve `Unpushable` moblara (Giant Demon) işlemez.
- **Menzilli moblar:** mermi atan normal moblar en uzak atış mesafesini korur (`Core/RangedMovement`); bosslar bunun dışındadır.
- **Boss saldırı seçimi (bütün bosslar):** hazır ve menzildeki saldırılardan en uzun süredir hazır bekleyen seçilir, eşitlikte listedeki sıra. Fazlar geri dönmez.
- **Görsel adları:** `Config/Visuals` listelerine yeni mermi ve efekt adı sadece sona eklenir (ağda sıra numarasıyla gider).

## İsimlendirme

- **İçerik ID'si**: küçük harf, snake_case, tip önekli: `weapon_kunai`, `soul_crow_ninja`, `mob_slime`, `boss_stone_golem`, `passive_swift_feet`, `item_ring_lotus_ring` (item: `item_<yuva>_<ad>`). ID bir kez yayınlandıktan sonra **asla değişmez** (oyuncu kayıtları ID ile tutulur).
- **İçerik dosyaları**: dosya adı = ID (`src/shared/Config/Weapons/weapon_kunai.luau`, `src/server/Weapons/weapon_kunai.luau`). Config yükleyicisi `Id == dosya adı` kontrol eder.
- **Servis / controller / genel modül**: PascalCase, sonek: `XxxService` (sunucu), `XxxController` (istemci), `XxxRenderer`.
- **Değişken ve fonksiyon**: camelCase yerel, PascalCase modül üyeleri ve metotlar (`Weapon.new`, `:Tick`, `:Upgrade`). Sabitler `UPPER_SNAKE`.
- **Script uzantıları**: `.server.luau` (Script), `.client.luau` (LocalScript), `.luau` (ModuleScript). `.lua` kullanılmaz.
- **Model içi Instance adları** (Kişi 3 ile sözleşme): kök Part `Root`, vuruş alanı `Hitbox`, tutma noktası `Handle`, efekt bağlantısı `VfxAttachment`. Model adı Config'teki `ModelName` ile aynıdır. Mob modelleri `assets/Mobs/<ModelName>` altında durur, pivotu ayak hizasındadır; model yoksa istemci yer tutucu top çizer. Silah mermileri `assets/Projectiles/<ad>`, efektleri `assets/Effects/<ad>`; yön, pivot ve `Radius` / `Lift` nitelikleri `Config/Visuals` başında yazar.
- **UI adları**: ScreenGui `XxxGui` (`HudGui`, `CardPickGui`), çerçeve `XxxFrame`, buton `XxxButton`, metin `XxxLabel`. Kod UI'ya bu adlarla erişir. Kişi 3'ün ekranları `assets/UI/<ScreenGui adı>` altında durur; istemci şablonu kopyalar, sözleşmedeki bir parça eksikse yer tutucuya düşer ve `[UI] ...` uyarısı yazar. Her ekranın parça listesi: `docs/UI-sozlesmesi.md` (koddaki `SPEC` tablolarıyla aynı tutulur).
- **Lokalizasyon anahtarları**: `Tip.Ad.Alan` (`Weapon.Kunai.Name`). Görünen metin koda gömülmez; İngilizcesi (ana dil) `src/shared/Localization/Strings/` altındaki türüne uygun dosyaya (Weapons, Passives, Souls, Bosses, Game, UI ...), Türkçesi aynı anahtarla `Localization/Translations/tr/` altındaki aynı adlı dosyaya eklenir. Kod `Text.Get(anahtar)` ile okur. Yeni silah/kart eklerken iki dilde de metnini ekleyin; eksik çeviriyi `tools/check_localization.py` (CI) yakalar, oyunda eksik anahtar İngilizceye düşer.
- **Dil**: istemcide oyuncunun Roblox dili (`LanguageController`; `tr-*` Türkçe, diğerleri İngilizce). Dil değişince `UiBuild.setTexts` ile yazılan sabit metinler kendiliğinden, değişken metinler controller'ın `Text.OnChanged(render)` dinleyicisiyle yeniden yazılır; yeni ekran da bunu yapmalı. Sunucu herkese ortak metni çevirmez: istemciye anahtar ve argüman gönderir (bildirim, dünya yazıları için `TextKey` / `TextArgs` nitelikleri); oyuncuya özel sunucu metni (kick) `Text.GetFor(player, anahtar)`. Studio'da denemek için Workspace'e `SwarmLanguage = "tr"` (oyun sırasında değiştirilebilir). Creator Hub tablosu için CSV: `python tools/export_localization.py` -> `localization/Swarm.csv`. Metin ekleyen/değiştiren her PR bu CSV'yi yeniden üretip ekler; CI `--check` ile eskiyse kırmızı yanar (Claude'un Localization düzenlemelerinden sonra hook kendiliğinden üretir).

## Mimari kurallar (pazarlık yok)

1. **Sunucu yetkilidir.** İstemci sadece istek gönderir ("şu kartı seçtim", "roll istiyorum"). Hasar, krit, XP, altın, drop, roll sonucu, stat ve satın alma her zaman sunucuda hesaplanır. Bir RemoteEvent'ten gelen sayı asla doğrudan kullanılmaz: tipi kontrol edilir, sınırları kontrol edilir, hız sınırı uygulanır. İstemciden gelen her remote `SecurityService:Guard(remote, ad, işleyici)` ile bağlanır (sınırı `Config/Security` `Remotes`'a eklenir); doğrudan `OnServerEvent` kullanılmaz. Sunucu oyuncuyu ışınlarsa önce `SecurityService:AllowTeleport(player)` çağrılır, yoksa hız kontrolü geri alır.
2. **Moblarda Humanoid yok.** Mob sunucuda düz bir tablodur (`Types.Mob`); istemci modeli havuzdan çizer. Oyuncular ve bosslar Humanoid kullanabilir.
3. **Oyun sırasında Instance yaratma/silme yok.** Mermi, mob modeli, XP orb'u ve VFX havuzdan alınıp geri verilir.
4. **Denge sayıları Config'te.** Kodda sabit hasar, can, süre, oran olmaz. Kişi 2 her değeri koda dokunmadan değiştirebilmeli.
5. **Mob başına RemoteEvent yok.** Mob konumları toplu, sıkıştırılmış `buffer` ile `UnreliableRemoteEvent` üzerinden gider; doğum/ölüm güvenilir kanaldan.
6. **Para işlemleri idempotent.** `ProcessReceipt`'te her `PurchaseId` profile yazılır; aynı satın alma iki kez işlenmez. Profil kaydedilmeden `PurchaseGranted` dönülmez.
7. **Ücretli rastgele ürünler:** her roll/chest için yüzde listesi (toplam %100) UI'a veri olarak gider (roll: `Progression/Gacha.Odds`). `PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted` true ise ücretli roll ve chest gösterilmez ve sunucu kabul etmez: `ComplianceService:ArePaidRandomItemsRestricted(player)` (istemcide oyuncunun `PaidRandomItemsRestricted` niteliği). Studio'da denemek için Workspace'e `SwarmPaidRandomRestricted = true`.
8. **Tipli Luau:** her yeni dosya `--!strict` ile başlar. `any` sadece `require` dinamik yüklemede ve migration'da.
9. **Başlatma sırası:** servisler kendi başlarına çalışmaz; `Main.server.luau` önce tüm `:Init()`, sonra tüm `:Start()` çağırır. Yeni servis `SERVICE_ORDER`'a eklenir.
10. **IP kuralı:** var olan anime karakterlerinin adı, görünüşü, sesi veya imza hareketi kullanılmaz. Karakterler özgündür. Her içeriğin görünen adı, modeli ve ikonu ayrı alanlardadır; telif şikâyetinde bir karakter oyuncu kayıtlarını bozmadan 1 günde yeniden giydirilebilmeli.

### Lobi ve run sunucusu

Tek place var. Genel sunucu **lobi**dir: lobideki her portal bir **oda**dır. Boş odaya giren lider ya da tek oyuncu tuşa basmadan odanın sahibi olur, ekranında oda penceresi (`RoomController`, `RoomGui`) açılır: harita ve zorluk seçip "Başlat"a basar; geri sayım ekranı odadaki herkeste açılır. Dolu odaya diğerleri içeri girerek katılır (tuş yok; `Config/Lobby` `PortalPrompt = true` ile "Katıl" (E) istenebilir); sahip çıkarsa sıradaki lider sahip olur. Odadaki 1–4 oyuncu geri sayım bitince tek `TeleportAsync` ile aynı place'in yeni bir ayrılmış (reserved) sunucusuna gider; o sunucu **run** sunucusudur (`server/Core/ServerRole`). Studio'da teleport olmadığı için geri sayım bitince run aynı sunucuda başlar. Studio'da doğrudan run ile test için Workspace'e `SwarmServerRole = "Run"` niteliği verin. Portal modeli: `Workspace.Lobby.Portals.<portal Id>` (Model ise kökü `Root`), durum yazısı `StatusLabel`; yoksa yer tutucu disk çizilir. Lobi yerleşimi Osman'ın haritasına göredir (`docs/UI-sozlesmesi.md` "Lobi yerleşimi"): kuzeyde Run Portalı ve önünde üç oda pedi, ortada avlu, güneyde doğma noktası (`Config/Lobby` `SpawnPosition`), güney yolunun iki yanında iki liderlik panosu, batıda ve doğuda bölgeler (`Config/Lobby` `Zones`, model `Workspace.Lobby.Zones.<Id>`, yoksa yer tutucu disk): içine giren oyuncunun ekranı açılır (Soul Tapınağı, Mağaza, Envanter, Sandık Açma, Ödül Köşesi); sağ menü düğmeleri aynı ekranları her yerde açar (istemcide `Util/LobbyZones`). Run'da oyuncular haritanın ortasında (mob alanının merkezi) doğar: `Config/Maps` `PlayerSpawnAtCenter` açıkken `PlayerSpawn` run başında oraya taşınır. Run'da dalgalar sürerken dalga tablosundaki `Bosses` zamanlarında bosslar gelir; boss gelince haritadaki tüm XP orb'ları toplanır, ana boss gelince takım bir bedava seviye alır (`Config/Progression` `BossXpVacuum`, `MainBossBonusLevels`); `Kind = "MainBoss"` olan boss ölünce zafer, hayatta kimse kalmayınca yenilgi. Sonuç ekranından `ResultScreenTime` sn sonra herkes lobiye döner; kazanılan altın profile yazılır. Odanın zorluğu sahibin seçtiğidir (`Config/Lobby` `Portals[i].Difficulty` sadece varsayılan); sadece odadakilerin hepsinin açtığı modlar seçilebilir, odaya da sadece o modu açmış grup girer. Ana boss yenilince mod profilde bitirilmiş sayılır (`ClearedDifficulties`) ve sıradaki açılır. Studio'da run zorluğu için Workspace'e `SwarmDifficulty = "Hard"` verilebilir (açık değilse daha kolay moda düşer). Bosslar da havuzdaki düz moblardır (`Config.Units` = Mobs + Bosses), modelleri `assets/Bosses/<ModelName>`. Parti lideri portala girince tüm parti onunla sıraya girer; üyeler tek başına portala giremez. "Hızlı katıl" oyuncuyu (partisiyle) yer olan en kalabalık portala taşır. Ana boss ölünce run bitmez, Endless Night başlar (`Config/EndlessNight`): mod o an bitirilmiş sayılır, `waves_endless` dalgaları her dalgada güçlenir, ödül çarpanı her dalgada `MultiplierPerWave` (x0.1) artar, her `CheckpointEvery` dalgada ödül kaydedilir ve çıkış portalı açılır (haritada `ExitPortal` BasePart'ı, yoksa yer tutucu). Portalın yanına gelip "Çık"a (E) basan, ölmeden çıkan oyuncu o ana kadarki her şeyi güncel çarpanla alır; düşen son checkpoint'teki ödülünü alır (oyuncu başına). HUD'daki x2 hız düğmesi (`Remotes.EndlessSpeedVote`) oy toplar: portaldan çıkmamış oyuncuların `FastVoteRatio` kadarı isterse dalga saati (`SwarmService:SetWaveSpeed`) `FastSpeed` kat akar, dalgalar, checkpoint'ler ve doğuş birlikte hızlanır. Studio'da hemen başlatmak için `SwarmDebugCommand:Invoke("endless")`. Haritalar `Config/Maps`'te: oda sahibi oda penceresinde seçer (başlangıçta oyuncunun lobide seçtiği `SelectedMap`), `TeleportData.Map` ile run'a gider. Run sunucusunda sadece o haritanın modeli Workspace'te durur, diğerleri `ServerStorage.Maps`'te (lobide hiçbiri). Model (Kişi 3) Workspace'in kökünde `ModelName` adıyla; içinde `PlayerSpawn`, mob doğma noktaları `MobSpawn` (birden çok; yoksa moblar oyuncunun etrafındaki halkada doğar) ve `BossSpawn`. Moblar haritanın mob alanının (`MobArea` adlı görünmez parça, yoksa `Config/Maps` `MobArea` kutusu) dışında doğmaz ve dışına çıkamaz. Model yoksa ve `Placeholder` verilmişse düz bir yer tutucu arena kurulur. Studio'da run haritası için Workspace'e `SwarmMap = "map_moonlit_shrine"`; durum `SwarmDebugCommand:Invoke("map")`. Herkes düşünce run `ReviveWindow` sn (`Config/Lobby`, 8) daha sürer. Bu sürede ya da takım arkadaşı yaşarken ölen oyuncu diriltme taşı harcayarak (yoksa satın alma penceresinden alıp) yaşayan bir takım arkadaşının yanında dirilir; tek kişiyle denemek için Studio'da Workspace'e `SwarmNoDefeat = true` (herkes ölse de run bitmez).

## Mobil performans bütçesi

Hedef: orta seviye Android'de 4 oyunculu run'da sabit 30 FPS.

| Kalem | Sınır |
| --- | --- |
| Sunucu mob tick'i | 15 Hz, 150 mobda tick < 5 ms |
| Sunucudaki canlı mob | Config'ten, varsayılan en fazla 150 |
| İstemci başına çizilen mob | en fazla ~120, en yakınlar önce |
| Ağ | oyuncu başına < 50 KB/sn |
| Mob modeli | en fazla 6 parça/MeshPart, 1 doku, animasyon sadece yakındakilerde |
| VFX | ekranda aynı anda en fazla ~20 aktif ParticleEmitter, Rate düşük, ışık (PointLight) mobda yok |
| Dokular | 1024x1024 üstü yok (ekip kararı); sürü moblarında 512x512 ve altı (UI hariç) |
| UI | her karede yeniden oluşturma yok; değişince güncelle |

Ölçüm: MicroProfiler'da (Ctrl+F6) sunucu `Swarm.Tick`, istemci `Swarm.MobRenderer` / `Swarm.ProjectileRenderer` / `Swarm.OrbRenderer` etiketleri var. İstemci FPS düşünce çizilen mob sayısını kendisi azaltır (`Config/Swarm` `Quality*`). Son ölçüm ve kapı testi planı: `docs/F1-10-performans.md`.

Döngü kuralları: sıcak döngülerde (`Heartbeat`, mob tick) tablo yaratmayın, `FindFirstChild` çağırmayın, `Instance` özelliklerini her kare okumayın. Hedef arama ve çarpışma uzamsal ızgara (spatial hash) üzerinden yapılır, tüm mobları taramayın. Uzaktaki moblarda animasyon ve efekt kapalı.

## Veri şeması kuralları

Profil şeması `src/server/Data/Schema.luau`, migration'lar `src/server/Data/Migrations.luau`.

- Şemaya dokunan **her** değişiklik: `SCHEMA_VERSION` 1 artar, `Migrations[eski]` adımı eklenir, `Default()` güncellenir. Eski migration adımları silinmez ve değiştirilmez.
- Alan silmek yerine önce kullanımdan kaldırın; silme ayrı bir migration'la yapılır.
- Kayıtlarda sadece ID tutulur, görünen ad veya model tutulmaz.
- Item'lar kısa formatta: `{ Id, Rarity, Level, Seed }`. Statlar tohumdan yeniden üretilir, kayda yazılmaz.
- Kayıt Instance, `Vector3`, `CFrame` veya fonksiyon içermez; sadece JSON uyumlu tablo, sayı, string, boolean.
- Profil boyutu: 5.000 item'lı test profili DataStore'un 4 MB sınırının rahatça altında kalmalı.
- Profil işlemleri sadece `DataService` üzerinden. Başka servis DataStore'a doğrudan erişmez.
- Kayıt ProfileStore (`lm-loleris/profilestore`, Wally) ile: oturum kilidi, otomatik kayıt, çıkışta kayıt. Anahtar `Player_<UserId>`, DataStore adı `PlayerProfiles` (asla değişmez). Diğer servisler `DataService:GetData(player)` / `WaitForData` / `OnLoaded` kullanır.
- Studio'da varsayılan sahte (mock) DataStore'dur, gerçek veriye dokunulmaz; gerçek DataStore için Workspace'e `SwarmUseRealData = true` (yayınlanmış place + API erişimi gerekir).
- Ayrıntılı adımlar: `.claude/skills/veri-semasi`.

## Bitti tanımı

- main'e PR ile girdi; `stylua --check src`, `selene src`, `python tools/check_ambiguous_calls.py src`, `python tools/check_localization.py src` ve `python tools/export_localization.py --check` temiz.
- Test place'te mobil emulatörde ve PC'de denendi; co-op'u etkiliyorsa 4 kişiyle denendi.
- Sunucu yetkili; istemciden değer kabul edilmiyor.
- Denge değerleri Config'te.
- Profil şeması değiştiyse `SCHEMA_VERSION` arttı ve migration yazıldı.
- Gerekiyorsa analitik olayı eklendi.
- Kişi 2 veya 3'ü etkiliyorsa ortak kanala 2 satırlık not düşüldü.

Analitik olayları sadece `server/Core/Analytics` üzerinden gönderilir (olay adları, funnel adımları ve alan biçimi orada; limitler: 10 para birimi, 10 funnel, 100 özel olay adı). Studio'da kaydedilmez; son olaylar `SwarmDebugCommand:Invoke("analytics")` ile görülür.

## Claude için notlar

- **Kapsam dondu (F4-6, 2026-12-11):** kapalı betaya kadar yeni sistem eklenmez; sadece hata düzeltme, içerik (Config verisi, model, UI şablonu) ve denge. Yeni sistem istenirse önce `docs/F4-6-kapsam.md`'ye yazılır ve ekip onaylar. Açık işler ve kesme sırası da orada.
- İçerik eklerken skill'leri kullanın: `yeni-silah`, `yeni-soul`, `yeni-mob`, `veri-semasi` (`.claude/skills/`).
- Roblox Studio MCP bağlıysa değişiklikleri Studio'da `rojo serve` açıkken test edin; Studio'da elle script düzenlemeyin, kaynak her zaman `src/`.
- Belirsiz bir denge değeri gerekiyorsa uydurmayın: Config'e makul bir başlangıç değeri koyun ve PR açıklamasında Kişi 2'ye not düşün.
