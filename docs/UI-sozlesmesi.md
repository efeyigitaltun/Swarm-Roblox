# UI sözleşmesi (Kişi 3 ↔ kod)

Kod, ekranları **adla** bulur. Yerleşim, boyut, renk, font, görsel ve animasyon tamamen tasarımcınındır; kod sadece aşağıdaki parçaların metnini, görünürlüğünü ve dolum çubuklarının genişliğini değiştirir.

## Şablonu nereye koymalı

- Her ekran bir `ScreenGui`'dir ve `assets/UI/<ScreenGui adı>.rbxm` olarak kaydedilir (Studio'da `ReplicatedStorage.Assets.UI.<ad>`).
- Oyun açılınca istemci şablonu kopyalar. Şablon yoksa ya da aşağıdaki listeden bir parça eksikse ya da yanlış sınıftaysa, kodla kurulan yer tutucu ekran kullanılır. Konsola da hangi parçanın eksik olduğunu söyleyen bir uyarı düşer: `[UI] RunGui: şablonda eksik ...`.
- Parçalar ekranın herhangi bir derinliğinde olabilir: ara çerçeveler, `UIListLayout` ve dekor serbesttir. `A/B` "A'nın altında bir yerde B" demektir.
- Sınıflar:
  - **TextLabel**: metni kod yazar.
  - **GuiButton**: `TextButton` ya da `ImageButton` olabilir; metni varsa kod yazar.
  - **GuiObject**: `Frame`, `ImageLabel` gibi herhangi bir görsel parça.
- Görünen metin `Localization/Strings/`'ten (İngilizce) ya da `Localization/Translations/tr/`'den (Türkçe) gelir. Şablondaki yazı sadece tasarım önizlemesidir ve oyunda oyuncunun dilinde üzerine yazılır. Türkçe metinler İngilizceden %20-30 uzun olabilir: yazı alanlarında `TextScaled` ya da yeterli genişlik bırakın. Büyük harf yazı tipinde (Bangers) Türkçe "i" -> "İ" olarak çevrilir.
- **Dolum çubukları** (`XpFillFrame`, `BossFillFrame`): kod sadece `Size.X.Scale`'i 0..1 arası ayarlar. Çubuğun sol kenarı sabit kalacak şekilde tasarlayın; `AnchorPoint.X = 0` olmalı.
- **Ölçekleme**: tasarım hem telefona (en küçük hedef: Galaxy A06, yatayda 705x338 görüntü alanı) hem PC'ye sığmalı. `UIScale`, `UIAspectRatioConstraint` ve `UITextSizeConstraint` serbesttir.
- Telefonda sol alt köşede hareket çubuğu, sağ altta zıplama düğmesi vardır. Oralara tıklanabilir parça koymayın.

## Koddan kurulan ekranlar

Lobi ekranları **çerçevesizdir** ve şablondan değil koddan kurulur: `Util/DesignKit` `kit.screen` arkadaki oyunu bulanıklaştırıp karartır, solda başlık ve sekmeleri, sağda para ve kapatma düğmesini (`CloseButton`) koyar; içerik bütün alana dağılır. Renkli kart `kit.tile`, düğme `kit.gloss` / `kit.soft`, koyu kutu `kit.slate`. Yazı tipi Montserrat. Ölçüler tasarım pikselindedir (PC 1920x1080, telefon 844x390). Görsel ID'leri `Config/UiImages`, kaynak PNG'ler `art/ui/ekran`, `art/ui/run`, `art/ui/kart`, `art/ui/pencereler` ve `art/ui/lobi-envanter-soul/parcalar`. Aynı anda tek ekran açıktır (`Util/FullScreen.Bind`): yenisi açılınca öncekini kapatır, açıkken HUD ve menü düğmeleri gizlenir.

