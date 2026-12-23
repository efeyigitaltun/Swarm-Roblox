# Lobi, envanter ve Soul ekranları (tasarım)

Kişi 3'ün lobi menüsü, envanter ve Soul çağırma tasarımı. Oyunda koddan kurulur (`Util/DesignKit`, `SoulScreenView`, `EquipmentView`, `LobbyMenu`); asset ID'leri `Config/UiImages`.

Kaynak: Figma, https://www.figma.com/design/h7SoKqoXk8JZ526mZNbpX5 (Lobi v7, Envanter v8, Soul ekranı v3 sayfaları)

## ekranlar/

| Dosya | Ne |
| --- | --- |
| `lobi-pc.jpg`, `lobi-pc-parti-kapali.jpg`, `lobi-telefon.jpg` | Lobi menüsü ve açılıp kapanan parti paneli |
| `envanter-pc.jpg`, `envanter-telefon.jpg` | Ekipman: solda liste, ortada karakter ve 6 yuva, sağda ayrıntı |
| `soul-pc.jpg`, `soul-telefon.jpg` | Soul çağırma: solda karakter, sağda oranlar, sağ altta 6 shard |
| `soul-kopya-pc.jpg` | Sahip olunan Soul tekrar çıkınca: shard kazanma ve Yükselt |

Ortadaki karakter yer tutucudur; oyunda oyuncunun kendi Roblox karakteri olacak. Ekranlardaki sayılar (altın, bilet, shard, "20 Destansı shard") örnektir.

## parcalar/

Yazısız, şeffaf PNG'ler. `envanter/`, `soul/` ve `soul-efekt/` boyutları tasarımdaki (1920x1080) ölçünün 2 katıdır.

- `lobi/`: lobi menüsü (v7) ve parti paneli
- `envanter/`: envanter panelleri, kartlar, butonlar, ikonlar
- `soul/`: oran satırları, yuvalar, zincir, shard'lar, sekmeler, butonlar
- `soul-efekt/`: çağırma çemberi, parlama, ışın, kıvılcım

Soul ikonları `art/ruhlar/` klasöründedir. En uzun kenarı 1024'ü geçen paneller Roblox'a yüklenirken küçültülür.

## Koda göre açık konular

- Tasarımda altınla çağırma yok; oyunda `RollGoldButton` (500 altın) hâlâ var.
- 2. ve 3. Soul yuvası tasarımda bu ekrandan altınla açılıyor; oyunda Pasif Ağaç'tan açılıyor.
- Shard'lar nadirliğe göre birikiyor, ama bütün Soul'lar tek Tier olduğu için henüz harcanamıyor. Tier'ları ve `ShardCostPerTier` değerlerini Kişi 2 belirleyecek.
- Ekipmanı takılı bırakıp görünüşünü gizleyen göz düğmesi yeni bir özelliktir; ekip onayı gerekir.
