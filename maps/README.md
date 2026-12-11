# maps/

Haritalar (Kişi 3). Bu klasör Rojo ağacında **değil**: binlerce part ReplicatedStorage'a kopyalanmasın diye haritalar elle içe aktarılır.

## EndlessKeep.rbxm

Ana arena, Endless Keep (eski çalışma adı Infinity Castle; 2026-12-11'de yeniden adlandırıldı). **Bitmemiş ön çalışma**, test geri bildirimi için.

- 12.017 part, 20 ışık kaynağı (mobil bütçe: en fazla 20). Daha önce kapatılmış 18 ışık haritadan çıkarıldı; ana place'te `ServerStorage["LightsMoved_2026-12-11"]` klasöründe duruyor, `RevertLights` ile geri konur.
- Arenadan görünmeyen 1.023 parça çıkarıldı (2026-12-11, arena içinden ve kamera yüksekliğinden ışın atışıyla). Ana place'te bu parçalar silinmedi: `ServerStorage["CullMoved_2026-12-11"]` klasöründe duruyor, `RevertCull` ile geri konur; tam yedek `MapBackup_PreCull_2026-12-11`.
- Kaynak: Studio'daki ana place, `Workspace.Map.EndlessKeep`.
- Skybox asset'leri Kişi 3'ün kişisel hesabından yüklü; grup kurulunca yeniden yüklenecek.
- Renk ve ışık ayarları: `docs/art-style.md`.

### Nasıl denenir

1. Kendi **boş test place**'ini aç (ana place'e veya başka bir oyuna değil).
2. Explorer'da **Workspace**'e sağ tıkla, **Insert from File...** seç ve `maps/EndlessKeep.rbxm`'yi seç (ya da dosyayı viewport'a sürükle).
3. Kod için her zamanki gibi `rojo serve` ve Rojo eklentisinden Connect.

Haritayı güncellerken: Studio'da modele sağ tıkla, **Save to File...** ile bu dosyanın üstüne kaydet ve commit et.

## EndlessKeep_Lighting.rbxm

Arenanın ışık ayarları, `Lighting` altındaki 6 nesne: `Sky` (v4 gökyüzü), `Atmosphere`, `Bloom`, `SunRays`, `DepthOfField` ve renk ayarı `EndlessKeepGrade` (ColorCorrection).

- Kaynak: ana place'in `Lighting`'i (2026-12-11).
- Sky ID'leri (Kişi 3'ün hesabında): Ft 113586641553467, Bk 87214159370930, Lf 124197657085436, Rt 135616256589599, Up 120734863057762, Dn 72091072285281. PNG'ler: `art/sky/`.
- Denemek için: Explorer'da **Lighting**'e sağ tıkla, **Insert from File...** ile bu dosyayı seç. Lighting'te aynı türden eski efekt varsa (ör. ikinci bir Sky) önce onu kaldır.
