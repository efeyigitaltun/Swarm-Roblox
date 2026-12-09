---
name: yeni-silah
description: Swarm'a yeni bir silah ekler (Config verisi + sunucu davranış modülü + evrim bağlantısı). Kullanıcı "yeni silah ekle", "şu silahı yaz", "weapon ekle" dediğinde kullan.
---

# Yeni silah ekleme

Önce CLAUDE.md'deki mimari kuralları ve isimlendirmeyi oku. Motor koduna (SwarmService, hasar API'si) dokunma; silah sadece kendi iki dosyasıyla eklenir.

## Gerekenleri netleştir

Kullanıcıdan şunları al, eksik olanlar için makul varsayılan koy ve sonunda listele:
- Görünen ad ve kısa davranış tarifi (ör. "en yakın moba 3 kunai fırlatır")
- ID: `weapon_<snake_case>` (ör. `weapon_kunai`). `src/shared/Config/Weapons/` altında aynı ID yoksa kullan.
- Maksimum seviye ve seviye başına Damage / Cooldown / Projectiles / Range
- Evrim: hangi pasif kartla (`EvolvesWith`) ve hangi silaha (`EvolvesInto`) evrilir, varsa
- Model adı (Kişi 3'ün `assets/` içindeki modeli; yoksa geçici ad yaz ve not düş)

## Adımlar

1. **Config**: `src/shared/Config/Weapons/_Template.luau` dosyasını `src/shared/Config/Weapons/<id>.luau` olarak kopyala. `Id` dosya adıyla birebir aynı olmalı. Tüm sayılar buraya; `Levels` dizisinin uzunluğu `MaxLevel` ile aynı.
2. **Davranış**: `src/server/Weapons/_Template.luau` dosyasını `src/server/Weapons/<id>.luau` olarak kopyala, `WEAPON_ID`'yi değiştir. `Tick` içinde:
   - sayıları `self:GetLevelData()`'dan oku, koda sabit sayı yazma;
   - hedefi uzamsal ızgaradan bul, tüm mobları tarama;
   - hasarı sunucu hasar API'si ile ver (F1-6); istemciden hasar değeri alma;
   - mermi için Instance yaratma, havuzdan al;
   - döngüde tablo yaratma.
3. **Evrim**: `EvolvesInto` verdiysen o silahın Config ve davranış dosyası da var olmalı. `EvolvesWith`'teki pasif kart `src/shared/Config/Passives/` altında var olmalı.
4. **Lokalizasyon**: `DisplayNameKey` = `Weapon.<PascalAd>.Name`. Metni koda gömme.
5. **Kontrol**: `stylua src` ve `selene src` çalıştır, hata kalmasın. `rojo build -o Swarm.rbxl` hatasız olmalı.
6. **Test**: Studio MCP bağlıysa Play modunda silahı oyuncuya ver, `get_console_output` ile hata olmadığını gör.

## Bitirirken

Kullanıcıya oluşturulan dosyaları, varsayılan koyduğun değerleri ve Kişi 3'ten beklenen modeli (ad, `Handle` / `VfxAttachment` noktaları) yaz.