| Ekran | Çerçeve | Kod | İçindekiler |
| --- | --- | --- | --- |
| `EquipmentGui` | `EquipmentFrame` | `Util/EquipmentView` | sol liste ve süzgeçler, ortada karakter ve altıgen yuvalar (göz düğmesi eşyayı karakterde gizler), sağda seçili eşya; `SoulTab` Soul tarafına geçer |
| `GachaGui` | `GachaFrame` | `Util/SoulScreenView` | karakter, dönen Soul'lar, çağırma, Soul yuvaları, çıkma oranları, parçalar |
| `ChestGui` | `ChestFrame` | `Util/ChestView` | 5 sandık, aç / hepsini aç, içinden çıkabilecekler ve yüzdeleri, otomatik sat, açılma animasyonu; `zone_chests` ve rehber açar |
| `TreeGui` | `TreeFrame` | `Util/TreeView` | altıgen ağaç (sürükle, tekerlek ya da iki parmakla yakınlaştır), başlıkta silah ve Soul yuvaları, sağda seçili kademenin kartı |
| `ShopGui` | `ShopFrame` | `Util/ShopView` | ürün kartları; ücretli rastgele üründe `OddsButton` ile oranlar ve Soul sayfası (`Util/SoulDetail`) |
| `DailyGui` | `DailyFrame` | `DailyController` | `DailyTab`: 7 gün, 3 görev, sıfırlanma süresi; `CodesTab` (`Util/CodesView`): ödül kodu ve topluluk ödülü |
| `AchievementsGui` | `AchievementsFrame` | `AchievementController` | Başarımlar ve Soul Rehberi sekmeleri |
| `SettingsGui` | `SettingsFrame` | `SettingsController` | Ayarlar: ses çubukları, aç / kapat düğmeleri, varsayılana dön; lobide sağ menüdeki, run'da sağ üstteki dişli açar (run'da oyun durmaz, HUD gizlenmez) |
| `RoomGui` | `RoomFrame` | `Util/RoomView` | arkada haritanın görünümü, harita ve zorluk kartları, takımın karakterleri (haritaya özel ortak sahnede, yere göre rastgele duruşla: `Util/TeamStage`, verisi `Util/TeamScene`), bosslar, Başlat; geri sayım odadaki herkeste açılır (`CountingNoteLabel` harita ve zorluk, `CancelButton` sadece sahipte); oyuncunun Roblox emote'u (nokta tuşu) sahnedeki karakterinde herkese görünür |

## Ekranlar

### HudGui (sadece run'da açık)

