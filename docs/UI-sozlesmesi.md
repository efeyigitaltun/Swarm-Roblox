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

## Ekranlar

### HudGui (sadece run'da açık)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `XpBarFrame` | GuiObject | çerçeve |
| `XpBarFrame/XpFillFrame` | GuiObject | genişlik = takım XP oranı |
| `LevelLabel` | TextLabel | "3 lvl" |
| `WaitingLabel` | TextLabel | kart seçtikten sonra "Diğer oyuncular seçiyor..." (görünürlüğü kodda) |
| `TeamWaitLabel` | TextLabel | run başında diğer oyuncular beklenirken |
| `TimerLabel` | TextLabel | run süresi "MM:SS" (kart seçerken durur) |

İsteğe bağlı (varsa kod kullanır):

- `HealthBarFrame/HealthFillFrame` genişliği ve `HealthLabel` ("140 / 200") yerel karakterin canından. Roblox'un kendi can göstergesi (CoreGui Health) run'da kapalıdır.
- `RoundLabel` (TextLabel): "Raund 3", Endless Night'ta gizli (yerine Endless yazısı). `RoundBannerLabel` (TextLabel): yeni raund ya da gece başlayınca ekranın ortasında 2 sn "Raund 4" / "Gece 2". Yoksa ikisi için de yer tutucu çizilir (raund yazısı süre kutusunun altında).
- `RootFrame > UIScale`: ScreenGui'nin `DesignHeight` niteliği (PC tasarımı 1080) varsa tasarım ekran yüksekliğine ölçeklenir. Ekran `PhoneMaxHeight` (500) ve altındaysa telefon yerleşimi: parçaların `PhonePosition`, `PhoneSize`, `PhoneAnchorPoint`, `PhoneTextSize`, `PhoneVisible` nitelikleri uygulanır ve ölçek `PhoneDesignHeight`a (390) göre hesaplanır.
- `WeaponSlotsFrame > WeaponSlot_1..` (`WeaponIcon` ImageLabel, `SlotLevelLabel`): run'daki silahlar sırayla; boş yuvada ikon ve seviye gizli. İkon `Config/CardImages` `WeaponIcons`'tan, yoksa silahın `IconAssetId`'sinden. Silah slotu içindeki seviye yazısının adı `SlotLevelLabel`; `LevelLabel` adı HUD'da tek olmalı.
- `SoulAbilitiesFrame > SkillButton` (`CooldownLabel` kalan saniye, `CooldownOverlay` yüksekliği kalan süre oranı): kuşanılan Soul'un Q yeteneği varsa görünür. `UltiButton` aynı şekilde ultiyi (R) gösterir; içinde `CooldownLabel` / `CooldownOverlay` yoksa `SkillButton`'dakiler kopyalanır. İkisine de koddan görünmez bir dokunma düğmesi konur; hazırken yazıda tuşun harfi görünür. `PassiveFrame` gizlenir. Düğmelerin içinde `IconImage` (ImageLabel) varsa Soul'un ikonu konur.
- `EndlessSpeedButton` (GuiButton; içinde `SpeedLabel` TextLabel varsa metin oraya yazılır): Endless Night'ta görünür, basınca oyuncunun x2 hız oyu açılır/kapanır ("x2 hız 1/2", açıkken "x2 hız: açık"). Kod düğmeye `Voted` (oyuncu oy verdi) ve `Fast` (hız açık) niteliklerini yazar; renk/görsel bunlara göre seçilebilir. Yoksa Endless yazısının altına yer tutucu düğme çizilir.
- Sadece büyük harf çizen yazı tipleri (`Bangers`) için metin kodda büyük harfe çevrilir (yoksa "i" noktalı "İ" çizilir). Yeni böyle bir yazı tipi kullanılırsa `UiBuild` `CAPS_FONTS`'a eklenir.

### CardPickGui (seviye atlayınca açılır)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `CardPickFrame` | GuiObject | çerçeve |
| `TitleLabel` | TextLabel | başlık |
| `TimerLabel` | TextLabel | kalan saniye |
| `Card1Button` … `Card3Button` | GuiButton | tıklanınca kart seçilir; teklif azsa fazlası gizlenir |
| `CardNButton/NameLabel` | TextLabel | kart adı |
| `CardNButton/KindLabel` | TextLabel | "Seviye 2 · Nadir" gibi |
| `CardNButton/DescLabel` | TextLabel | açıklama (uzun olabilir: `TextScaled` + `UITextSizeConstraint` önerilir) |

