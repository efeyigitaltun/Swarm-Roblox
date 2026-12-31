# F4-6: Kapsam dondurma ve açık işler (Kapı 3)

Tarih: 2026-12-11. Bu belgeden sonra kapalı betaya (Faz 5) kadar **yeni sistem eklenmez**. Sadece hata düzeltme, içerik (Config verisi, model, UI şablonu) ve denge girer. Yeni bir sistem gerekirse önce bu belgeye yazılır ve ekip onaylar.

## 1. Donan kapsam (main'de, çalışıyor)

| Alan | Ne var |
| --- | --- |
| Motor | 15 Hz mob döngüsü, havuz, uzamsal ızgara, buffer ile toplu mob ağı, sunucu mermileri, XP orb'ları, istemcide kalite ayarı |
| Run | 1–4 oyuncu, ortak XP ve kart seçimi, 4 silah + evrimleri, 10 pasif kart, ara/ana boss, zafer/yenilgi, ölüm, izleme, diriltme taşı, oyuncu sayısına göre ölçekleme |
| Modlar | 4 zorluk (sırayla açılır), Endless Night (checkpoint, ödül çarpanı, çıkış portalı), 2 harita (seçim, doğma noktaları) |
| Lobi | Portallar ve TeleportAsync, parti ve hızlı katıl, harita seçimi, haftalık Endless tablosu |
| Meta | Soul gacha (pity, oranlar, ülke kuralı), Soul kuşanma ve Tier, ekipman ve sandıklar, pasif ağaç, günlük ödül/görev, başarımlar ve Soul dex, yeni oyuncu rehberi |
| Para | Mağaza (Developer Product, Game Pass), idempotent ProcessReceipt |
| Altyapı | ProfileStore (şema v13, migration'lar), hile koruması (remote hız sınırı, hız kontrolü), analitik (ekonomi, funnel, özel olaylar), İngilizce + Türkçe |

## 1b. Kapsama eklenenler (Efe onayı 2026-12-18, ekip onayı 2026-12-19)

Pasif ağaç büyütüldü (28 dal, 383 düğüm; çoğu stat dalı 20 kademe. 2026-12-28: 27 dal, 295 düğüm, stat dalları 15 kademe). Ağaçla birlikte gelen yeni küçük sistemler:

| Sistem | Nerede |
| --- | --- |
| Kart ekranında Yenile / Sürgün (run başına hak, ağaçtan; Atla 2026-12-28'de kaldırıldı) | `ProgressionService`, `Remotes.CardAction`, `UIController` |
| Run sonu +1 sandık şansı ("Ganimet") | `MatchService.grantRewards` |
| Arkadaşla oynayınca run altınına oran ("Arkadaş Bonusu") | `MatchService` (`IsFriendsWith`, run'a girişte bir kez) |
| Çevrimdışı altın (lobiye girişte, saat başı, tavanlı) ve günlük girişe ek altın | `DailyService`, şema v15 `LastOnline` |

**Efe'nin isteği (2026-12-22), ekip onayı bekliyor:** lobide antrenman alanı. Dojo bölgesine giren oyuncu boş bir alana ışınlanır, ekrandan silah ve seviye seçip kuklada dener; DPS, toplam hasar ve en yüksek vuruş görünür. Aynı ekrandan bütün Soul'ların pasifi, Q'su ve ultisi de denenir; istenirse kukla oyuncuya vurur (kalkan, can yenileme ve dirilme görülsün). Ödül ve kayıt yok. Ayarlar `Config/Training` (`Enabled = false` ile kapanır). Kod: `TrainingService`, `TrainingController`.

**Ekip onayı bekliyor (Osman'ın isteği, 2026-12-21):** boss giriş ve ölüm sinematiği. Boss gelince ve ölünce run kısa süre durur, bütün oyuncular aynı anı izler (kamera, sinema şeritleri, isim, animasyon, VFX); kart ekranı sinematikten sonra açılır. Ayarlar `Config/BossCinematics` (`Enabled = false` ile tamamen kapanır). Kod: `SwarmService` (duraklama sebepleri, `playCinematic`), `ProgressionService`, istemcide `BossCinematicController`, `MobRenderer`.

**Efe'nin isteği (2026-12-26), ekip onayı bekliyor:** ödül kodları ve topluluk ödülü. Günlük bedava bileti artırmak yerine seyrek kod (Discord'da paylaşılır) ve Roblox grubuna katılana bir kerelik ödül. Kodlar Creator Hub Configs'te (`docs/odul-kodlari.md`), ayarlar `Config/Community`. Kod: `CommunityService`, `Core/PromoCodes`, istemcide `Util/CodesView`; şema v17.

**Efe'nin isteği (2026-12-26), ekip onayı bekliyor:** oyun müzikleri. Lobide iki müzik dönüşümlü, run'da aşamaya göre üç kale müziği, ara bosslar ve ana boss için ayrı müzik, zafer ve yenilgi jingle'ı. Ayarlar `Config/Music` (`Enabled = false` ile kapanır). Kod: istemcide `MusicController`.

**Efe'nin isteği (2026-12-28), ekip onayı bekliyor:** Ayarlar ekranı (lobide ve run'da). Müzik ve ses efekti yüksekliği, hasar sayıları, boss sahnelerinde sarsıntı ve parlama, gölge ve ışıltı. Liste ve varsayılanlar `Config/Settings`. Kod: `SettingsService`, istemcide `SettingsController`, `Util/SettingsStore`; şema v21.

## 2. Yayın öncesi yapılması gerekenler (engelleyici)

| # | İş | Kim | Durum |
| --- | --- | --- | --- |
| 0 | Hata kaydı: betada test panelindeki "Hata kaydı" düzenli kontrol edilecek (tüm sunucular, 7 gün) | Kişi 1 | hazır (F5 hazırlığı) |
| 0b | Herkese açık yayından önce `Config/Security` `TestPanelForEveryone = false` (kapalı testte herkes test panelini kullanabiliyor: bedava sandık, altın) | Kişi 1 | bitti (beta öncesi kapatıldı; test edenler `TesterUserIds`) |
| 1 | Mağaza ürünleri ve Game Pass'ler oluşturulup ID'leri `Config/Shop`'a yazılacak (hepsi 0; mağazada "Yakında" görünüyor) | Kişi 1 (Efe) | açık |
| 2 | Creator Hub > Localization'da Türkçe desteklenen dil olarak eklenecek (isteğe bağlı: `localization/Swarm.csv` yüklenir) | Kişi 1 (Efe) | açık |
| 3 | Gerçek DataStore ve OrderedDataStore yayınlanmış test place'te denenecek (profil kaydı, haftalık tablo) | Kişi 1 | açık |
| 4 | 4 oyunculu run gerçek sunucuda: teleport, parti, diriltme, takım arkadaşında görülen Soul (dex) | Kişi 1 + ekip | açık |
| 5 | Kapı testi: orta seviye Android'de 4 oyunculu run 30 FPS (plan: `docs/F1-10-performans.md`) | ekip | açık |
| 6 | Soul havuzu: gacha'da tek Soul var (`soul_crow_ninja`). Betaya en az her nadirlikten birkaç Soul | Kişi 2 | açık |
| 7 | Mob çeşidi: 2 mob, 2 boss. Her harita için en az 1–2 yeni mob önerilir | Kişi 2 + 3 | açık |

## 3. Açık ama engelleyici olmayan işler

| İş | Kim |
| --- | --- |
| 2. harita: Kızıl Gelgit (`CrimsonTide`, ID `map_moonlit_shrine`) modeli var; gerçek telefonda denenecek | Kişi 3 |
| Endless Keep: 12.017 parça, MeshPart yok. Mobil için birleştirme / MeshPart; arenaya `MobSpawn` ve `BossSpawn` noktaları | Kişi 3 |
| Haritalarda `ExitPortal`, lobide `EndlessBoard` modeli, silah/kart ikonları | Kişi 3 |
| Yer tutucuyla çalışan ekranların şablonları: Gacha, Soul, Envanter, Pasif ağaç, Mağaza, Günlük, Başarımlar, Parti, Silah, Rehber, Harita (`docs/UI-sozlesmesi.md`) | Kişi 3 |
| Denge: `waves_endless_keep`, `waves_moonlit_shrine`, `waves_endless`, Endless çarpanları, başarım ve günlük ödülleri, mağaza miktarları | Kişi 2 |
| Konsolda her oyunda 3 kez "ContentId rbxassetid://203785492 failed": projede bu ID geçmiyor, Roblox'un kendi varlığı olabilir. Yayınlanmış oyunda da görünürse bakılacak | Kişi 1 |

## 4. Teknik borç (bilinen, kabul edilen)

- `Config/Swarm` `DefaultWaveSet = "waves_test"` sadece yedek; haritalar kendi dalga tablosunu kullanıyor (`waves_endless_keep`, `waves_moonlit_shrine`). `waves_test` hata ayıklama için kalıyor.
- Studio'da teleport yok: lobi sunucusu run'a dönüşüyor. Gerçek teleport akışı sadece yayınlanmış place'te denenebiliyor (madde 2.4).
- Harita seçimi kayda yazılmıyor (her girişte varsayılan harita). Beta geri bildirimine göre değerlendirilir.
- Endless Night tablosu tek (haritaya göre ayrılmıyor).

## 5. Kesme sırası (takvim kayarsa)

Yukarıdan aşağı kesilir; her biri tek Config satırıyla ya da bayrakla kapanır, kod silinmez:

1. 2. harita: model gelmezse `Config/Maps`'ten `map_moonlit_shrine` çıkarılır (seçim düğmesi tek haritayla kalır).
2. Endless Night haftalık tablosu: `Config/Leaderboard` `ShowBoard = false` (lobide pano çizilmez; skorlar yazılmaya devam eder, sonra açılabilir).
3. Otomatik roll Game Pass'i: `Config/Shop`'tan çıkarılır.
4. Endless Night: `Config/EndlessNight` `Enabled = false` (ana boss ölünce run zaferle biter).
5. Türkçe: çeviri eksik kalsa da oyun İngilizceye düşer; kesmeye gerek yok.

Kesilmez: run çekirdeği, kayıt, ödeme, hile koruması, ülke kuralı (ücretli rastgele ürün), analitik.
