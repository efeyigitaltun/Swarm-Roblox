# maps/

Haritalar (Kişi 3). `rojo serve` / `rojo build` haritayı kendisi `Workspace.Map.EndlessKeep` olarak yerleştirir (`default.project.json`); elle içe aktarmak gerekmez. ReplicatedStorage'a değil Workspace'e gider.

## EndlessKeep.rbxm

Ana arena, Endless Keep (eski çalışma adı Infinity Castle; 2026-12-11'de yeniden adlandırıldı). **Bitmemiş ön çalışma**, test geri bildirimi için.

- 12.017 part, 20 ışık kaynağı (mobil bütçe: en fazla 20). Daha önce kapatılmış 18 ışık haritadan çıkarıldı; ana place'te `ServerStorage["LightsMoved_2026-12-11"]` klasöründe duruyor, `RevertLights` ile geri konur.
- Arenadan görünmeyen 1.023 parça çıkarıldı (2026-12-11, arena içinden ve kamera yüksekliğinden ışın atışıyla). Ana place'te bu parçalar silinmedi: `ServerStorage["CullMoved_2026-12-11"]` klasöründe duruyor, `RevertCull` ile geri konur; tam yedek `MapBackup_PreCull_2026-12-11`.
- Kaynak: Studio'daki ana place, `Workspace.Map.EndlessKeep`.
- Skybox asset'leri Kişi 3'ün kişisel hesabından yüklü; grup kurulunca yeniden yüklenecek.
- Renk ve ışık ayarları: `docs/art-style.md`.

### Nasıl denenir

1. Studio'da boş bir **Baseplate** place aç (ana place'e veya başka bir oyuna değil).
2. `rojo serve`, sonra Rojo eklentisinden **Connect**. Harita, ışık ve gökyüzü kodla birlikte gelir.
3. Baseplate'in kendi `Baseplate` parçası ve `SpawnLocation`'ı haritayla çakışırsa silin.

Haritayı güncellerken: Studio'da modele sağ tıkla, **Save to File...** ile bu dosyanın üstüne kaydet ve commit et. Rojo bağlıyken Studio'da haritaya yapılan değişiklik dosyaya kendiliğinden yazılmaz.

### Haritadaki görseller

- 213 Decal aynı görseli kullanır: `rbxassetid://73100645818828` (shoji kağıdı deseni). Kişi 3'ün hesabından yüklü, kaynak PNG repoda yok. Oyunun sahibi kendi hesabından (ya da grup) yeniden yükleyince bu ID değişmeli.

## Işık ve gökyüzü

Arenanın ışık ayarları artık dosya değil, doğrudan `default.project.json`'daki `Lighting` bölümünde: `Lighting` servisinin ayarları (ClockTime, Ambient ...) ve altındaki 6 nesne, `Sky` (v4 gökyüzü), `Atmosphere`, `Bloom`, `SunRays`, `DepthOfField` ve renk ayarı `EndlessKeepGrade` (ColorCorrection). Rojo bağlanınca Lighting'teki eski Sky/efektlerin yerine bunlar gelir.

- Kaynak: ana place'in `Lighting`'i (2026-12-11, eski `EndlessKeep_Lighting.rbxm`, git geçmişinde). Lighting servisinin kendi ayarları `docs/art-style.md`'deki tablodan.
- Sky ID'leri oyunun sahibinin (Efe) hesabında: Ft 77714173722504, Bk 137036711561903, Lf 110484877325577, Rt 111632483530469, Up 111722738669913, Dn 99248380515116. PNG'ler: `art/sky/`.
- Işığı Studio'da ayarladıysanız değerleri `default.project.json`'a yazın; Rojo bağlıyken Studio'daki değişiklik dosyaya geri yazılmaz.
