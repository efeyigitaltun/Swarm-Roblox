# Swarm

Roblox co-op anime swarm survivor. Kurallar ve klasör yapısı: [CLAUDE.md](CLAUDE.md).

## Kurulum (bir kez)

1. [Rokit](https://github.com/rojo-rbx/rokit) kur, sonra bu klasörde: `rokit install`
2. `wally install`
3. Roblox Studio'ya Rojo eklentisini kur: `rojo plugin install`
4. Studio'da boş bir **Baseplate** place aç, burada `rojo serve`, sonra Rojo eklentisinden **Connect**.

Connect'ten sonra her şey repodan gelir, kimseden dosya istemeye gerek yok: kod, UI ekranları (`assets/UI`), Endless Keep haritası (`maps/`) ve ışık/gökyüzü (`default.project.json` içindeki `Lighting`). Baseplate'in kendi zemini haritayla çakışırsa silin. Studio'suz tek dosya isterseniz: `rojo build -o Swarm.rbxl`, sonra dosyayı Studio'da açın.

## Görseller ve asset ID'leri

Görsellerin PNG'si repoda (`art/`), ama oyun onları Roblox'a yüklenmiş **asset ID** ile gösterir. Bir ID'yi yükleyen hesap sahiplenir; başka hesabın oyununda izin verilmemişse görsel **boş** görünür. Bu yüzden görseller **oyunun sahibinin hesabından** yüklenir (şimdilik Efe; ekip grubu kurulunca grup adına).

| Ne | ID'lerin yazıldığı yer | Kimin hesabında |
| --- | --- | --- |
| Kart çerçeveleri ve silah ikonu | `src/shared/Config/CardImages.luau` | Efe |
| Gökyüzü (6 yüz) | `default.project.json` > `Lighting.Sky` | Efe |
| Haritadaki shoji deseni (213 Decal) | `maps/EndlessKeep.rbxm` içinde | Kişi 3 (değişmeli) |

Yeni görsel eklerken: PNG'yi `art/` altına koyun, oyunun sahibi yüklesin, ID'yi yukarıdaki yere yazın.

## Günlük

- `stylua src` ve `selene src` temiz olmadan PR açmayın.
- Her iş ayrı dal + PR, main'e doğrudan push yok.
