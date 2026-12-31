# maps/

Haritalar (Kişi 3). Bu klasör `default.project.json` ağacında **değil**: Union geometrisi `rojo serve` ile canlı senkronlanamaz ve binlerce part ReplicatedStorage'a kopyalanmamalı. Harita `build.project.json` ile ya da elle içe aktarılır.

## KasumiLobby.rbxm (+ `_Meshes`, `_Lighting`)

Osman'ın lobi haritası, Kasumi (sakura bahçesi, avlu, bölge binaları, Hydra kapısı, Ryujin ejderhalı ada ve 3 uzak ada). Oyunun lobisi budur (`Config/Lobby` `MapModelName = "Kasumi"`): oda pedleri, bölgeler, doğma noktası ve liderlik panoları `Config/Lobby` ve `Config/Leaderboard`'da bu haritaya göre. Run sunucusunda `LobbyService` haritayı ve `HanamiGeometry`'yi açılışta siler.

- **14.706 part** (2026-12-20 tıraşı: 18.623 → 15.763; sonra 6 uzak ada çıkarıldı → 14.706). Sakura dalları ve düşen yapraklar, koi göleti, pınar, ufuk dağları ve uçurum süsleri bölge bölge Union'lara birleştirildi (`Birlesik`). Çarpışan parçalara (yollar) ve Grass malzemeli parçalara dokunulmadı.
- Oyuncuda çizilen parça ~2.550: binalar, ejderhalar, adalar, sakura taçları ve yollar istemcide `HanamiGeometry` ile EditableMesh'ten kurulur, eski parçalar yedek olarak gizlenir (mesh kurulamazsa parçalar görünür kalır).
- Uzak adalar: Citadel, Windward, Observatory, Harbour, Gate ve Orchard'ın mesh'inde gövde üçgenleri eksikti (Play'de gövdeleri kayboluyordu); parçaları ve mesh verileri çıkarıldı, yeniden çıkarılınca geri eklenebilir. Ryujin ejderhası ve adası (Orrery) Hydra kapısının (Run portalı) arkasına, kuzeye (0, 29, -340) taşındı ve lobiye bakacak şekilde döndürüldü. Falls, Shrine ve Spires yerinde.
- **2026-12-21 güncellemesi (14.651 part):** Osman'ın `Kasumi_Garden.rbxl`'inden. Yeni bölümler (Hana avlu, Hasu göletler, Taiko köprü, Noren girişler, Akari bahçe, Mizu kıyı, Engawa, Genkan, Ryū zirve, Sonsuz eşik, Kōji işlemeler); Ryujin, Islands ve Heykeller modelleri çıktı. Run kapısının önünde artık 4 ped var (Easy, Normal, Hard, Insane), doğma noktası (0, 0.6, 168), bölge işaretleri dışarı taşındı: `Config/Lobby` buna göre güncellendi.
- **2026-12-22 güncellemesi:** lobinin çevresi yenilendi.
  - `Manzara`: Blender'da yapılmış uzak sakura dağları, Fuji ve dış sıradağ (59 MeshPart, tek atlas dokusu, çarpışmaz). Eski ufuk dağları ve `HanamiGeometry` içindeki `Shinano`, `Yamazakura` çıkarıldı.
  - `Sis` ve `Zirve bulutları`: duman dokulu düz parçalar. İstemcide `LobbyMistController` yavaşça süzdürür.
  - `Cliffs/Kenar kayaları` (682 parça): adanın kenarındaki düzensiz kayalık; eski gri kürelerin yerine geldi ve çimin basamaklı kenarını gizler. Düşmeyi `Colliders/COL_Edge` duvarları engeller.
  - `Tırmanma` (49 görünmez parça): Sonsuz Kale (ejderha) kapısına önden, arkadan ve yanlardan tırmanmayı sağlar (`TrussPart` + üstte yürünen yüzeyler). Kapının arkasındaki eski merdiven kaldırıldı; `Ryū | Zirve` içinde yalnız görünmez üst yüzeyler ve zemin kaldı.
  - `LobiCimi` (TerrainRegion): lobinin çimi Terrain'dir ve modelle dışa aktarılamaz; `LobbyService` açılışta yerine serer (place'te arazi varsa dokunmaz). Çim telleri için **Workspace > Terrain > Decoration** açık olmalı: `rojo build` açar, var olan place'te bir kez elle açın. Haritayı `Kasumi_Garden.rbxl`'den yeniden dışa aktarırken bu bölgeyi yeniden ekleyin (`Terrain:CopyRegion`; `Corner` ve `GrassColor` nitelikleri).
