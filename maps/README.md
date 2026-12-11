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
