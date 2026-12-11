# Stil Rehberi (H1)

Durum: taslak · Ekip onayı: Pazar demosu bekleniyor · Kaynak: Kişi 3 iş planı, H1 · Studio palet modeli: `assets/Palette/ColorPalette`

**Tek cümleyle:** Sonsuz bir iblis kalesi. Koyu ahşap, lake kırmızısı ve yanan kağıt pencereler kızıl bir sisin içinde duruyor. Oyuncu tarafı camgöbeği, tehlike parlak kırmızı.

Kale renkleri tahmin değil, Studio'daki Endless Keep arenasından (eski adı Infinity Castle) ölçüldü (`Workspace.Map.EndlessKeep`, yaklaşık 16.000 Part, alana göre ağırlıklı, 2026-12-10). **Harita henüz bitmedi:** Bu değerler başlangıç noktasıdır. F1-1, F2-1 ve F2-2 sırası gelince harita revize edilirken palet ve ışık da birlikte gözden geçirilir.

## 1. Renk paleti (8 ana renk)

### Kale renkleri (ortam)

| # | Ad | Ana ton | Ara tonlar | Malzeme | Nerede |
|---|---|---|---|---|---|
| 1 | Koyu Ahşap | `#2A1910` (42, 25, 16) | açık: Döşeme `#543422` (84, 52, 34) | Wood, WoodPlanks | Kalenin yarısından fazlası: gövdeler, kirişler, kasetler; açık tonu zemin tahtası ve basamaklar |
| 2 | Çatı Kayrağı | `#2B3038` (43, 48, 56) | koyu: `#1E1E22` (30, 30, 34) | Slate | Çatılar, saçaklar |
| 3 | Lake Kırmızısı | `#801E16` (128, 30, 22) | koyu: `#6C1A13` (108, 26, 19) | Wood | Korkuluklar, köşe kolonları, alınlıklar |
| 4 | Sıva | `#B29A7E` (178, 154, 126) | açık: `#D6C4A6` (214, 196, 166) | Plaster | Duvar dolguları, kat bantları |
| 5 | Tatami | `#B0A068` (176, 160, 104) | — | Fabric | Arena zemini |
| 6 | Fener Işığı | `#FFC066` (255, 192, 102) | açık: Shoji Kağıdı `#FFE49A` (255, 228, 154) | ışık / SmoothPlastic | Fener ve pencere ışıkları, kağıt paravanlar; UI'da altın, ödül ve metin |

### Oynanış renkleri (anlamı sabit)

| # | Ad | Hex | `Color3.fromRGB` | Anlamı ve kullanımı |
|---|---|---|---|---|
| 7 | Kan Kırmızısı | `#D4143C` | 212, 20, 60 | **Sadece tehlike:** mob gözleri ve vurguları, boss saldırı uyarıları, hasar alma, can barı |
| 8 | Ruh Camgöbeği | `#3FD8E0` | 63, 216, 224 | **Sadece oyuncu tarafı:** XP küresi ve barı, toplama menzili, dost VFX, iyileşme |

**Ek vurgu: İblis Moru** `#7E3AA8` (126, 58, 168). Sadece elit mob parıltısı, iblis büyüsü ve ana bossun 2. fazı için kullanılır. Ortamda kullanılmaz.

Kurallar:
- **Kırmızı = tehlike, camgöbeği = oyuncu.** Bu iki renk başka iş için kullanılmaz. 150 mobun arasında oyuncu bunları düşünmeden okumalı.
- **Kale zaten kırmızımsı.** Tehlike kırmızısı lake kırmızısından ayrışmak için daha parlak ve doygundur, oyunda Neon veya parlama ile kullanılır. Kızıl sis içinde kaybolma riski var; F1-6 ve F2-7'de gerçek arenada kontrol edilir.
- **Yerde altın ya da sandık yok.** Fener Işığı tonu para ve ödül anlamını sadece arayüzde taşır.
- Yeni bir renk eklemek ekip kararıdır. Her ana rengin tablodaki ara tonları serbesttir.

### Nadirlik renkleri (UI)

Kaynak: Figma UI kiti (esas alınan). Sadece arayüzde kullanılır: kart çerçevesi, nadirlik şeridi, item ve Soul kutuları. Ortamda kullanılmaz.

| Nadirlik | Hex | `Color3.fromRGB` | Nerede |
|---|---|---|---|
| Common | `#9AA0A6` | 154, 160, 166 | hepsi |
| Uncommon | `#5BC157` | 91, 193, 87 | **sadece Soul** |
| Rare | `#3A7BE8` | 58, 123, 232 | hepsi |
| Epic | `#B05CF0` | 176, 92, 240 | hepsi |
| Legendary | `#FF8A1F` | 255, 138, 31 | hepsi |
| Mythic | `#FF4FB8` | 255, 79, 184 | hepsi |