Kart sayısı `Config/Progression` `CardOptions` kadardır, şu an 3.

İsteğe bağlı kart hakları (pasif ağaçtan, run başına; şablonda yoksa kod `CardPickFrame`'in altına yer tutucu düğme koyar):

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `RerollButton` | GuiButton | "Yenile (2)": teklif yenilenir; hakkı yoksa gizli |
| `SkipButton` | GuiButton | "Atla (1)": kart almadan geçer; hakkı yoksa gizli |
| `BanishButton` | GuiButton | "Sürgün (1)": basınca "Sürgün edilecek kartı seç" yazar, sonraki kart tıklaması o kartı (yeni silah ya da pasif) run boyunca havuzdan çıkarır |

Düğme TextButton değilse yazı içindeki ilk TextLabel'a yazılır.

İsteğe bağlı nadirlik gösterimi:
- Kartta `RarityStroke` adlı bir `UIStroke` varsa, kod onu nadirlik rengine boyar.
- Kod ayrıca karta `Rarity` niteliğini yazar (`Common`, `Rare`, `Epic`, `Legendary`, `Mythic`). Kendi renk veya çerçevenizi bu niteliğe göre seçebilirsiniz.
- Kartta `FrameImage` adlı bir `ImageLabel` varsa, kod ona nadirliğe göre kart çerçevesini koyar (`Config/CardImages` `Frames`). Silah kartının nadirliği silahın Config'indeki `Rarity`'dir (evo kartında evrimleşmiş silahınki), pasif kartınki sunucunun çektiği. Çerçevesi olmayan nadirlik (şimdilik Uncommon) gri Common çerçevesini nadirlik rengine boyanmış kullanır.
- Ekranda `PickWaitingLabel` varsa, kart seçildikten sonra henüz seçmeyenlerin adıyla ("Kaiser bekleniyor...") görünür; HUD'daki `WaitingLabel` da aynı yazıyı gösterir; seçilmeyen kartların `FrameImage`/`IconImage` görselleri soluklaşır.
- Kartta `IconImage` adlı bir `ImageLabel` varsa, silahın ya da pasifin ikonunu koyar (`Config/CardImages` `WeaponIcons`, `PassiveIcons`); ikon yoksa gizler.

### NoticeGui (her zaman açık)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `NoticeLabel` | TextLabel | kısa bildirim (ör. "Zor kilitli: önce Normal modunu bitirin"); 3 sn görünür |

### GoldGui (her zaman açık)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `GoldLabel` | TextLabel | sağ kenarda (sağ üst köşe Roblox'un oyuncu listesi); lobide "Altın: 1460" (profil), run'da "Altın: +24" (bu run'da toplanan, zorluk çarpanıyla) |

### GachaGui (sadece lobide açık)

Tam ekran Soul çağırma ekranı (Figma "21 · Soul ekranı v3", ekran görüntüleri `art/ui/lobi-envanter-soul/`). Bu ekran şablondan değil koddan kurulur; `assets/UI/GachaGui` okunmaz.

- **Yerleşim:** `Util/SoulScreenView`. Ölçüler tasarım pikselinde (PC 1920x1080, telefon 844x390); her grup iki yerini de bilir.
- **Görseller:** `Config/SoulScreen` `Images` (anahtar = PNG adı). Bir görseli değiştirmek için yeni PNG'yi Hidora Games grubuna yükleyip ID'yi yazmak yeter. Boş ID düz mor kutu çizer.
- **3D sahne:** `Util/SoulStage`. Oyuncunun karakterinin kopyası, kaide, bulanık lobi, sola kayan kamera ve Soul yutma animasyonu. Yeri ve süreleri `Config/SoulScreen`'de.
- **Oranlar:** nadirlik yüzdeleri (toplam %100), bir Soul'un tek başına yüzdesi ve garanti sayıları her zaman ekranda (Roblox kuralı).
- Ücretli rastgele ürünün yasak olduğu bölgede biletli düğmeler gizlenir, yalnız orada altınla tek çağırma görünür.
- Soul ikonunun üstüne gelince / basılı tutunca `SoulInfoGui` açılır; sahip olunan ikona dokunmak kuşanır.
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
| `TierLabel` | TextLabel | "Nadir · Tier 2/3" |
| `EquipButton` | GuiButton | "Kuşan" / "Kuşanıldı" |
| `UnslotButton` | GuiButton | slottaysa görünür |
| `UpgradeButton` | GuiButton | "Güçlendir (15 parça)" / "En üst Tier" |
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

### EquipmentGui (sadece lobide açık)

Envanter. Düzen (yer tutucu): üstte sandıklar ve sandık düğmeleri; solda yuva filtreleri ve item kartları (ızgara); ortada 6 ekipman yuvası ve kuşanılanların toplam bonusu; sağda seçili item'ın ayrıntısı. Karta ya da yuvaya tıklamak item'ı seçer; kuşan/çıkar, yükselt ve sat düğmeleri sağdaki panelde. Kartlar koddan çoğaltılır; en fazla 100 item gösterilir (kuşanılanlar ve en iyiler önce).

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | ekranı açar/kapar |
| `EquipmentFrame` | GuiObject | ana panel |
| `EquipmentFrame/TitleLabel` | TextLabel | başlık |
| `EquipmentFrame/ChestsLabel` | TextLabel | "Sandık: 3 Sıradan, 1 Nadir" |
| `EquipmentFrame/OpenOneButton` | GuiButton | 1 sandık açar |
| `EquipmentFrame/OpenAllButton` | GuiButton | hepsini açar |
| `EquipmentFrame/AutoSellButton` | GuiButton | otomatik satışı değiştirir: kapalı → Nadir altı → Epik altı → Efsanevi altı |
| `EquipmentFrame/ResultLabel` | TextLabel | son açılışın sonucu |
| `EquipmentFrame/ListFrame` | GuiObject | kartların konduğu yer (ScrollingFrame + UIGridLayout önerilir; kartlar LayoutOrder alır) |
| `EquipmentFrame/SlotsFrame` | GuiObject | 6 yuva kartının durduğu yer |
| `EquipmentFrame/TotalLabel` | TextLabel | kuşanılanların toplam bonusu, alt alta |
| `EquipmentFrame/DetailFrame` | GuiObject | seçili item paneli |
| `EquipmentFrame/DetailFrame/NameLabel` | TextLabel | item adı (panelin arka planı nadirlik rengine boyanır; `KeepColor = true` kapatır) |
| `EquipmentFrame/DetailFrame/LevelLabel` | TextLabel | "Seviye 3 · Destansı · Eller" |
| `EquipmentFrame/DetailFrame/StatsLabel` | TextLabel | statlar alt alta; `ValuesLabel` varsa sadece stat adları |
| `EquipmentFrame/DetailFrame/EmptyLabel` | TextLabel | "Hiçbir şey seçilmedi" (seçim yokken tek görünen) |
| `EquipmentFrame/DetailFrame/EquipButton` | GuiButton | "Kuşan" / "Çıkar" |
| `EquipmentFrame/DetailFrame/UpgradeButton` | GuiButton | "Yükselt (120)" / "En yüksek seviye" |
| `EquipmentFrame/DetailFrame/SellButton` | GuiButton | "Sat (15)"; kuşanılan item'da gizli |
| `EquipmentFrame/CloseButton` | GuiButton | kapatır |

İsteğe bağlı:
- `EquipmentFrame/DetailFrame/IconImage`: seçili item'ın ikonu.
- `EquipmentFrame/DetailFrame/ValuesLabel`: stat değerleri alt alta (sağa yaslı ikinci sütun: "Can … +120").
- `EquipmentFrame/SlotsFrame/Slot_<yuva>` (`Slot_Head`, `Slot_Body`, `Slot_Hands`, `Slot_Feet`, `Slot_Ring`, `Slot_Amulet`): yuva kartı (`NameLabel`, `LevelLabel`, `IconImage`); boşsa yuvanın adı yazılır. Tıklayınca kuşanılan item seçilir ve liste o yuvaya süzülür.
- `EquipmentFrame/FilterFrame/Filter_All` ve `Filter_<yuva>`: liste süzgeci (seçili olanın `SelectedStroke` UIStroke'u açılır).
- `EquipmentFrame/TotalTitleLabel`: "Ekipman bonusu" başlığı.
- `EquipmentFrame/ChestIconsFrame`: içinde her sandık tipi için `chest_common` ... `chest_mythic` adlı GuiObject (`IconImage`, `CountLabel`); sadece sahip olunan ve ikonu olan tip görünür.

İsteğe bağlı kart şablonu `EquipmentFrame/ListFrame/EntryTemplate` (gizlenir, her item için kopyalanır; GuiButton değilse üstüne görünmez bir düğme konur):

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `NameLabel` | TextLabel | "Kor Eldiven" |
| `LevelLabel` (isteğe bağlı) | TextLabel | "Seviye 3" |
| `EquippedLabel` (isteğe bağlı) | GuiObject | kuşanılan item'da görünür |
| `IconImage` (isteğe bağlı) | ImageLabel | ekipman ikonu (`Config/Items` `IconAssetId`); ikon yüklenmemişse gizli |
| `SelectedStroke` (isteğe bağlı) | UIStroke | seçili kartta açılır |

Kartın arka plan rengi nadirliğe göre boyanır (kartın `KeepColor = true` niteliği bunu kapatır); `Seed` ve `Rarity` nitelikleri de tasarımda kullanılabilir.

### ShopGui (sadece lobide açık)

Mağaza. Düzen: üstte para göstergesi (`StatusLabel`), altında sekmeler ve sağda Kapat, ortada büyük başlık (seçili sekmenin adı), altında ürün kartları ızgarası (ad, büyük ikon, açıklama, altın fiyat düğmesi). Kartlar `Config/Shop`'tan koddan çizilir (önce ürünler, sonra Game Pass'ler); fiyat Roblox'tan okunur. Sekme üründen çıkar: sandık veren ürün Sandıklar, bilet veren Roll Biletleri, diğerleri Ekstralar, Game Pass'ler Game Pass sekmesinde; boş kalan sekme gizlenir. Ücretli rastgele ürünlerin (roll bileti, Mitik sandık, otomatik roll) satırı PolicyService kısıtlı oyuncuda gizlenir.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | ekranı açar/kapar |
| `ShopFrame` | GuiObject | ana panel |
| `ShopFrame/TitleLabel` | TextLabel | seçili sekmenin adı (sekme yoksa "Mağaza") |
| `ShopFrame/TabsFrame` (isteğe bağlı) | GuiObject | içinde `Tab_Chests`, `Tab_Tickets`, `Tab_Extras`, `Tab_Passes` (GuiButton): sekmeyi seçer, boşsa gizlenir. Yoksa bütün ürünler tek listede |
| `ShopFrame/StatusLabel` | TextLabel | "Diriltme taşı: 1" |
| `ShopFrame/ListFrame` | GuiObject | kartların konduğu yer (ScrollingFrame + UIGridLayout önerilir; kartlar LayoutOrder alır) |
| `ShopFrame/CloseButton` | GuiButton | kapatır |

İsteğe bağlı satır şablonu `ShopFrame/ListFrame/EntryTemplate` (GuiObject; gizlenir, her ürün için kopyalanır):

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `NameLabel` | TextLabel | ürün adı |
| `DescLabel` | TextLabel | açıklama; ücretli rastgele üründe oranlar da burada |
| `BuyButton` | TextButton | "49 R$" / "Sahipsin" / "Kilitli" / "Yakında"; `Blocked` niteliği alınamıyorsa true |
| `IconImage` (isteğe bağlı) | ImageLabel | ürün sandık veriyorsa sandığın ikonu (`Config/Chests` `IconAssetId`); ikon yüklenmemişse gizli |

### TreeGui (sadece lobide açık)

Pasif ağaç. Düğümler `Config/PassiveTree` dallarından koddan üretilir ve çizilir: ortada "Yetenek Ağacı", solda Can, sağda Hasar, aşağıda Hız, yukarıda Şans kolu, yan dallar çapraz. Konum Column/Row (ortası 0,0; eksi olabilir), önkoşullar çizgiyle bağlanır (açılmış yol altın rengi). Ağaç başta küçüktür: sadece açılmış, açılabilir ve onların bir sonrası (`?`) görünür, açtıkça genişler. 383 düğüm olduğu için `NodesFrame` ScrollingFrame olmalı; kod tuval boyutunu verir, açılınca ortaya kaydırır, fareyle sürükleyerek gezilir.

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | ekranı açar/kapar |
| `TreeFrame` | GuiObject | ana panel |
| `TreeFrame/TitleLabel` | TextLabel | başlık |
| `TreeFrame/SlotsLabel` | TextLabel | "Silah yuvası: 3 · Ruh yuvası: 2" |
| `TreeFrame/NodesFrame` | GuiObject | düğümlerin konduğu yer (ScrollingFrame önerilir) |
| `TreeFrame/DetailLabel` | TextLabel | seçili düğümün etkisi ve önkoşulu |
| `TreeFrame/UnlockButton` | GuiButton | "Aç (500 altın)" / "Açıldı" / "Kilitli" |
| `TreeFrame/CloseButton` | GuiButton | kapatır |

İsteğe bağlı düğüm şablonu `TreeFrame/NodesFrame/NodeTemplate` (GuiButton; gizlenir, her düğüm için kopyalanır):

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `NameLabel` | TextLabel | düğüm adı ve kademe ("Hasar VII"); bir sonraki adımda `?` |
| `CostLabel` | TextLabel | "500 altın" (sadece açılabilir düğümde) |

Düğümün `State` niteliği `Owned` / `Available` / `Teaser` (`?`) / `Hidden` (gizli); `Branch` niteliği dalın Key'i (`damage`, `max_health`, `card_reroll` ...; ikon seçmek için), `Tier` kademe. Şablon kullanılınca renkleri tasarım verir (kod sadece yer tutucuyu boyar).

İsteğe bağlı orta düğüm `TreeFrame/NodesFrame/CenterTemplate` (GuiObject): ortadaki "Yetenek Ağacı" görseli; yoksa yer tutucu.

### RunGui (sadece run'da açık)

| Parça | Sınıf | Kod ne yapar |
| --- | --- | --- |
| `BossFrame` | GuiObject | boss varken görünür |
| `BossFrame/BossNameLabel` | TextLabel | boss adı |
| `BossFrame/BossFillFrame` | GuiObject | genişlik = boss canı |
| `BossFrame/BossHealthLabel` (isteğe bağlı) | TextLabel | kalan / toplam can sayısı ("8,432 / 12,000"), hasar yedikçe azalır; şablonda yoksa kod barın ortasına kurar |
| `ResultFrame` | GuiObject | run bitince görünür |
| `ResultFrame/ResultTitleLabel` | TextLabel | "Zafer!" / "Takım düştü"; rengini kod verir |
| `ResultFrame/ResultStatsLabel` | TextLabel | zorluk, süre, öldürme, seviye, altın, açılan mod (6 satıra kadar) |
| `ResultFrame/ReturnLabel` | TextLabel | lobiye dönüş geri sayımı |
| `ResultFrame/ReturnButton` | GuiButton | "Lobiye dön": beklemeden döner (basılmazsa geri sayım bitince otomatik) |
| `ResultFrame/ResultReviveButton` (isteğe bağlı) | GuiButton | takım düşünce açılan yenilgi ekranında "Diril": run kaldığı yerden sürer. Yoksa `ReturnButton` kopyalanır; yenilgi ekranında ikisi yan yana (yarım genişlik) durur |
| `SpectateFrame` | GuiObject | ölünce görünür |
| `SpectateFrame/DeadLabel` | TextLabel | "Düştün! Takımını izliyorsun" |
| `SpectateFrame/WatchingLabel` | TextLabel | izlenen oyuncu |
| `SpectateFrame/PrevButton`, `NextButton` | GuiButton | izlenen oyuncuyu değiştirir |
| `SpectateFrame/ReviveButton` | GuiButton | diriltme: taş varsa "Diril (2 taş)", yoksa "Diriltme taşı al" (satın alma penceresi; alınan taş hemen kullanılır). TextButton ise yazıyı kod koyar |

İsteğe bağlı: `RewardGoldLabel` (bu run'da kazanılan altın, "+19"), `RewardTitleLabel` ("ÖDÜL"), `StunLabel` (oyuncu sersemleyince "Sersemledin! 0.8 sn"; görünürlüğü kodda, yoksa ekranın ortasının üstünde yer tutucu). Sersemleyen her oyuncunun başında "SERSEMLEDİ" işareti çıkar (kod kurar, şablon gerekmez). Ölünce ekran gri olur, hasar alınca kısa bir an kızarır ve kamera hafifçe yana yatar (kod Lighting'e `ColorCorrectionEffect` koyar, şablon gerekmez). Ölçek/telefon yerleşimi HudGui ile aynı (`RootFrame > UIScale`, `Phone*` nitelikleri).

### Lobi yer tutucuları (telefon)

Kişi 3'ün şablonu olmayan lobi ekranlarında (Gacha, Ruhlar, Envanter, Pasif Ağaç, Mağaza, Silahlar, Günlük) açma düğmeleri sağ kenarda sıralanır (`UiBuild.menuSlot`); telefonda (ekran yüksekliği 500 ve altı) iki sütun olur ve zıplama tuşunun üstünde kalır. Ortadaki paneller ekrana sığacak en büyük ölçekte çizilir (`UiBuild.fitPanel`) ve açıkken diğer düğmelerin üstüne çıkar. Şablon gelince bunlar şablonun kendi yerleşimiyle değişir.

### PartyGui (sadece lobide açık)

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

### WeaponGui (sadece lobide açık)

Run'a girilen başlangıç silahını seçme. Controller: `OnboardingController`.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | paneli aç/kapat |
| `WeaponFrame` | GuiObject | panel |
| `WeaponFrame/TitleLabel` | TextLabel | başlık |
| `WeaponFrame/ListFrame` | GuiObject | her silah için bir düğme eklenir (`UIListLayout` önerilir) |
| `WeaponFrame/CloseButton` | GuiButton | kapat |

İsteğe bağlı: `ListFrame` içinde `WeaponTemplate` (GuiButton, içinde isteğe bağlı `NameLabel`) varsa her silah için kopyalanır. Kuşanılan silahın düğmesi vurgulanır.

### TutorialGui (sadece lobide, rehber bitene kadar)

Yeni oyuncu rehberi: silah kuş, bedava roll, kısa Easy run, chest aç. Controller: `OnboardingController`.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `TutorialFrame` | GuiObject | panel |
| `TutorialFrame/StepLabel` | TextLabel | "Getting started 2/4" |
| `TutorialFrame/HintLabel` | TextLabel | adımın açıklaması (bedava roll sonucu da burada) |
| `TutorialFrame/ActionButton` | GuiButton | adımın düğmesi: silah seç, bedava roll, portala git, envanteri aç |
| `TutorialFrame/SkipButton` | GuiButton | rehberi geç |

### DailyGui (sadece lobide açık)

Günlük giriş ödülü ve 3 günlük görev. Controller: `DailyController`.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | paneli aç/kapat; alınacak ödül varsa yazısı "Daily (!)" olur |
| `DailyFrame` | GuiObject | panel |
| `DailyFrame/TitleLabel` | TextLabel | başlık |
| `DailyFrame/StreakLabel` | TextLabel | giriş serisi ve bugünkü ödül |
| `DailyFrame/ClaimButton` | GuiButton | giriş ödülünü al (alındıysa soluk) |
| `DailyFrame/QuestsFrame` | GuiObject | her görev için bir satır eklenir (`UIListLayout` önerilir) |
| `DailyFrame/ResetLabel` | TextLabel | yeni görevlere kalan süre (00:00 UTC) |
| `DailyFrame/CloseButton` | GuiButton | kapat |

İsteğe bağlı: `QuestsFrame` içinde `QuestTemplate` (GuiObject; içinde `NameLabel`, `ProgressLabel` TextLabel ve `ClaimButton` GuiButton) varsa her görev için kopyalanır.

### AchievementsGui (sadece lobide açık)

Başarımlar ve Soul dex. Controller: `AchievementController`.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `OpenButton` | GuiButton | paneli aç/kapat; alınacak ödül varsa yazısı "Achievements (!)" olur |
| `AchievementsFrame` | GuiObject | panel |
| `AchievementsFrame/TitleLabel` | TextLabel | başlık |
| `AchievementsFrame/AchievementsTab` | GuiButton | başarımlar sekmesi (seçili sekme vurgulu renk alır) |
| `AchievementsFrame/DexTab` | GuiButton | Soul dex sekmesi |
| `AchievementsFrame/CountLabel` | TextLabel | "2/12 claimed" ya da "1 owned · 0 seen · 1 total" |
| `AchievementsFrame/ListFrame` | GuiObject | her başarım ya da Soul için bir satır eklenir (`ScrollingFrame` + `UIListLayout` önerilir) |
| `AchievementsFrame/CloseButton` | GuiButton | kapat |

İsteğe bağlı: `ListFrame` içinde `RowTemplate` (GuiObject; içinde `NameLabel`, `ProgressLabel` TextLabel ve `ClaimButton` GuiButton) varsa her satır için kopyalanır. Soul dex satırlarında `ClaimButton` gizlenir.

### EndlessBoardGui ve KillsBoardGui (SurfaceGui, lobideki panolar)

Haftalık liderlik tabloları. Controller: `LeaderboardController`. Güneyden avluya giden yolun iki yanında: solda en uzun hayatta kalma (`EndlessBoardGui`, pano `Workspace.Lobby.EndlessBoard`), sağda bir run'da en çok öldürme (`KillsBoardGui`, pano `Workspace.Lobby.KillsBoard`). Adlar ve yerler `Config/Leaderboard` `Boards`'ta. Şablon `assets/UI/<GuiName>` bir **SurfaceGui**'dir (ScreenGui değil); tablo pano parçasının ön yüzüne (Front) çizilir. Pano yoksa yer tutucu konur. İki şablon aynı parçaları kullanır.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `TitleLabel` | TextLabel | başlık |
| `RowsFrame` | GuiObject | içinde `Row_1` .. `Row_10` (GuiObject; her birinde `RankLabel`, `NameLabel`, `ValueLabel` TextLabel; eski `WaveLabel` adı da kabul edilir). Boş sıralar gizlenir |
| `EmptyLabel` | TextLabel | bu hafta kimse yoksa görünür |
| `YouLabel` | TextLabel | oyuncunun bu haftaki en iyisi |
| `ResetLabel` | TextLabel | haftalık sıfırlamaya kalan süre (Pazartesi 00:00 UTC) |

### RoomGui (sadece lobide, oda sahibine)

Lobi odası penceresi. Controller: `RoomController`. Boş odaya giren lider ya da tek oyuncu odanın sahibi olur ve bu pencere açılır; odadan çıkınca kapanır. Değerleri sunucu gönderir (`Remotes.RoomState`), seçimi sunucu doğrular.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `RoomFrame` | GuiObject | pencere; oda sahibiyken görünür |
| `RoomFrame/RoomTitleLabel` | TextLabel | "Odan" |
| `RoomFrame/RoomMapButton` | TextButton | "Harita: <ad>"; basınca sıradaki harita |
| `RoomFrame/RoomDifficultyButton` | TextButton | "Zorluk: <ad>"; basınca odadakilerin hepsinin açtığı sıradaki zorluk |
| `RoomFrame/RoomPlayersLabel` | TextLabel | "2/4 oyuncu" |
| `RoomFrame/RoomHintLabel` | TextLabel | ne yapılacağı (seçip Başlat / geri sayım sürüyor) |
| `RoomFrame/RoomStartButton` | TextButton | "Başlat" (geri sayımı başlatır) / "İptal" |

### TrainingGui (sadece antrenman alanında)

Silah deneme ekranı. Controller: `TrainingController`. Oyuncu dojo bölgesinden antrenman alanına ışınlanınca açılır, çıkınca kapanır. Bütün silahlar, evrimler ve Soul'lar listelenir; hasarı ve yetenekleri sunucu hesaplar.

| Parça | Sınıf | Ne yapar |
| --- | --- | --- |
| `TrainingFrame` | GuiObject | pencere; alandayken görünür. Kuklayı kapatmayacak yerde olmalı (yer tutucu: alt orta) |
| `TrainingFrame/ToggleButton` | GuiButton | paneli açar / kapatır ("Silah / Soul seç" / "Paneli kapat"). Alana gelince panel kapalıdır |
| `TrainingFrame/BodyFrame` | GuiObject | sadece panel açıkken görünür; sekmeler, liste, seviyeler, `WeaponLabel`, `TotalLabel`, `BestLabel`, `HitButton`, `ResetButton`, `ExitButton` bunun içinde olmalı. Dışındakiler (`ToggleButton`, `DpsLabel`, `HealthLabel`, `HealthBarFrame`, `SkillButton`, `UltimateButton`) her zaman görünen küçük şerittir |
| `TrainingFrame/WeaponLabel` | TextLabel | "Kunai · Sv 3"; Soul sekmesinde "Pan Hime · Tier 1" |
| `TrainingFrame/DpsLabel` | TextLabel | son `DpsWindow` sn'nin DPS'i |
| `TrainingFrame/TotalLabel` | TextLabel | sıfırlamadan beri toplam hasar |
| `TrainingFrame/BestLabel` | TextLabel | en yüksek tek vuruş |
| `TrainingFrame/WeaponsTabButton`, `SoulsTabButton` | GuiButton | liste silahları / Soul'ları gösterir |
| `TrainingFrame/ListFrame` | GuiObject | her silah ve Soul için bir düğme eklenir, sadece açık sekmeninkiler görünür (yatay `UIListLayout` önerilir) |
| `TrainingFrame/LevelsFrame` | GuiObject | her seviye için bir düğme eklenir (evrimde gizli); Soul sekmesinde Tier'lar |
| `TrainingFrame/HitButton` | GuiButton | "Kukla vuruyor: Açık / Kapalı" |
| `TrainingFrame/HealthLabel` | TextLabel | "Can 88 / 100 (+30 kalkan)" |
| `TrainingFrame/HealthBarFrame/HealthFillFrame`, `ShieldFillFrame` | GuiObject | can barı: genişlikleri canın ve kalkanın oranı; kalkan canın sağında başlar (kod X konumunu ve genişliği yazar). Şeritte her zaman görünür |
| `TrainingFrame/SkillButton`, `UltimateButton` | GuiObject | denenen Soul'un Q ve ultisi; `HudGui`'deki `SkillButton` gibi (`CooldownLabel`, `CooldownOverlay`, isteğe bağlı `IconImage`), yetenek yoksa gizli |
| `TrainingFrame/ResetButton` | GuiButton | sayaçları ve Soul beklemelerini sıfırla, canı doldur |
| `TrainingFrame/ExitButton` | GuiButton | lobiye dön |

İsteğe bağlı: `ListFrame` içinde `WeaponTemplate` (GuiButton; içinde `IconImage`, `NameLabel`, `RarityStroke`, `RarityLabel`: nadirlik adı, rengini kod yazar), `LevelsFrame` içinde `LevelTemplate` (TextButton).

Alanın modeli: `Workspace.Lobby.TrainingArena` (Model; pivotu zeminin ortasında, zemin `Config/Training` `ArenaSize` boyunda), içinde `Dummy` (kukla: Model ya da BasePart). Kukla parçalarında `CanQuery = false` (yer efektleri üstüne çizilmesin) ve `CanCollide = false` (iz bırakan silahlar için içinden yürünür) olsun. Yoksa kod yer tutucu ahşap zemin, çit, fener ve kukla kurar.

### Lobi yerleşimi ve bölgeleri (Kişi 3)

Yerleşim Osman'ın Kasumi lobi haritasına göre (`maps/KasumiLobby.rbxm`, Workspace kökünde `Kasumi`; kuzey = -Z, güney = +Z, Merkez Avlu (0, 0, 0)); sayılar `Config/Lobby`'de. Haritanın içindeki `SpawnLocation` (`KasumiSpawn`) lobi doğma noktası sayılır; run sunucusunda harita ve `ReplicatedStorage.HanamiGeometry` açılışta silinir. Oda pedleri ve liderlik panoları haritada çizili; kod yer tutucu diski ve panoyu onların üstüne koyar. Kuzeyde Run Portalı kapısı ve önünde üç oda pedi (`Workspace.Lobby.Portals.portal_1..3`, varsayılan zorluk Normal / Hard / Insane; Easy oda penceresinden seçilir), güneyde doğma noktası (`Workspace.Lobby` içinde bir `SpawnLocation`; yoksa `SpawnPosition`'da yer tutucu `LobbySpawn`. Lobideyken `Workspace.Lobby` dışındaki SpawnLocation'lar kapatılır).

Bölgeler `Config/Lobby` `Zones` (yarıçap `ZoneRadius`). Model `Workspace.Lobby.Zones.<Id>`; Model ise kökü `Root` (BasePart), bölgenin merkezi onun konumudur. Yoksa `Position`'da yer tutucu renkli disk ve üstünde adı çizilir.

| Bölge | Yer | Girince |
| --- | --- | --- |
| `zone_dojo` | kuzeybatı | oyuncu antrenman alanına ışınlanır, `TrainingGui` açılır |
| `zone_gacha` | batı | `GachaGui` açılır; menü düğmesi buraya ışınlar |
| `zone_inventory` | güneybatı | `EquipmentGui` açılır (menü düğmesi her yerde açar) |
| `zone_statues` | güneybatı köşe | (işaret) |
| `zone_rewards` | kuzeydoğu | `DailyGui` açılır (menü düğmesi her yerde açar) |
| `zone_shop` | doğu | `ShopGui` açılır; menü düğmesi buraya ışınlar |
| `zone_chests` | güneydoğu | `EquipmentGui` açılır (sandık açma orada) |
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

## Yeni ekran veya parça

Kodun okuduğu her yeni parça hem bu belgeye hem ilgili controller'daki `SPEC` tablosuna eklenir. Bir parçanın adı değişirse iki taraf birlikte değişir. Aksi halde oyun yer tutucuya düşer ve konsolda uyarı görünür.