- Kaynak: `Kasumi_Garden.rbxl` (Osman'ın yerel dosyası; önceki: `Kasumi_Ryujin_Local.rbxlx`).

- **Tabela yazıları** haritanın içinde Türkçedir; istemci oyuncunun dilinde çizer (`Config/Lobby` `MapSigns`: haritadaki yazı -> metin anahtarı). Haritada tabela ekler ya da yazısını değiştirirseniz bu listeyi de güncelleyin.

Kurulum (var olan place'e):

1. **Workspace** köküne Insert from File: `KasumiLobby.rbxm`. Model adı `Kasumi` kalmalı, taşımayın (pivotu döndürülmüş; `PivotTo` kullanmayın) ve `Workspace.Lobby` içine koymayın (`HanamiGeometry` onu Workspace kökünde adıyla arar).
2. **ReplicatedStorage**'a Insert from File: `KasumiLobby_Meshes.rbxm` (ModuleScript `HanamiGeometry`, içinde mesh verisi). Çağırmak için script eklemeyin: `LobbyMapController` lobide bir kez çağırır (iki kez çağrılırsa her şeyi iki kez kurar).
3. Place'teki `Baseplate`'i kaldırın: üst yüzü (Y=0) haritanın çimiyle aynı yükseklikte, titrer. Eski `SpawnLocation` kalabilir; lobide haritanın `KasumiSpawn`'ı dışındakiler kapatılır.
4. Işık: `KasumiLobby_Lighting.rbxm` bir `KasumiLighting` klasörüdür (Sky, ColorGrading, Bloom, Atmosphere). Place'e konmaz: lobi ve run aynı place'te, ışık ikisinde ortak (Rojo'daki `Lighting`). Gökyüzü, gün saati ve ekran efektleri ise ayrılır: `SkyService` lobide lobinin gökyüzünü, Endless Keep run'ında Infinity Castle panoramasını ve ışığını `Lighting`'e yazar (`Config/Skies`: Sky, saat ve ortam ışığı, Atmosphere, renk düzeltmesi, Bloom, SunRays). Rojo'daki `Lighting` lobinin ayarlarıdır.
5. Yayınlanmış oyunda EditableMesh'in çalıştığını kontrol edin (Game Settings > Security'deki mesh/görüntü API izni). Çalışmazsa konsolda `Kasumi fallback` uyarısı çıkar ve lobi parçalarla, daha ağır ama aynı görünümle açılır.

## EndlessKeep.rbxm

Ana arena, Endless Keep (eski çalışma adı Infinity Castle). **Ön çalışma**, test geri bildirimi için.

- **3.772 part, 20 ışık** (mobil bütçe: en fazla 20 ışık, hedef ~5.000 part). 2026-12-13 optimizasyonu: 12.017 → 3.772.
  - Uzaktaki low-poly kuleler (FarLayer) ve arenadan görünmeyen bina arka cepheleri çıkarıldı.
  - Mid/NearLayer süsleri malzeme ve renge göre Union'lara birleştirildi (`MergedUnion` niteliği).
  - Yeni: kuzeybatı köşe kulesi, birleştirilmiş uzun kuzey evi ve arenaya merdiveni, Irimoya çatılı shoji evleri, güneye aynalanmış bina dokusu, boss giriş kalesi (torii, bekçi kuleleri).
- Ana place'te hiçbir şey silinmedi: çıkarılanlar `ServerStorage` altında (`MergeMoved_2026-12-13` + `RevertMerge`, `FacadeMoved_2026-12-13`, `FarTowersMoved_2026-12-13`, `RoofMoved_2026-12-13`, `Unused_2026-12-13`); tam yedek `MapBackup_PreMerge_2026-12-13`.
- Kaynak: Studio'daki ana place, `Workspace.Map.EndlessKeep`.

### Rojo ile

- **Işık:** `default.project.json` artık `Lighting`'i içeriyor (özellikler, `Sky`, `Atmosphere`, `Bloom`, `SunRays`, `DepthOfField`, `EndlessKeepGrade`; değerler lobinin, run'da `SkyService` haritanınkini yazar). `rojo serve` + Connect yapan herkes aynı ışığı alır. `Lighting.Technology` eklentiyle ayarlanamaz: Studio'da Lighting > Technology = **ShadowMap** yapın (bir kez, place'e kaydolur).
- **Harita dahil tam place:** `rojo build build.project.json -o Swarm.rbxl`. Kod, ışık (Technology dahil) ve `Workspace.EndlessKeep` hazır gelir. Bu place'i açıp `rojo serve` ile kodu canlı senkronlamaya devam edebilirsiniz.
- **Var olan place'e harita:** Explorer'da **Workspace**'e (kökü) sağ tıkla, **Insert from File...**, `maps/EndlessKeep.rbxm`. Model adı `EndlessKeep` kalmalı: `MapService` haritayı Workspace kökünde `Config/Maps` `ModelName` ile arar.

