# art/

Kaynak görseller (Kişi 3). Bu klasör Rojo ağacında **değil**: PNG'ler oyuna Roblox'a yüklenip asset ID ile girer.

## kartlar/seri-A2/

Seviye atlama kartı çerçevesi, Seri A2 (tam renk), 5 nadirlik: `common`, `rare`, `epic`, `legendary`, `mythic`.

- Kaynak: Figma, Seri A2 (https://www.figma.com/design/Hp7ZbbqxBm0lwhvNYjms3A?node-id=30-261)
- Boyut: 942x1390. Roblox yüklerken en uzun kenarı 1024'e küçültür.
- Yazı tipi: oyunda Gotham (Figma'da Montserrat Black). Üst bant kart adı, alt kutu açıklama, ortada silah ikonu.
- Durum: taslak, test geri bildirimi için.

## silahlar/

Kart ortasındaki silah ikonları. Dosya adı = içerik ID'si (`weapon_kunai.png`). Boyut 512x512, şeffaf arka plan, yazı yok (2026-12-11'de boş çerçevelerle birlikte yenilendi; eski 1200x875 sürüm git geçmişinde).

- 2026-12-16: 20 silahın hepsinin ikonu var (Efe). Kaynaklar beyaz zeminli 2048 px JPG'ydi; zemin silindi, içerik ortalanıp karenin ~%94'üne sığdırıldı. Önceki üçlü kunai görseli yerine `weapon_kunai` tek kunai, `weapon_kunai_storm` üç kunai.
- 2026-12-20: `weapon_quincy_arrow`, `weapon_echo_arrow`, `weapon_lava_staff`, `weapon_eruption` (Efe). Kaynaklar siyah zeminliydi, zemin silindi; iki evrim ikonu kareye otursun diye 14 derece döndürüldü.
- 2026-12-28: PR 229'daki 6 silah ve evrimleri, 12 ikon (Efe): `grand_shears`, `blood_shears`, `cain_abel`, `sin_virtue`, `hornet`, `raiko`, `spear_of_heaven`, `last_chance`, `longinus`, `divine_rupture`, `enuma`, `elish`. Siyah zeminli üçünün zemini silindi; `weapon_elish` ışını kaynakta kenarda kesikti, ucu yumuşatıldı. Blood Shears'ın ilk görseli kan yüzünden Roblox'tan ihlal aldı; kansız sürüm `weapon_blood_shears_v2.png`, ilk yüklenen ID kullanılmaz.

## pasifler/

Kart ortasındaki pasif ikonları, 21 pasifin hepsi (Efe, 2026-12-16; Swift Feet 2026-12-17'de oyundan çıkarıldı, 20 kaldı). Dosya adı = içerik ID'si (`passive_damage.png`). Boyut 512x512, şeffaf arka plan; silahlarla aynı şekilde beyaz zeminli JPG kaynaklardan üretildi. ID'ler `Config/CardImages` `PassiveIcons`'ta.

## magaza/

Mağaza kartlarındaki ürün ve Game Pass ikonları (Efe, 2026-12-20). Dosya adı = `Config/Shop` `Key` (`tickets_1.png`, `vip.png`). Boyut 512x512, şeffaf arka plan, yazı yok.

- Kaynaklar siyah zeminli 2720x1530 JPG'ydi: zemin silindi (saydamlık parlaklıktan, koyu gövdeler opak), içerik ortalanıp karenin ~%93'üne sığdırıldı.
- 8 ikon var: `tickets_1`, `tickets_10`, `revive_stone`, `soul_slot_4`, `soul_slot_5`, `vip`, `soul_slots`, `auto_roll`. `chest_mythic` ikonu yok.
- Hidora Games grubuna yüklü; ID'ler `Config/Shop` `IconAssetId` alanlarında.

## ruhlar/

Soul ikonları, 36 Soul'un hepsi (Efe, 2026-12-23). Dosya adı = Soul ID'si (`soul_crow_ninja.png`). Boyut 512x512, şeffaf arka plan, yazı yok.

- Kaynaklar siyah zeminli 2048x2048 JPG'ydi: zemin silindi (parlama yarı saydam, yüz ve saç opak), içerik ortalanıp karenin ~%96'sına sığdırıldı.
- Hidora Games grubuna yüklenir; ID'ler `Config/Souls/<id>` `IconAssetId` alanına yazılır.

## yetenekler/

Soul'ların Q ve ulti ikonları (Efe, 2026-12-26). Dosya adı = Soul ID'si + `_skill` (Q) ya da `_ultimate`. Boyut 512x512, şeffaf arka plan, yazı yok; oyunda koyu zemin üstünde çizilir.

- 33 ikon, bütün Q ve ultiler. İkonu olmayan yeni bir yetenek oyunda genel simgeyle görünür.
- Hidora Games grubuna yüklü; ID'ler `Config/Souls/<id>` `Skill` / `Ultimate` `IconAssetId` alanında.

## ui/shard/

Soul shard ikonları, nadirlik başına bir tane (Efe, 2026-12-26): `soul_crystal_<nadirlik>.png`. ID'ler `Config/UiImages` `ui_soul_shard_<nadirlik>` kayıtlarında.

## esyalar/

Ekipman ikonları (Efe, 2026-12-24). Dosya adı = item ID'si (`item_head_fox_mask.png`). Boyut 512x512, şeffaf arka plan, yazı yok.

- Kaynaklar siyah zeminli JPG'ydi: zemin silindi (parlama yarı saydam, gövde opak), içerik ortalanıp karenin ~%95'ine sığdırıldı.
- Hidora Games grubuna yüklenir; ID'ler `Config/Items/<id>` `IconAssetId` alanına yazılır.

## ui/pencereler/

Lobi pencereleri, pasif ağaç, sandıklar ve run ekranının parçaları (39 PNG; dosya adı = `Config/UiImages` anahtarı). Tasarım: Figma sayfa 22-26. Hidora Games grubuna yüklenir, ID `UiImages`'a yazılır.

## ui/ekran/, ui/run/, ui/kart/

Çerçevesiz ekranların parçaları (Kişi 3, 2026-12-24; dosya adı = `Config/UiImages` anahtarı). Hidora Games grubuna yüklenir, ID `UiImages`'a yazılır.

- `ekran/`: lobi ekranları. sandıklar (`ui_chest_<nadirlik>_a/_b`: 2x2 kare, sırası `client/Util/ChestArt`), sandık açılış sahneleri (`ui_chest_common_window`, `ui_chest_rare_katana`, `ui_chest_epic_*`, `ui_chest_legendary_*`, `ui_chest_fx`, `ui_chest_stands`; kod `client/Util/ChestScene` ve `ChestLegendary`), Mitik sandığın eski görseli (`ui_chest3d_mythic_*`; diğer `ui_chest3d_*` dosyaları artık kullanılmıyor), pasif ağaç altıgenleri (`ui_node_*`), harita görselleri (`ui_room_*`), simgeler (`ui_g_*` beyazdır, rengini kod verir).
- `run/`: savaş ekranı, boss yüzleri, zorluk yüzleri, ışınlar.
- `kart/`: seviye kartının alevli arkası ve rengini kodun verdiği ön yüzü.

## ui/lobi-envanter-soul/

Lobi menüsü, envanter ve Soul çağırma ekranlarının tasarımı ve kesilmiş parçaları (Kişi 3, 2026-12-23). Henüz oyunda değil; ayrıntı klasördeki `README.md`'de.

## Doku sınırı

Ekip kararı 1024x1024 (UI hariç); sürü moblarında 512x512 ve altı. CLAUDE.md bütçe tablosu bununla aynı.

## kartlar/seri-A2-alt1/

UpgradeCard A2 · Alt1 Kompakt (açıklamalı). Şimdilik seçilen kart düzeni: çerçeve, ikon, nadirlik adı, stat değişimi ve kısa açıklama tek görselde.

- 6 nadirlik: `kart_A2_alt1_<nadirlik>.png` (`common`, `uncommon`, `rare`, `epic`, `legendary`, `mythic`), 528x756, şeffaf, kenarlarda 24 px gölge payı. `kart_A2_alt1_onizleme.png` altısı yan yana. Yeşil `uncommon` (Sıra Dışı) 2026-12-17'de eklendi.
- Açıklama en fazla 3 satır (~70 karakter).
- Sayı stili (eski değerin görünümü, ondalık "0,8" yazımı) henüz kesinleşmedi.
- Bunlar **bitmiş kart taslağı**dır (içinde kunai ve Türkçe yazı var), oyunda çerçeve olarak kullanılmaz: her kartta kunai görünür ve yazılar oyunun metinleriyle üst üste biner. Oyun için `seri-A2-bos/` kullanılır.

## kartlar/seri-A2-bos/

Oyunda kullanılacak **boş kart çerçeveleri**: yazı ve silah resmi yok, nadirlik adı, kart adı, ikon ve açıklamayı oyun kendisi çizer.

- 6 nadirlik: `frame_<nadirlik>.png` (`common`, `uncommon`, `rare`, `epic`, `legendary`, `mythic`), 528x756, şeffaf, kenarlarda gölge payı. `onizleme.png` altısı yan yana. Yeşil `frame_uncommon.png` 2026-12-17'de eklendi (mavi çerçeveden, parlaklığı eşit tutularak).
- Silah ikonu ayrı: `art/silahlar/weapon_kunai.png` (512x512).
- **Efe yükleyecek**: ekibin oyununun sahibi hesabıyla Roblox'a yükleyip ID'leri `src/shared/Config/CardImages.luau`'da `Frames` (nadirliğe göre) ve `WeaponIcons.weapon_kunai` alanlarına yazar. Şu anki ID'ler Alt1 taslaklarına ait ve değişmeli.

## haritalar/

`crimson-tide/`: Kızıl Gelgit haritasının kaynağı (Osman'ın `Arena_V6.blend`'inden, 2026-12-31). `CrimsonTide.glb` 3D Importer ile içe aktarılır, `KG_*.png` dokuları yüklenir, `kurulum.luau` modeli kurar; sonra `maps/CrimsonTide.rbxm` olarak kaydedilir. `KG_Gok_*.png` gökyüzü yüzleridir (`Config/Skies`). Oda ekranının görseli `ui/ekran/ui_room_tide.png`.

## sky/

Arena gökyüzü, v4 (Kişi 3). 6 yüz, her biri 1024x1024: `Sky_Bk`, `Sky_Dn`, `Sky_Ft`, `Sky_Lf`, `Sky_Rt`, `Sky_Up`. `Preview_CubeCross.png` küp açılımı önizlemesi.

- Oyundaki `Lighting.Sky` bu yüzleri kullanır; ID'ler `maps/README.md`'de, ayarların tamamı `maps/EndlessKeep_Lighting.rbxm`'de.
- Şimdilik Kişi 3'ün hesabına yüklü; ekibin oyununun sahibi yeniden yüklerse Sky'daki ID'ler değişir.

## ses/

Sandık açılış sahnelerinin sesleri (Kişi 3, 2026-12-25). Hidora Games grubuna yüklenir, ID `Config/Sounds` `ChestScene*` kayıtlarına yazılır.

## silah-modelleri/

Silah mermisi ve efekt modellerinin kaynakları (.glb, Osman). Rojo ağacında değil: Studio'da 3D Importer ile içe aktarılır, `kurulum.luau` komut satırında çalıştırılır (ad, boyut, pivot, nitelikler), sonra `assets/Projectiles` ve `assets/Effects` altına `.rbxm` olarak kaydedilir. `Elde/` içindeki silahı oyun henüz çizmez.

`PetalBlade.glb`, PetalWindPlus sahnesinin bir yaprak kümesidir. `Lightning.glb` (burgulu çift yıldırım), `ArcSlash.glb` (savrulan kesik) ve `StormCloud.glb` (mat bulut) sonradan yeniden çizildi, `MoonSlash.glb` sahnedekinin kalın ve kırmızı hâlidir. `LightningRing.glb` ve `LightningSparks.glb`, yıldırımın çarptığı yerdeki halka ve kıvılcımlardır (sahnede yoktu, sonradan eklendi). `QuincyDraw.glb` ve `EchoDraw.glb`, atıştan önce oyuncunun yanında şarj olan oklardır (mermi modellerinin izsiz hâli). `BlossomBlade.glb`, PetalTideLite yaprak selinin tek halkasıdır; istemci iç içe katmanlarla çizer (`ORBIT_TIDES`). `TsunamiWave.glb` ve katmanları (`TsunamiRoll`, `TsunamiFoam`, `TsunamiSpray`, `TsunamiWake`), `AquaWave.glb` ve aynı katmanları (`Aqua*`), `DesertDust.glb` (kum halkası) ve `BloodNova.glb` (gövdede patlayan kan) sonradan çizildi; katmanları `client/Util/EffectLayers` oynatır. `SunAxe.glb` ve `PrideAxe.glb` atılırken fırlayan baltalardır (Osman'ın modelleri).

`TwinBullet` / `TwinBulletRed` (Cain & Abel, sağ sarı / sol kırmızı), `VirtueBullet` / `SinBullet` (Sin & Virtue, daha küçük), `TwinFlash*` (namlu parlaması) `TwinHit*` (çarpma), `HornetStinger`, `HornetHit`, `PoisonMark` (zehirli düşmanın altı), `RaikoRocket` (altın roket, mat), `RaikoBlast`, `Longinus` / `DivineRupture` (giden mızrak, burgu ışığı içinde), `LonginusBack` / `RuptureBack` (dönen mızrak, ucu önde, ışığı arkasında), `RuptureSlash`, `SpearBurst*`, `SpearRing*`, `EnumaWeapon` / `ElishWeapon` (oyuncunun yanındaki silah, mat; geri tepmesi `client/Util/RecoilWeapon`), `Heaven*` / `Chance*` (`client/Util/ChainSpear`), `LonginusHeld` / `RuptureHeld` (`client/Util/HeldSpear`), `Shear*` / `Blood*` makas parçaları ve `Bleed` (hareketi `client/Util/ShearCut`), `EnumaThrust`, `ElishThrust`, `ElishBeam`, `ElishTrail` (340 stud, gerçek boyunda), `*Muzzle` ve `EnumaHit` / `ElishHit` kodla çizildi. `QuincyArrow` ve `EchoArrow` arkasındaki ışık izini de içerir (LightTrail, EchoTrail). `DesertStorm` = SandTornado + DesertGust. `LightningArc`, `LightningContact`, `BloodSpark` ve `IceImpact` Osman'ın .blend sahnelerinden (StormPlay, CrimsonV3, IcePlay) çıkarıldı. Efektlerin büyüme, dönme ve sönme değerleri aynı sahnelerdeki animasyonlardandır: `src/client/Util/EffectMotion.luau`.

Oyundaki `.rbxm`'ler bu kaynaklardan üretildi, mesh'leri Hidora Games grubuna yüklü. Bir modeli yenilerken 3D Importer ayarları:

- **Creator:** Hidora Games. Varsayılan "Me"dir ve ön ayar bunu değiştirmez; her satırda elle seçin. "Upload to Roblox" kapalıyken de mesh yüklenir, denemede bile önce sahibi seçin.
- **World Forward:** Back, **World Up:** Top, **Scale Unit:** Stud, **Scale Factor:** 1. (Varsayılan yönle model 180 derece dönük gelir, `kurulum.luau` bunu yakalamaz.)
- **Renk:** .glb'deki köşe renkleri (COLOR_0) lineerdir, Importer çevirmez ve model koyu görünür. Yüklenecek kopyada her R, G, B değerini sRGB'ye çevirin: `c <= 0.0031308` ise `12.92*c`, değilse `1.055*c^(1/2.4) - 0.055`. Alfa aynı kalır, buradaki kaynak dosya değişmez.
