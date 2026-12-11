# F2-12: Entegrasyon ve Faz 2 kapı testi

Tarih: 2026-12-11. Hazırlayan: Kişi 1 (Claude ile).

Faz 2 kapısı (iş planı): **1. haritada 4 kişilik tam bir run (başlangıç → ara boss → main boss) hatasız oynanıyor ve ilerleme kaydediliyor.**

## 1. Studio uçtan uca testi (main `a9fe0d5`, tek oyuncu)

| Adım | Sonuç |
| --- | --- |
| Açılış: 11 servis sırayla Init + Start, hata yok | ✓ |
| Lobi: parti paneli, 4 zorluk portalı; yeni hesapta sadece Kolay açık | ✓ |
| Kolay portalı → geri sayım → run (Studio'da aynı sunucu) | ✓ |
| Dalgalar 150 moba çıktı; sunucu tick ort. 1.3–1.5 ms, ağ 17.7 KB/sn/oyuncu | ✓ |
| Seviye atlama → kart seçimi (oyun duraklar, 20 sn'de otomatik seçim) | ✓ |
| 3. dakika ara boss (Taş Golem), 6. dakika ana boss (Kadim Golem) | ✓ |
| Ana boss öldü → "Zafer!", 104 altın, "Yeni zorluk açıldı: Normal" | ✓ |
| 10 sn sonra lobiye dönüş; profil: altın 104, bitirilen `Easy`, onboarding 4 | ✓ |
| Analitik: onboarding 1–4, Run funnel 1–4, RunEnded, Gold Source (Studio'da kayda geçmez, listede görüldü) | ✓ |
| Hile koruması: normal oyunda 0 ihlal, 0 geri alma | ✓ |

Studio'da denenemeyenler: gerçek teleport (lobi → ayrılmış run sunucusu → lobi), gerçek DataStore kaydı, 2–4 cihazla co-op, analitik paneli, mobil cihazda FPS. Bunlar yayınlanmış oyunda denenir (bölüm 2).

## 2. Yayınlanmış oyunda test

**Ön koşul (Efe):**
1. Studio'da Rojo bağlı ve `main` güncel olmalı (son commit F2-11 ya da sonrası).
2. Workspace'te test nitelikleri olmamalı (`SwarmServerRole`, `SwarmDebugAura`, `SwarmDifficulty`). Hepsi temizlendi.
3. File > Publish to Roblox ile place'i (Sürü-Roblox) yayınla. Erişimi Private veya Friends bırak.

**Oturum 1: Efe + 1 hesap (iki cihaz ya da PC + telefon), ~15 dk**

| # | Ne yapılacak | Beklenen |
| --- | --- | --- |
| 1 | İkinci hesabı davet et, kabul et | İkisi aynı partide, lider işaretli |
| 2 | Lider Kolay portalına girer | Üye de sıraya girer; 10 sn sonra **ikisi aynı run sunucusuna** ışınlanır |
| 3 | Run'da bir oyuncu ölür | İzleyici ekranı, kamera arkadaşta; ölü oyuncu kart almaz |
| 4 | Efe ölü oyuncuyu "Diril (test)" ile diriltir (sadece sahip görür) | Arkadaşının yanında, 3 sn kalkanla doğar |
| 5 | Ana bossa kadar oynayın (~6 dk) ya da herkes ölsün | Sonuç ekranı; 10 sn sonra **ikisi aynı lobiye** döner |
| 6 | Lobide profil | Altın sonuç ekranındakiyle aynı; zaferse Normal portalı açık |
| 7 | Oyundan çıkıp tekrar gir | Altın ve açılan mod duruyor (kayıt) |
| 8 | Hızlı katıl | Yer olan en kalabalık açık portala taşır |

**Oturum 2: 4 kişi (kapı testi), ~25 dk**
- 4 kişi aynı portaldan tam run (ara boss + ana boss).
- En az 1 orta seviye Android: Developer Console (F9) > Stats ile FPS (hedef 30); 4 kişide sunucu Stats > Server Tick.
- 1 oyuncu run ortasında çıkar: run sürer, mob sayısı/canı yeniden hesaplanır.
- Sonuçları bu belgeye yaz: hata, FPS, kim nerede takıldı.

**Ertesi gün (analitik):** Creator Hub > Analytics > Funnels / Economy / Custom Events. "Run" funnel'ı, onboarding, Gold ve RunEnded/PlayerDied görünmeli. Grafikler ~24 saatte dolar.

## 3. Bilinen sınırlar (Faz 3 öncesi)

- Kişi 3'ün UI'ı yok, yer tutucu ekranlar kullanılıyor (`docs/UI-sozlesmesi.md`).
- Uçma hilesi kontrol edilmiyor (Server Authority ayrı iş).
- Diriltme şimdilik test düğmesi; diriltme taşı satın alma F3-8.
- `mob_slime` 0 altın veriyor; altın dengesi Kişi 2'de.
