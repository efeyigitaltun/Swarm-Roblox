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
2. **Davranış**: `src/server/Weapons/_Template.luau` dosyasını `src/server/Weapons/<id>.luau` olarak kopyala ve `Id`'yi değiştir. Tam örnek: `weapon_kunai.luau`. Bekleme süresi, AttackSpeed, seviye, yükseltme ve evrimi `WeaponBase` yapar; sen sadece `Fire(weapon, ctx, level, stats)` yazarsın:
   - sayıları `level` (Config'teki o seviyenin satırı) ve `stats`'tan oku, koda denge sayısı yazma;
   - motora sadece `ctx` ile eriş: hedef `ctx.FindNearestMob` / `ctx.FindMobsInRadius`, hasar `ctx.DealDamage` (TABAN hasarı ver; Damage statı ve krit orada uygulanır, `stats.Damage` ile çarpma), mermi `ctx.SpawnProjectile`, alan efekti `ctx.SpawnEffect`. Mermi `VisualId` ve efekt `EffectId` adları `Config/Visuals.luau` listesinde olmalı (yoksa ekle, SONA ekle). Servis require etme;
   - kaynak olarak `weapon.Source` ver;
   - Instance yaratma, döngüde tablo yaratma (`FindMobsInRadius` için modül seviyesinde tek bir `out` tablosu tut);
   - ateş ettiysen `true`, hedef yoksa `false` döndür (false bekleme süresini başlatmaz).
3. **Evrim**: `EvolvesWith` ve `EvolvesInto` birlikte verilir. Evrim silahının da Config'i (`IsEvolution = true`) ve davranışı olmalı; `EvolvesWith`'teki kart `src/shared/Config/Passives/` altında olmalı. Örnek: `weapon_kunai` -> `weapon_kunai_storm`, kart `passive_swift_feet`. Config yükleyicisi eksik bağlantıda açılışta hata verir.
4. **Lokalizasyon**: `DisplayNameKey` = `Weapon.<PascalAd>.Name`, `DescriptionKey` = `Weapon.<PascalAd>.Desc`. Metinleri `src/shared/Localization/Strings.luau`'ya ekle (kart seçim ekranı oradan okur). Metni koda gömme.
5. **Kontrol**: `stylua src` ve `selene src` çalıştır, hata kalmasın. `rojo build -o Swarm.rbxl` hatasız olmalı.
6. **Test**: Studio MCP bağlıysa (`rojo serve` açık) Play başlat, konsolda `[Server] İçerik yüklendi` satırını ve `[Config]`/`[Content]` hatası olmadığını gör. Sonra `execute_luau` (Server) ile sahte bir `ctx` kurup `WeaponBase.new("<id>", oyuncu, 1)` ile birkaç saniyelik `:Tick` döngüsü çalıştır; mermi sayısını ve hasarı Config'le karşılaştır.

## Bitirirken

Kullanıcıya oluşturulan dosyaları, varsayılan koyduğun değerleri ve Kişi 3'ten beklenen modeli (ad, `Handle` / `VfxAttachment` noktaları) yaz.
