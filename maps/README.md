# maps/

Haritalar (Kişi 3). Bu klasör Rojo ağacında **değil**: binlerce part ReplicatedStorage'a kopyalanmasın diye haritalar elle içe aktarılır.

## InfinityCastle.rbxm

Ana arena, Infinity Castle. **Bitmemiş ön çalışma**, test geri bildirimi için.

- Yaklaşık 13.000 part, 20 ışık kaynağı (mobil bütçe: en fazla 20 PointLight).
- Kaynak: Studio'daki ana place, `Workspace.Map.InfinityCastle`.
- Skybox asset'leri Kişi 3'ün kişisel hesabından yüklü; grup kurulunca yeniden yüklenecek.
- Renk ve ışık ayarları: `docs/art-style.md`.

### Nasıl denenir

1. Kendi **boş test place**'ini aç (ana place'e veya başka bir oyuna değil).
2. Explorer'da **Workspace**'e sağ tıkla, **Insert from File...** seç ve `maps/InfinityCastle.rbxm`'yi seç (ya da dosyayı viewport'a sürükle).
3. Kod için her zamanki gibi `rojo serve` ve Rojo eklentisinden Connect.

Haritayı güncellerken: Studio'da modele sağ tıkla, **Save to File...** ile bu dosyanın üstüne kaydet ve commit et.