Haritayı güncellerken: Studio'da modele sağ tıkla, **Save to File...** ile bu dosyanın üstüne kaydet ve commit et.

## CrimsonTide.rbxm

2. run haritası, Kızıl Gelgit (Osman, `Arena_V6.blend`). Siyaha yakın denizin üstünde 144 stud çaplı yuvarlak arena, 132 stud ötede ağızlı tapınak. ID'si `map_moonlit_shrine` kaldı (eski yer tutucunun yerine geldi).

- **Yer:** arena merkezi (3000, 0, 3000), tapınak (3000, 0, 2868). Su yüzeyi Y = 0. Arenayı ±4096 studun dışına taşımayın: mob konumları ağda oraya kadar sığar (`Net/MobProtocol`), dışında moblar ve bosslar görünmez olur. Workspace köküne Insert from File; adı `CrimsonTide` kalmalı.
- **Üçgen:** kaynak ~361.000; tapınak, kıyı ve figür 74.635, sudaki yansıma 14.086, mühür ve su 3.234 (toplam 91.955). En büyük parça 19.848 (Studio sınırı 20.000). Arenadan hiç görünmeyen yüzeyler (tapınağın arkası, iç yüzeyler) silindi: arkadan bakınca içi boş görünür.
- **Işık dokuya işli:** Blender'daki 18 ışık dokulara pişirildi, haritada ışık nesnesi yok. `Config/Skies` ortam ışığını kısarsanız tapınak kararır.
- **Yansıma:** `Deniz/Yansima` suyun altında ters duran sade modeldir; yarı saydam su katmanlarının (`Su1`, `Su2`) arkasından görünür. Su MeshPart'larının kutusu bilerek 900 stud derindir (saydam çizim sırası: yer efektleri suyun altında kalmasın).
- **Çarpışma:** sadece `Carpisma` (görünmez disk zemin ve 48 duvar). Dekorun hepsi çarpışmasız.
- **Canlı efektler:** `Config/MapEffects` ve istemcide `MapEffectsController` (su kayması, su halkaları, sınır parıltısı, köz, düşük detay).
- `Figur` klasörü uzak plan figürü ve onun sudaki yansımasıdır (`YansimaFigur`), birlikte silinebilir.
- **Yeniden kurmak:** `art/haritalar/crimson-tide/` (`CrimsonTide.glb`, dokular, `kurulum.luau`). Dokular `parlat.js` ile Studio'daki görünüme göre parlatıldı; figürün yansımasını `yansima_ayir.js` ayırdı (ikisi de bir kez çalıştırıldı, yeniden gerekmez).
- **Durum (2026-12-31):** mesh ve dokular Roblox'a henüz yüklenmedi. `kurulum.luau` `TEXTURES`, `Config/Skies` `GOK_*` ve `Config/UiImages` `ODA_TIDE` yer tutucudur; `CrimsonTide.rbxm` yüklemeden sonra kaydedilip `build.project.json`'a eklenecek. O zamana kadar oyun bu haritada düz yer tutucu arenayı kurar.

## EndlessKeep_Lighting.rbxm

Eski yöntem (2026-12-11): `Lighting` altındaki 6 nesne. Artık `default.project.json` aynı ayarları Rojo ile veriyor; bu dosya sadece Rojo kullanmayanlar için duruyor. İçindeki Sky Kişi 3'ün hesabındaki eski ID'leri taşır.

- Sky ID'leri oyunun sahibinin (Efe) hesabında: Ft 77714173722504, Bk 137036711561903, Lf 110484877325577, Rt 111632483530469, Up 111722738669913, Dn 99248380515116. PNG'ler: `art/sky/`. `Config/Skies` bu ID'leri kullanır.