`Util/HudView.hud` kurar; mantık `UIController`. `assets/UI/HudGui` şablonu konursa aynı parçalar aranır.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `XpBarFrame/XpFillFrame` | GuiObject | genişlik = takım XP oranı |
| `LevelLabel` | TextLabel | takım seviyesi (sadece sayı) |
| `HealthBarFrame/HealthFillFrame`, `HealthLabel` | GuiObject, TextLabel | yerel karakterin canı ("140 / 200") |
| `WeaponSlotsFrame > WeaponSlot_1..6` | GuiObject | `TileFrame` (nadirlik rengi, ikon, seviye noktaları `PipsFrame`, evrimde `EvolvedFrame`), `EmptyFrame`, `LockImage` (ağaçtan açılmamış yuva) |
| `TimerLabel` | TextLabel | run süresi "MM:SS" (kart seçerken durur) |
| `RoundLabel` / `EndlessLabel` | TextLabel | "Raund 3"; Endless Night'ta yerine "Gece 6 · ödül x1.6" |
| `EndlessFrame > Step_1.., CheckpointLabel`, `EndlessSpeedButton` | GuiObject, TextLabel, TextButton | sadece Endless Night'ta: kontrol noktasına kalan dalgalar; oyunu veren oyuncuda düğme yeşil |
| `RoundBannerLabel` | TextLabel | yeni raund ya da gece başlayınca ortada 2 sn |
| `WaitingLabel`, `TeamWaitLabel` | TextLabel | kart seçiminde / run başında beklenenler |
| `SoulAbilitiesFrame > PassiveFrame, SkillButton, UltiButton` | GuiObject | `Util/SoulHud`: ikon (Q ve ultide yeteneğin `IconAssetId`'si, yoksa genel simge), `CooldownLabel` kalan saniye; Soul'da yoksa gizli |

### CardPickGui (seviye atlayınca açılır)

`Util/CardStage` kurar ve animasyonları oynatır (kartlar alevli arka yüzle gelir ve döner; Efsanevi ve evrim kartı ayrı açılır); mantık `UIController`. Şablonla değiştirilmez. Evrim seçilince `EvolveGui` (`Util/EvolveScene`) sahnesi oynar, run o sırada `Config/Progression` `EvolveSceneTime` kadar durur. Kart ekranı açıkken HUD'ın silah yuvaları dışındaki parçaları ve boss çubuğu gizlidir.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `CardPickFrame`, `TitleLabel`, `SubtitleLabel`, `TimerLabel` | | çerçeve, başlık (özel kart açılınca "Efsanevi kart!" / "Evrim hazır!"), alt yazı, kalan saniye |
| `Card1Button` … `Card3Button` | GuiButton | tıklanınca kart seçilir; teklif azsa fazlası gizlenir. Kartlar açılırken ilk tıklama sadece açılışı bitirir. İçinde `BackImage` (arka yüz), `IconImage`, `NameLabel`, `KindLabel` ("Seviye 2 · Nadir"), `DescLabel` |
| `RerollButton`, `BanishButton` | GuiButton | pasif ağaçtan gelen haklar (sayısı üstünde, `CountLabel`); hakkı yoksa gizli. Sürgün'e basınca sonraki kart tıklaması o kartı havuzdan çıkarır |
| `PickWaitingLabel` | TextLabel | seçtikten sonra beklenen oyuncular |

Kart sayısı `Config/Progression` `CardOptions` kadardır, şu an 3.

### NoticeGui (her zaman açık)

`NoticeFrame > NoticeLabel` (TextLabel): kısa bildirim (ör. "Zor kilitli: önce Normal modunu bitirin"); çerçeve 3 sn görünür.

### GoldGui (her zaman açık)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `GoldLabel` | TextLabel | lobide profildeki altın |
| `RunGoldLabel` | TextLabel | run'da sağ üstte "+24" (bu run'da toplanan, zorluk çarpanıyla) |

### GachaGui (sadece lobide açık)

Envanter penceresinin Soul tarafı (`Util/SoulScreenView`, `GachaController`).

- **3D sahne:** `Util/SoulStage`. Oyuncunun karakterinin kopyası pencerenin içindeki bir ViewportFrame'de durur (Ekipman tarafında da aynı); Soul yutma ve seviye atlama animasyonu. Zemin altın kenarlı sekizgen taş sunaktır, ışıkları ve kristalleri kuşanılan Soul'un rengini alır. Ekipman ile Soul'lar sekmesi arasında karakter silinmeden yeni yerine süzülür, diğer parçalar kenarlara kayar (`Util/TabSlide`; parçalar `LeftLayer`, `MiddleLayer`, `RightLayer` katmanlarında). Oyuncu emote atınca (bilgisayarda nokta tuşu) sahnedeki karakter de oynar (`Util/EmoteMirror`). Süreler `Config/SoulScreen`.
- **Oranlar:** nadirlik yüzdeleri (toplam %100), bir Soul'un tek başına yüzdesi ve garanti sayıları her zaman ekranda (Roblox kuralı). Sahip olunmayan Soul "?" görünür; `DetailsButton` mağazadaki tam oran listesini açar (Roblox kuralı: çıkabilecek her şey oranıyla görülebilmeli), kapanınca Soul ekranına dönülür.
- **Kuşanılan Soul kartı:** seviye çubukları, her statın şimdiki ve sonraki değeri, `UpgradeButton` (gereken ve eldeki parça). Yükselince kazanılan statlar karakterin yanında yazar.
- Ücretli rastgele ürünün yasak olduğu bölgede biletli düğmeler gizlenir, yalnız orada altınla tek çağırma görünür.
- Sahip olunan Soul'un ikonunun üstüne gelince / basılı tutunca `SoulInfoGui` açılır; sahip olunan ikona dokunmak kuşanır.
- Altın kilitli yuva Pasif Ağaç'ı, zincirli yuva Mağaza'yı açar.
- Menü düğmesi ayrı `GachaMenuGui > OpenButton`'dadır.

