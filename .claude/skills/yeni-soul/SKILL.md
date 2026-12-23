---
name: yeni-soul
description: Swarm'a gacha'dan çıkan yeni bir Soul (karakter ruhu) ekler: Config verisi, nadirlik, Tier bonusları, shard maliyeti ve gerekirse aktif yetenek. Kullanıcı "yeni Soul ekle", "karakter ekle", "gacha'ya şunu koy" dediğinde kullan.
---

# Yeni Soul ekleme

Önce CLAUDE.md'deki mimari kuralları, IP kuralını ve isimlendirmeyi oku.

## IP kontrolü (önce bu)

Soul özgün bir karakter olmalı. Var olan bir anime karakterinin adı, saç/kıyafet kombinasyonu, imza silahı veya imza hareketi istenirse dur ve kullanıcıya özgün bir alternatif öner. Görünen ad, model ve ikon ayrı alanlarda kalmalı ki karakter gerekirse ID'si değişmeden yeniden giydirilebilsin.

## Gerekenleri netleştir

- Görünen ad, kısa tema (ör. "karga ninjası, hız odaklı")
- ID: `soul_<snake_case>`. `src/shared/Config/Souls/` altında yoksa kullan. ID yayınlandıktan sonra değişmez.
- Nadirlik: `Common | Rare | Epic | Legendary | Mythic` (`Types.Rarity`)
- Tier başına stat bonusları (stat adları `Types.Stats` alanlarıyla aynı) ve Tier başına shard maliyeti
- Aktif yetenek var mı (yoksa sadece stat bonusu)

## Adımlar

1. **Config**: `src/shared/Config/Souls/_Template.luau` dosyasını `src/shared/Config/Souls/<id>.luau` olarak kopyala. `Id` dosya adıyla aynı. `Tiers` ve `ShardCostPerTier` aynı uzunlukta. Bonuslar eklenir (0.05 = %5); stat tavanlarını (ör. DamageReduction %50) aşacak değer koyma.
2. **Pasif, Q ve ulti**: sürekli stat veren pasif sadece `Tiers` ile verilir. Diğerleri için Config'te `Passive = { ... }` (sayılar), `Skill` (Q; Rare ve üstü) ve `Ultimate` (R; Epic ve üstü) ver, `src/server/Souls/_Template.luau`'yu `src/server/Souls/<id>.luau` olarak kopyala: `Behaviors.soul({ Id, <pasif kancaları>, Skill, Ultimate })`. Pasif kancaları (`Passive`, `Tick`, `DamageDealt`, `BlocksHit`, `OnHurt`, `OnKill` ...) `src/server/Core/Behaviors.luau`'da açıklanır. Tam örnek: `soul_crow_ninja`. Davranış sunucuda çalışır, sayıları Config'ten okur, hasarı `ctx.DealDamage` ile verir, oyuncu başına durumu `ctx.GetSoulState(owner)`'a yazar, Instance yaratmaz. Aynı modül antrenman alanında da çalışır.
3. **Gacha tablosu**: Soul'u nadirliğinin havuzuna ekle (GachaService'in nadirlik tablosu Config'te). Olasılık yüzdeleri toplamı %100 kalmalı; oranları değiştirmen gerekiyorsa kullanıcıya sor, çünkü bunlar oyuncuya gösterilen yasal olasılıklar.
4. **Profil**: Soul'lar profilde ID ile tutulur (`Souls[id] = { Tier }`). Yeni alan gerekmiyorsa şemaya dokunma. Gerekiyorsa `veri-semasi` skill'ini izle.
5. **Lokalizasyon**: `DisplayNameKey` = `Soul.<PascalAd>.Name`, `DescriptionKey` = `Soul.<PascalAd>.Desc`. Açıklama metinleri `Soul.<PascalAd>.Desc.Passive` ve (varsa) `.Desc.Skill`, `.Desc.Ultimate` anahtarlarıyla iki dilde eklenir; oyuncu bunları Soul kartında okur. Bekleme süresini metne yazma, kart onu Config'ten gösterir. Sayılar Config ile aynı olmalı.
6. **Kontrol**: `stylua src`, `selene src`, `rojo build -o Swarm.rbxl` temiz.

## Bitirirken

Dosyaları, nadirliği, Tier tablosunu ve Kişi 3'ten beklenen model/ikonu listele. Gacha oranı değiştiyse bunu ayrıca belirt.
