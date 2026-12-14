# F1-10: Performans ölçümü ve kapı testi

Tarih: 2026-12-10. Ölçen: Kişi 1 (Claude ile, Roblox Studio, Windows PC).

## 1. Studio ölçümleri (PC, tek oyuncu, 150 mob)

Kurulum: `SwarmServerRole = "Run"`, `waves_test` dalgası 150 moba (120 slime, 30 dasher) ulaşana kadar beklendi, oyuncu ölümsüz, varsayılan silah (kunai) açık.

| Kalem | Bütçe (CLAUDE.md) | Ölçülen | Durum |
| --- | --- | --- | --- |
| Sunucu mob tick'i, 150 mob | 15 Hz, < 5 ms | 15 Hz (75 tick / 5 sn); ort 1.5–1.8 ms, nadiren en kötü 5–8 ms | ✓ ort. bütçede; ara sıra sıçrama (aşağıda) |
| Sunucu kare hızı | - | 60 kare/sn, en uzun kare 21 ms | ✓ |
| Ağ | oyuncu başına < 50 KB/sn | 17.7 KB/sn/oyuncu (150 mob) | ✓ |
| İstemci, çizilen mob | ~120, en yakınlar önce | en fazla 120; FPS düşünce 40'a kadar iner | ✓ |
| İstemci, `Swarm.MobRenderer` | - | kare başı 0.07 ms (40 model) | ✓ |
| İstemci, `Swarm.ProjectileRenderer` / `Swarm.OrbRenderer` | - | kare başı < 0.01 ms | ✓ |
| Mobun oyuncunun içine girmesi | - | önce 0.2–1.6 stud içeri; düzeltmeden sonra 6000 örnekte en yakın 2.50 stud (sınır 2.5) | ✓ düzeltildi |

Notlar:
- **İstemci FPS'i Studio'da ölçülemedi.** Studio penceresi odakta değilken istemci kareleri 15/sn'ye kısılıyor (motorun davranışı, kodla ilgisi yok). Bu yüzden kalite ayarı Studio'da hemen 40 moba indi; bu, aşağı inme yolunun çalıştığını gösteriyor. Gerçek FPS cihazda ölçülmeli (bölüm 3).
- **Sunucu sıçramaları (5–8 ms):** 150 mob sabitken bazı 5 sn'lik pencerelerde en kötü tick 5–8 ms. Ortalama 1.6 ms. Olası nedenler: Luau çöp toplama veya Studio'nun aynı makinede istemciyi de çalıştırması. Gerçek sunucuda (Roblox) Developer Console > Server Stats ile tekrar bakılmalı. Ortalama bütçenin 3'te biri olduğu için şimdilik engel değil.
- Ölçümler `ServerStorage.SwarmDebugCommand` ("perf", "positions") ve MicroProfiler (LibMP) ile alındı.

## 2. Bu PR'daki değişiklikler

- **Kalite ayarı (istemci):** `MobRenderer` FPS'i `QualityCheckInterval` (2 sn) aralıkla ölçer. FPS `QualityLowFps` (28) altındaysa çizilen mob sınırı `QualityStep` (10) azalır, en az `MinRenderedMobs` (40). FPS `QualityHighFps` (45) üstündeyse geri çıkar, en fazla `MaxRenderedMobs` (120). Değerler `Config/Swarm.luau`'da.
- **MicroProfiler etiketleri:** sunucuda `Swarm.Tick`, istemcide `Swarm.MobRenderer`, `Swarm.ProjectileRenderer`, `Swarm.OrbRenderer`. MicroProfiler'da (Ctrl+F6) bu adlarla aranabilir.
- **Mob üst sınırı:** `MaxMobs = 150` olarak kalıyor. Sunucu ortalaması bütçenin çok altında; cihaz testinde istemci 30 FPS'i tutmazsa önce `MaxRenderedMobs` düşürülmeli, sunucu sınırı değil.
- **Oyuncunun içine giren moblar:** itişmeden sonra oyuncuya Hitbox + gövde yarıçapından yakın mob dışarı itiliyor (oyuncu başına ızgara sorgusu).

## 3. Kapı testi planı (ekip dışı)

Amaç: orta seviye Android'de 4 oyunculu run'da sabit 30 FPS ve oyunun anlaşılır olduğunu görmek.

**Ön koşul (Efe):** oyunu Roblox'a yayınlamak (Private veya Friends erişimi). Teleport ve ayrılmış sunucu sadece yayınlanmış oyunda çalışır.

**Katılımcılar:** ekip dışından 4–8 kişi; en az 2'si orta seviye Android telefonla (ör. 3–4 GB RAM, 2–3 yıllık cihaz), en az 1'i iPhone, geri kalanı PC.