- **Uncommon sadece Soul'larda var.** Silah, kart, item ve diğer her şeyde 5 nadirlik kullanılır: Common, Rare, Epic, Legendary, Mythic.
- Kişi 1 için not: koddaki `Types.Rarity` listesinde Uncommon yok; Soul'lar için eklenmesi gerekiyor.
- Mythic pembe, tehlike kırmızısından (`#D4143C`) ayrışır; Legendary turuncu, Fener Işığı'ndan (`#FFC066`) daha doygundur.
- **İstisna:** Seri A2 kart çerçevesinde (`art/kartlar/seri-A2/`) Legendary görsel olarak altın tonda bırakıldı; UI'daki şerit ve metin rengi yine `#FF8A1F`.
- Kart yazıları **Gotham** (Figma'da Montserrat Black). Kart görsellerinin asset ID'leri: `src/shared/Config/CardImages.luau`.

## 2. Işık (arenanın şu anki ayarı, kesin değil)

Arena şu an gece değil, kızıl sisli sıcak bir öğleden sonra ışığında. Bu ayar F2-2'de (harita ışığı ve atmosfer) revize edilecek; aşağıdaki değerler sadece bugünkü durumun kaydıdır.

| Ayar | Değer |
|---|---|
| `Lighting.ClockTime` | 14 |
| `Brightness` | 0.4 |
| `Ambient` / `OutdoorAmbient` | (104, 84, 78) / (160, 128, 112) |
| `ColorShift_Top` | (240, 130, 90) |
| `ExposureCompensation` | 1.5 |
| `Atmosphere` | Color (190, 86, 52), Decay (92, 34, 30), Density 0.1 |
| `Bloom` | Intensity 0.8, Size 28, Threshold 0.95 |
| `ColorCorrection` (EndlessKeepGrade) | Tint (255, 236, 220), Contrast 0.15, Saturation 0.08 |
| Işık kaynakları | Fener Işığı tonunda (255, 192, 102) yaklaşık 34 PointLight ve 22 SurfaceLight |

- **Bütçe:** Planda haritada en fazla 20 PointLight var; arenada şu an 34 tane var. F2-2'de harita revize edilirken bu sınır göz önünde tutulur.
- **Boss anı (öneri):** `ColorCorrection.TintColor` daha kırmızıya kayar. Ana boss faz 2'de İblis Moru'na kayar.
- **Önemli:** Aynı renk kodu bu ışık altında çok daha koyu ve sıcak görünür (örneğin tatami bal rengine döner). Renk kararları sadece arenanın kendi ışığında verilir; gündüz ışığındaki bir test place'i temsili değildir.

## 3. Malzeme seti

| Malzeme | Kullanım |
|---|---|
| Wood / WoodPlanks | Kale ahşabı ve lake kısımlar |
| Slate | Çatılar, saçaklar, taş zemin |
| Plaster | Sıva duvarlar |
| Fabric | Tatami |
| SmoothPlastic | Karakterler, moblar, bosslar, silahlar, kağıt paravanlar |
| Neon | **Sadece parlaması gerekenler:** gözler, VFX, silah evrimi, elit parlaması |

- **Lake ve ahşap asla Neon olmaz.** Neon'da parlak turuncu-kırmızıya döner ve tehlike kırmızısına benzer.
- **Fener Işığı Neon'da sarıya kayar.** Neon'da turuncu isteniyorsa daha koyu bir ton seçilir.
- Doku (Decal/Texture) kullanılmaz, detay renk bloklarıyla verilir. İstisnalar: UI, Soul portreleri, shoji kağıdı desenleri ve Endless Keep arka plan görselleri.

## 4. Low-poly kuralları

- Şekiller blok halinde ve az parçalıdır. Model, uzaktan ve yukarıdan bakan kamerada silüetinden tanınmalı.
- Her mobun **1 imza şekli** (örneğin büyük el topu, şişkin gövde) ve **1 vurgu rengi** olur; 6 parça sınırında imza şekli en büyük parçaya verilir. Gövde koyu ve nötr kalır (örneğin Çatı Kayrağı); tatami zeminde koyu gövde iyi ayrışır.
- Boy sınıfları: küçük (sürü), orta, büyük (tank). Aynı haritadaki moblar boyutla da ayrışmalı.
- Kenarlar keskin; kavisli yüzey sadece gerektiğinde ve az parçayla.
- **Mob modeli en fazla 6 parça/MeshPart** ve 1 doku (takım reposu kuralı; planın 30–80'i geçersiz). Az parçayla okunur silüet için MeshPart tercih edilir. Boss 250, silah 40, harita 8.000 parça (plan).
- Dokular en fazla 1024×1024.
- Model içi Instance adları takım reposundaki `CLAUDE.md`'ye göredir: kök Part `Root`, vuruş alanı `Hitbox`, tutma noktası `Handle`, efekt bağlantısı `VfxAttachment`. Model adı önekli: `Mob_Dasher`, `Boss_StoneGolem`, `Weapon_Kunai`.
- **Karakterler özgündür:** Var olan anime karakterlerinin adı ve görünüşü kullanılmaz. Renk, silüet ve imza objesi tamamen özgün tasarlanır.

## 5. Referans panoları

Görselleri ekip ekler. Her panoya 5–10 görsel yeter. Görseller sadece ilham içindir, doku olarak kullanılmaz.

### Pano A: Harita atmosferi
Başlangıç: Kişi 3'teki arena referans görselleri (kuleler, arena, ters kuleler). Aranacak: sonsuz kat ve kule hissi, kızıl sis, yanan kağıt pencereler, lake korkuluklar.
- [ ] görsel ekle

### Pano B: Mob silüetleri
Aranacak: Uzaktan okunan low-poly yaratıklar, abartılı orantılar (çok kol, iri gövde, minik ve çok sayıda), Roblox'ta iyi okunan blok karakterler, elit varyant için parlama örnekleri.
- [ ] görsel ekle

### Pano C: UI
Aranacak: Koyu ahşap/koyu panel ve sıcak vurgu kullanan oyun arayüzleri, nadirlik çerçeveleri, telefonda okunan büyük butonlar, kart seçim ekranları.
- [ ] görsel ekle

## 6. Hızlı kontrol listesi (her teslimden önce)

- [ ] Sadece bu paletin renkleri ve ara tonları kullanıldı
- [ ] Kırmızı sadece tehlike, camgöbeği sadece oyuncu tarafı
- [ ] Neon sadece parlaması gereken yerde; lake ve ahşap Neon değil
- [ ] Arenanın kendi ışığında, en düşük grafik ayarında silüet okunuyor
- [ ] Bütçe tablosunun içinde