### SoulGui (sadece lobide açık)

Sahip olunan Soul'lar, Tier, parçalar; kuşanma, slottan çıkarma ve güçlendirme. Satırlar koddan çoğaltılır.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | ekranı açar/kapar |
| `SoulFrame` | GuiObject | ana panel |
| `SoulFrame/TitleLabel` | TextLabel | başlık |
| `SoulFrame/SlotsLabel` | TextLabel | "Slot: 1/1" |
| `SoulFrame/ShardsLabel` | TextLabel | nadirliğe göre parçalar |
| `SoulFrame/ListFrame` | GuiObject | satırların konduğu yer (ScrollingFrame önerilir, içine UIListLayout koyun) |
| `SoulFrame/CloseButton` | GuiButton | kapatır |

İsteğe bağlı satır şablonu `SoulFrame/ListFrame/EntryTemplate` (gizlenir, her Soul için kopyalanır):

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `NameLabel` | TextLabel | Soul adı (slottaysa "(slotta)") |
| `TierLabel` | TextLabel | "Nadir · Seviye 2/5" |
| `EquipButton` | GuiButton | "Kuşan" / "Kuşanıldı" |
| `UnslotButton` | GuiButton | slottaysa görünür |
| `UpgradeButton` | GuiButton | "Güçlendir (15 parça)" / "En yüksek seviye" |
| `IconImage` (isteğe bağlı) | ImageLabel | Soul ikonu (`Config/Souls` `IconAssetId`); ikon yüklenmemişse gizli |
| `InfoButton` (isteğe bağlı) | GuiButton | açıklama kartını açar (`SoulInfoGui`); yoksa kod küçük bir "i" düğmesi koyar |

Satırın `SoulId` niteliği ve Soul'un nadirliği tasarımda renk için kullanılabilir.

### SoulInfoGui (Soul açıklama kartı)

Soul'un pasifini, Q'sunu ve ultisini anlatan kart. Kod: `Util/SoulInfo`. Tek kart vardır; Ruhlar ekranı, Soul dex, antrenman alanının Soul listesi ve Q / ulti düğmeleri onu kullanır. PC'de fareyle üzerine gelince, telefonda "i" düğmesine dokununca ya da Q / ulti düğmesine basılı tutunca açılır. Kod kartı ilgili satırın yanına yerleştirir.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `InfoFrame` | GuiObject | kart; yüksekliği metne göre büyümeli (`AutomaticSize = Y` ve `UIListLayout`), konumunu kod yazar |
| `InfoFrame/NameLabel`, `RarityLabel` | TextLabel | Soul adı ve nadirliği (nadirlik rengini kod yazar; varsa `RarityStroke` UIStroke da) |
| `InfoFrame/PassiveTitleLabel`, `PassiveTextLabel` | TextLabel | "Pasif" ve açıklaması |
| `InfoFrame/SkillTitleLabel`, `SkillTextLabel` | TextLabel | "Q · 14 sn" ve açıklaması; Q yoksa gizli |
| `InfoFrame/UltimateTitleLabel`, `UltimateTextLabel` | TextLabel | "R · Ulti · 60 sn" ve açıklaması; ulti yoksa gizli |

### RunGui (sadece run'da açık)

`Util/RunView` koddan kurar (şablon okunmaz); mantık `RunController`.

