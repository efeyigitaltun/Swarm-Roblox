# art/

Kaynak görseller (Kişi 3). Bu klasör Rojo ağacında **değil**: PNG'ler oyuna Roblox'a yüklenip asset ID ile girer.

## kartlar/seri-A2/

Seviye atlama kartı çerçevesi, Seri A2 (tam renk), 5 nadirlik: `common`, `rare`, `epic`, `legendary`, `mythic`.

- Kaynak: Figma, Seri A2 (https://www.figma.com/design/Hp7ZbbqxBm0lwhvNYjms3A?node-id=30-261)
- Boyut: 942x1390. Roblox yüklerken en uzun kenarı 1024'e küçültür.
- Yazı tipi: oyunda Gotham (Figma'da Montserrat Black). Üst bant kart adı, alt kutu açıklama, ortada silah ikonu.
- Durum: taslak, test geri bildirimi için.

## silahlar/

Kart ortasındaki silah ikonları. Dosya adı = içerik ID'si (`weapon_kunai.png`). Boyut 1200x875.

## Doku sınırı

CLAUDE.md'deki bütçe 512x512 diyor (UI hariç). Ekip kararı 1024; CLAUDE.md henüz güncellenmedi.

## kartlar/seri-A2-alt1/

UpgradeCard A2 · Alt1 Kompakt (açıklamalı). Şimdilik seçilen kart düzeni: çerçeve, ikon, nadirlik adı, stat değişimi ve kısa açıklama tek görselde.

- 5 nadirlik: `kart_A2_alt1_<nadirlik>.png`, 528x756, şeffaf, kenarlarda 24 px gölge payı. `kart_A2_alt1_onizleme.png` beşi yan yana.
- Açıklama en fazla 3 satır (~70 karakter).
- Sayı stili (eski değerin görünümü, ondalık "0,8" yazımı) henüz kesinleşmedi.
- Henüz Roblox'a yüklenmedi; `CardImages.luau`'daki ID'ler hâlâ `seri-A2/` çerçevelerine ait.