**Oturum (yaklaşık 20 dk, 4'lü gruplar):**
1. Lobide aynı portala girin, birlikte run sunucusuna gidin (F1-9 kabul kriteri: 2–4 kişi aynı sunucuda).
2. 10 dk oynayın. En az 2 seviye atlama olsun (F1-7: tek duraklama, her pencerede ayrı kart).
3. Telefonda Shift+F5 yok: bunun yerine Roblox menüsünden **Settings > Performance Stats** açılır, FPS ekran görüntüsü alınır (başta, 5. dk, 10. dk).
4. PC'deki biri **F9 > Developer Console > Server Stats / ScriptProfiler** ile sunucuyu izler; `[Swarm] ... tick ort` satırları Studio dışında görünmez, Developer Console'daki Server Jobs ve ağ değerleri not edilir.

**Not edilecekler (her cihaz için):**

| Cihaz | Oyuncu sayısı | FPS (başta / 5. dk / 10. dk) | Takılma var mı | Isınma | Not |
| --- | --- | --- | --- | --- | --- |
| | | | | | |

**Sorular (oturum sonu, 2 dk):** Ne yapacağını anladın mı? Kart seçimi net miydi? Seviye atlama duraklaması rahatsız etti mi? Tekrar oynar mısın?

**Geçme koşulu:** orta seviye Android'de 4 oyunculu run boyunca FPS ≥ 30 (anlık düşüşler hariç), sunucu tick'i 15 Hz'te kalıyor, kopma yok.

**Geçmezse:** önce `Config/Swarm.luau`'da `MaxRenderedMobs` (120 → 80) ve `QualityLowFps` ayarlanır; yetmezse mob modellerinin parça sayısı (Kişi 3) ve `AnimationDistance` düşürülür.

## 4. Sonuçlar

Kapı testi yapılınca bu bölüm doldurulacak.

## 5. Harita başına ölçüm (F4-5)

Run sunucusunda sadece seçilen haritanın modeli Workspace'te durur (`MapService`); lobide hiçbir harita yüklü değil. Harita durumu: `SwarmDebugCommand:Invoke("map")` (parça sayısı, doğma noktaları).

Studio (PC, 1 oyuncu, Easy, ~55-75 mob), 2026-12-11:

| Harita | Workspace'teki Instance | Harita parçası (Part / MeshPart) | Mob doğma noktası | Sunucu tick (ort / en kötü) | İstemci FPS (en kötü kare) |
| --- | --- | --- | --- | --- | --- |
| `map_endless_keep` (EndlessKeep) | 14.672 | 12.017 / 0 | yok (halka) | 0.58 / 0.77 ms | 60 (20 ms) |
| `map_moonlit_shrine` (yer tutucu arena) | 1.629 | 23 / 0 | 16 + boss | 0.50 / 0.92 ms | 60 (18 ms) |

Notlar:
- Sunucu tick'i haritadan bağımsız (moblar fizik kullanmaz); fark istemcinin çizim ve bellek yükünde.
- EndlessKeep 12 bin parça: mobilde en büyük risk. Kişi 3: uzaktaki dekoru (Environment) birleştirip MeshPart'a çevirmek ya da `Model.LevelOfDetail` / StreamingEnabled ile hafifletmek önerilir. Arena duvarlı ise `MobSpawn` noktaları eklenmeli (yoksa moblar oyuncunun etrafındaki halkada, duvar dışında da doğabilir).
- 2. haritanın gerçek modeli gelince ve kapı testinde (4 oyuncu, orta seviye Android) tablo yeniden doldurulur.

## 6. Kemik animasyonlu örümcekler (2026-12-14)

Studio (PC, 1 oyuncu, EndlessKeep), `TinySpider` ve `BloatedSpider` modelleri (PR 95) ile:

| Kalem | Ölçülen |
| --- | --- |
| Mesh | TinySpider 3.154 üçgen, 41 kemik; BloatedSpider 3.034 üçgen, 23 kemik |
| Doku | ikisinde de SurfaceAppearance, 4 harita (Color, Normal, Roughness, Metalness), hepsi 512x512 |
| Üçgen (Opaque) | harita ~145 bin; 114 örümcek çizilince ~524 bin (örümcek başına ~3,3 bin, uzakta da azalmıyor) |
| Animasyon | önce 40 stud içindeki her örümcek (120'ye kadar) Walk oynatıyordu; PR 95 testinde 40 animasyonlu örümcek ~33 → 31,5 FPS |
| Efektler (4 yeni evo birlikte) | aynı anda en fazla ~25 efekt diski (PetalBlade 10, FireTrail 10, SandTornado 3, AquaWave 1); ağ ve çizim payı küçük |

Değişiklik: kemik animasyonu sadece en yakın `MaxAnimatedMobs` (16) mobda ve `AnimationDistance` (30) içinde oynar; kalite ayarı çizilen mob sınırını düşürünce bu sınır da aynı oranda düşer. Ölçüm: 120 örümcek 30 stud içindeyken animasyonlu model 120 → 16.

Asset tarafı (Kişi 3), mobil için en büyük kazanç:
- Sürü mobu ekranda küçük: TinySpider ~800–1.000 üçgen, BloatedSpider ~1.200–1.500 üçgen hedefi (şu an ~3.100).
- TinySpider'daki fazla kemikler (`bone_31`–`bone_38` gibi) temizlenip ~20 kemiğe inilmeli.
- Sürü mobunda PBR gereksiz: Metalness ve Roughness haritaları çıkarılmalı, Color + Normal 256x256 yeterli (ya da SurfaceAppearance yerine sadece MeshPart dokusu).