| Parça | Kod ne yapar |
| --- | --- |
| `BossFrame > FaceImage, BossNameLabel, MainTagFrame, BossBarFrame > BossFillFrame, BossHealthLabel` | boss varken görünür: yüzü (`ui_<boss id>`), ana bossta "ANA BOSS" etiketi, çubuk ve "8,432 / 12,000". Can yenileyen bossta çubuk yeşil, vurulamazken mavi |
| `SpectateFrame > DeadLabel, WatchingFrame > WatchingLabel, PrevButton, NextButton, ReviveButton` | ölünce: izlenen oyuncu ve diriltme taşı ("Diril (2 taş)" ya da "Diriltme taşı al") |
| `ResultFrame > ResultTitleLabel, InfoLabel, Stat_1..3, Reward_1.., UnlockedFrame` | run bitince: başlık (zaferde altın ve konfeti, yenilgide kırmızı), harita ve zorluk, süre / öldürme / seviye, altın ve sandıklar, açılan zorluk; solda takımın karakterleri (`Util/TeamStage`) |
| `ResultFrame > ReturnButton, ReturnLabel, ResultReviveButton` | beklemeden lobiye dön, geri sayım; takım düşünce açılan yenilgi ekranında "Diril" |
| `StunLabel` | oyuncu sersemleyince "Sersemledin! 0.8 sn" |

### Lobi yer tutucuları (telefon)

Sağ menü (`Util/LobbyMenu`, Figma "Lobi v7"): dört büyük düğme (Soul, Envanter, Pasif Ağaç, Mağaza) ve üstte iki küçük düğme (Günlük, Başarımlar; alınacak ödül varsa kırmızı ünlem). Telefonda (ekran yüksekliği 500 ve altı) büyükler 2x2 dizilir. `SoulGui` düğmesi menüde yoktur (gizli): Soul'lar envanterin sekmesinden açılır. Silah da envanterde kuşanılır (silah yuvası ve "Silah" süzgeci); ayrı silah ekranı yoktur. Altın çubuğu (`GoldGui`) PC'de sol altta, telefonda üstte; run'da sağda. Lobide oyuncu listesi kapalıdır (menünün yeri). Ortadaki yer tutucu paneller ekrana sığacak en büyük ölçekte çizilir (`UiBuild.fitPanel`) ve açıkken diğer düğmelerin üstüne çıkar. Tam ekranlar (`Util/FullScreen`: Soul, Envanter) açıkken diğer ekranlar gizlenir.

### PartyGui (sadece lobide açık)

Şablon yoksa Figma tasarımı koddan kurulur: panel kapalı başlar, sol üstteki `ToggleButton` (kişi sayısı ve partidekilerin yüzleri) açar, `PartyFrame/CloseButton` kapatır; boş yerler de görünür, lider taçla gösterilir.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `PartyFrame` | GuiObject | panel |
| `PartyFrame/TitleLabel` | TextLabel | "Parti" |
| `Member1Frame` … `Member4Frame` | GuiObject | üye satırları; boşsa gizli |
| `MemberNFrame/NameLabel` | TextLabel | üye adı (lider işaretli) |
| `MemberNFrame/KickButton` | GuiButton | sadece lidere görünür |
| `PartyFrame/InviteButton` | GuiButton | oyuncu listesini açar |
| `PartyFrame/InviteFriendsButton` | GuiButton | Roblox arkadaş davet penceresi |
| `PartyFrame/QuickJoinButton` | GuiButton | hızlı katıl |
| `PartyFrame/LeaveButton` | GuiButton | partiden ayrıl |
| `PartyFrame/HintLabel` | TextLabel | üyeyken görünen ipucu |
| `PlayerListFrame` | GuiObject | açılınca içine oyuncu düğmeleri eklenir |
| `InvitePopupFrame` | GuiObject | davet gelince görünür |
| `InvitePopupFrame/InviteLabel` | TextLabel | davet eden |
| `InvitePopupFrame/AcceptButton`, `DeclineButton` | GuiButton | kabul / ret |

