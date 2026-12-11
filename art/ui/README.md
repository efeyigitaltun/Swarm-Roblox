# art/ui/

HUD ve UI kitinin Figma'dan alınmış görüntüleri (Kişi 3). Ekip görsün ve geri bildirim versin diye burada. **HUD henüz Studio'ya kurulmadı**, oyunda yok.

Kaynak: Figma, https://www.figma.com/design/Hp7ZbbqxBm0lwhvNYjms3A (PC HUD node 6-55, telefon HUD node 6-81, Seri A2 node 30-261)

| Dosya | Ne |
| --- | --- |
| `hud_pc.png` | PC HUD (1920x1080 tasarım, 1280x720 görüntü). Sol üst: can, XP, 6 silah yuvası. Üst orta: süre. Alt orta: pasif, skill (Q), ulti (R). |
| `hud_telefon.png` | Telefon HUD (844x390). Pembe kesikli çizgi güvenli alan: Studio'da `ScreenGui.ScreenInsets = CoreUISafeInsets`. Soul butonları sağ altta zıplama düğmesinin çevresinde. |
| `ui_kit.png` | Renkler, yazı tipleri, buton, bar ve nadirlik kartları. Renk değerleri `docs/art-style.md` ile aynı. |
| `kart_seti_A2_onizleme.png` | Seri A2 kart seti, 5 nadirlik, kunai ile. Çerçeve PNG'leri `art/kartlar/seri-A2/`. |

## Notlar

- Kart yazıları **Gotham** (Figma'da Montserrat Black). `ui_kit.png` bu karardan önce alındı; oradaki diğer yazı tipleri (Bangers, Nunito, Oswald) HUD ve başlıklar için.
- Figma katman adları Roblox kuralına göre: `XxxGui`, `XxxFrame`, `XxxButton`, `XxxLabel` (`CLAUDE.md`).
- Nadirlik: **Uncommon sadece Soul'larda**, diğer her şeyde 5 nadirlik. Kişi 1 için: `Types.Rarity`'ye Soul'lar için Uncommon eklenmeli.

## Açık kararlar

- Tablet yerleşimi.
- Ultisi olmayan Soul'da ulti (R) yuvası nasıl görünecek.
