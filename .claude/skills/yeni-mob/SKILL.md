---
name: yeni-mob
description: Swarm'a yeni bir mob veya boss tipi ekler (Humanoid'siz veri modeli, Config, dalga tablosu, istemci modeli). Kullanıcı "yeni mob ekle", "düşman ekle", "boss ekle" dediğinde kullan.
---

# Yeni mob ekleme

Önce CLAUDE.md'deki mimari kuralları ve mobil performans bütçesini oku.

## Temel kural

Mob sunucuda bir tablodur (`Types.Mob`), Instance değildir. Humanoid, BodyMover, mob başına script veya mob başına RemoteEvent yok. İstemci `MobRenderer` modeli havuzdan çizer. Bosslar Humanoid kullanabilir ama yine de hasar ve can sunucuda hesaplanır.

## Gerekenleri netleştir

- ID: normal mob için `mob_<snake_case>` (`Config/Mobs/`), boss için `boss_<snake_case>` (`Config/Bosses/`).
- Mob: MaxHealth, MoveSpeed (stud/sn), ContactDamage, HitboxRadius (stud), XpDrop, GoldDrop
- Boss: ayrıca Kind (`MidBoss` / `MainBoss`), ChestDrops, Attacks (Id, Cooldown, Damage, Range, Telegraph) ve Phases
- Hangi haritada, hangi dalgalarda çıkacağı
- Özel davranış var mı (atılma, menzilli saldırı, bölünme). Yoksa varsayılan "en yakın oyuncuyu kovala" kullanılır.

## Adımlar

1. **Config**: `src/shared/Config/Mobs/_Template.luau` dosyasını `src/shared/Config/Mobs/<id>.luau` olarak kopyala. `Id` dosya adıyla aynı. Can ve hasar taban değerdir; oyuncu sayısı ve zorluk çarpanları ayrı Config'ten uygulanır, burada çarpma.
2. **Özel davranış** (varsa): `src/server/Mobs/_Template.luau`'yu `src/server/Mobs/<id>.luau` olarak kopyala, `Behaviors.mob({ Id, Tick })`. Tam örnek: `mob_dasher`. `Tick(mob, state, config, ctx, dt)` 15 Hz'de çağrılır: konumu `mob.Position`'a yaz, mob başına kalıcı veriyi `state`'e koy, döngüde tablo yaratma. Davranışın sayıları Config'teki `Params` tablosuna (`config.Params.DashInterval` gibi), koda değil. Davranış dosyası yoksa mob düz kovalar.
3. **Dalga tablosu**: mob'u ilgili haritanın `src/shared/Config/Waves/waves_<harita>.luau` dosyasında bir dalganın `Mobs` listesine `{ MobId, Weight }` olarak ekle (şablon: `Waves/_Template.luau`). Aynı anda aktif dalgaların `MaxAlive` toplamı `Config/Swarm.luau`'daki `MaxMobs`'u (150) aşmasın.
4. **Model sözleşmesi** (Kişi 3 için): model adı = `ModelName`, kökte `Root` Part, en fazla 6 parça, 1 doku, PointLight yok. Model `assets/` içinde yoksa geçici küp kullanılır; Kişi 3'e not düş.
5. **Boss ise**: Config'i `src/shared/Config/Bosses/_Template.luau`'dan, davranışı `src/server/Bosses/_Template.luau`'dan kopyala (örnek: `boss_stone_golem`). Config'teki her `Attacks[i].Id` için davranışta `Attacks.<id> = function(boss, attack, target, ctx, source)` yaz; hasarı `ctx.DamagePlayer` ile ver. `Phases` `HealthPercent`'e göre azalan sırada, ilki 1. Telegraph beklemesini ve faz geçişini motor yapar. Chest: ara boss 2, main boss 3.
6. **Kontrol**: `stylua src`, `selene src`, `rojo build -o Swarm.rbxl` temiz. Studio MCP bağlıysa Play'de spawn edip konsolu kontrol et; 150 mobla sunucu tick'i 5 ms altında kalmalı.

## Bitirirken

Dosyaları, değerleri, hangi dalgaya eklendiğini ve Kişi 3'ten beklenen modeli listele.