İsteğe bağlı oyuncu listesi şablonu:
- `PlayerListFrame` içinde `EntryButton` (TextButton) varsa, her oyuncu için o kopyalanır; yoksa düz düğme çizilir.
- Düğmelerin eklenmesini istediğiniz yer `EntriesFrame` adlı bir çerçeveyse kod oraya ekler (ör. `ScrollingFrame` içinde `UIListLayout` ile).

### TutorialGui (sadece lobide, rehber bitene kadar)

Yeni oyuncu rehberi: silah kuş, bedava roll, kısa Easy run, chest aç. Controller: `OnboardingController`.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `TutorialFrame` | GuiObject | panel |
| `TutorialFrame/StepLabel` | TextLabel | "Getting started 2/4" |
| `TutorialFrame/HintLabel` | TextLabel | adımın açıklaması (bedava roll sonucu da burada) |
| `TutorialFrame/ActionButton` | GuiButton | adımın düğmesi: silah seç (Envanter'i silahlarla açar), bedava roll, portala git, envanteri aç |
| `TutorialFrame/SkipButton` | GuiButton | rehberi geç |

### EndlessBoardGui ve KillsBoardGui (SurfaceGui, lobideki panolar)

Haftalık liderlik tabloları; `LeaderboardController` koddan kurar ve `Workspace.Lobby.EndlessBoard` / `KillsBoard` parçasının ön yüzüne çizer. İlk 10 iki sütundadır (`Row_1`..: `RankLabel`, `NameLabel`, `ValueLabel`); altta oyuncunun en iyisi (`YouLabel`) ve sıfırlanmaya kalan süre (`ResetLabel`). Tuval panonun en-boy oranına uyar.

### TrainingGui (sadece antrenman alanında)

`TrainingController` kurar. Alandayken altta küçük şerit durur (`BarFrame`: `ToggleButton`, `DpsLabel`, `HealthBarFrame` > `HealthFillFrame` ve `ShieldFillFrame`, `HealthLabel`, `SkillButton`, `UltimateButton`). Düğmeye basınca üstünde panel açılır (`BodyFrame`: `WeaponsTabButton`, `SoulsTabButton`, `WeaponLabel`, `ListFrame`, `LevelsFrame`, `HitButton`, `ResetButton`, `ExitButton`, `BigDpsLabel`, `TotalLabel`, `BestLabel`). Alana gelince panel kapalıdır.

Alanın modeli: `Workspace.Lobby.TrainingArena` (Model; pivotu zeminin ortasında, zemin `Config/Training` `ArenaSize` boyunda), içinde `Dummy` (kukla: Model ya da BasePart). Kukla parçalarında `CanQuery = false` (yer efektleri üstüne çizilmesin) ve `CanCollide = false` (iz bırakan silahlar için içinden yürünür) olsun. Yoksa kod yer tutucu ahşap zemin, çit, fener ve kukla kurar.

### Lobi yerleşimi ve bölgeleri (Kişi 3)

Yerleşim Osman'ın Kasumi lobi haritasına göre (`maps/KasumiLobby.rbxm`, Workspace kökünde `Kasumi`; kuzey = -Z, güney = +Z, Merkez Avlu (0, 0, 0)); sayılar `Config/Lobby`'de. Haritanın içindeki `SpawnLocation` (`KasumiSpawn`) lobi doğma noktası sayılır; run sunucusunda harita ve `ReplicatedStorage.HanamiGeometry` açılışta silinir. Oda pedleri ve liderlik panoları haritada çizili; kod yer tutucu diski ve panoyu onların üstüne koyar. Kuzeyde Run Portalı kapısı ve önünde üç oda pedi (`Workspace.Lobby.Portals.portal_1..3`, varsayılan zorluk Normal / Hard / Insane; Easy oda penceresinden seçilir), güneyde doğma noktası (`Workspace.Lobby` içinde bir `SpawnLocation`; yoksa `SpawnPosition`'da yer tutucu `LobbySpawn`. Lobideyken `Workspace.Lobby` dışındaki SpawnLocation'lar kapatılır).

Bölgeler `Config/Lobby` `Zones` (yarıçap `ZoneRadius`). Model `Workspace.Lobby.Zones.<Id>`; Model ise kökü `Root` (BasePart), bölgenin merkezi onun konumudur. Yoksa `Position`'da yer tutucu renkli disk ve üstünde adı çizilir.

| Bölge | Yer | Girince |
| --- | --- | --- |
| `zone_dojo` | kuzeybatı | oyuncu antrenman alanına ışınlanır, `TrainingGui` açılır |
| `zone_gacha` | batı | `GachaGui` açılır (menü düğmesi her yerde açar) |
| `zone_inventory` | güneybatı | `EquipmentGui` açılır (menü düğmesi her yerde açar) |
| `zone_statues` | güneybatı köşe | (işaret) |
| `zone_rewards` | kuzeydoğu | `DailyGui` açılır (menü düğmesi her yerde açar) |
| `zone_shop` | doğu | `ShopGui` açılır (menü düğmesi her yerde açar) |
| `zone_chests` | güneydoğu | `ChestGui` açılır (sandık açma) |
| `zone_afk` | güneydoğu köşe | (işaret) |

### Harita modelleri (Kişi 3)

Her harita Workspace'in kökünde `Config/Maps` `ModelName` adıyla bir Model'dir (ör. `EndlessKeep`, `MoonlitShrine`). Oyun açılınca haritalar `ServerStorage.Maps`'e alınır; run'da sadece seçilen harita Workspace'e konur. İçinde adla aranan parçalar:

| Parça | Ne yapar |
| --- | --- |
| `PlayerSpawn` (BasePart) | oyuncuların run başında ve dirilince konduğu yer |
| `MobSpawn` (BasePart, birden çok) | mob doğma noktaları; oyuncudan 45..95 stud uzaktakiler seçilir. Görünmez yapın (`Transparency = 1`, `CanCollide = false`). Arena her yönünde birkaç tane olmalı |
| `BossSpawn` (BasePart) | boss doğma noktası (isteğe bağlı) |
| `ExitPortal` (BasePart) | Endless Night çıkış portalı (isteğe bağlı) |
| `MobArea` (BasePart) | mobların kalacağı alan (görünmez kutu; isteğe bağlı, yoksa `Config/Maps` `MobArea`) |

Yeni harita modeli gelene kadar 2. harita (`MoonlitShrine`) düz bir yer tutucu arenayla oynanır.

### Item modelleri (Kişi 3)

Kask, zırh, eldiven ve çizme kuşanılınca karakterde görünür. Yüzük ve kolye görünmez, onlara model gerekmez. Model yoksa item çalışır, sadece görünmez.

- Dosya: `assets/Items/<ModelName>.rbxm` (`Config/Items` `ModelName`, ör. `BerserkerHelm`), bir Model.
- İçinde vücut parçası adlı alt Model'ler durur (R15: `Head`, `UpperTorso`, `LowerTorso`, `LeftUpperLeg`, `LeftHand`, `RightFoot` ...). Zırh tek parça takımdır: göğüslük ve pantolon aynı modelde.
- Her alt Model'de `Root` adlı bir Part olur: o vücut parçasıyla aynı yerde, aynı yönde ve aynı boyda. Kılavuzdur, oyunda görünmez. Diğer parçalar ona göre karaktere takılır ve avatarın boyuna göre ölçeklenir.

## Yeni ekran veya parça

Kodun okuduğu her yeni parça hem bu belgeye hem ilgili controller'daki `SPEC` tablosuna eklenir. Bir parçanın adı değişirse iki taraf birlikte değişir. Aksi halde oyun yer tutucuya düşer ve konsolda uyarı görünür.
