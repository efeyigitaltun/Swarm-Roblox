# Ödül kodları

Oyuncu lobide **Günlük > Kodlar** sekmesinden kod girer. Her kod hesap başına bir kez çalışır. Kodlar oyunu yeniden yayınlamadan eklenir.

**Kodları bu depoya yazmayın:** depo herkese açık, kod paylaşılmadan görülür.

## Kod ekleme

1. Creator Hub'da oyunu açın, **Configs** sayfasına girin (Studio'da File > Open Configs).
2. `PromoCodes` adlı, türü **JSON** olan kaydı açın; yoksa oluşturun.
3. Kodu ekleyin ve **Publish now** deyin. Yaklaşık 1 dakikada bütün sunuculara ulaşır.

```json
{
  "ORNEKKOD": { "RollTickets": 2, "EndsAt": "2027-01-14" },
  "IKINCIKOD": { "Gold": 500, "Chests": { "chest_rare": 1 }, "StartsAt": "2027-01-15", "EndsAt": "2027-01-29" }
}
```

| Alan | Anlamı |
| --- | --- |
| kod adı | BÜYÜK harf ve rakam, en fazla 20 karakter, Türkçe harf yok. Oyuncu küçük harfle de yazabilir |
| `RollTickets`, `Gold`, `Chests` | ödül; en az biri. Üst sınır: 5 bilet, 5.000 altın, toplam 3 sandık (`Config/Community` `MaxCodeReward`) |
| `StartsAt`, `EndsAt` | isteğe bağlı, `YYYY-AA-GG`, UTC. `EndsAt` günü dahildir. `StartsAt` gelmeden kod "geçerli değil" der |

- Hatalı yazılan kod çalışmaz; nedeni sunucu konsoluna ve test panelindeki hata kaydına düşer.
- Kodu erken kapatmak için satırını silip yayınlayın. Aynı kod yeniden eklenirse kullananlar bir daha alamaz.

## Ne sıklıkta

Biletler mağazada satıldığı için kodlar seyrek olmalı. Başlangıç önerisi: iki haftada bir, 2 biletlik, iki hafta geçerli bir kod; büyük güncellemede 3–5 bilet.

## Topluluk ödülü

Roblox grubuna (Hidora Games) üye olana hesap başına bir kez verilir: `Config/Community` `GroupReward`.

## Roblox kuralları

- Oyun içinde "Discord" ya da başka bir site adı / adresi yazılmaz. Discord bağlantısı sadece oyunun sayfasındaki **Social Links** alanına konur.
- Roblox, gruba katılma ödülünün küçük tutulmasını öneriyor. Beğeni ya da favori karşılığı ödül için açık bir kural bulamadık; güvenli tarafta kalıp vermeyin.
