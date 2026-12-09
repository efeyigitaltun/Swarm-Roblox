---
name: yeni-mob
description: Swarm'a yeni bir mob veya boss tipi ekler (Humanoid'siz veri modeli, Config, dalga tablosu, istemci modeli). Kullanıcı "yeni mob ekle", "düşman ekle", "boss ekle" dediğinde kullan.
---

# Yeni mob ekleme

Önce CLAUDE.md'deki mimari kuralları ve mobil performans bütçesini oku.

## Temel kural

Mob sunucuda bir tablodur (`Types.Mob`), Instance değildir. Humanoid, BodyMover, mob başına script veya mob başına RemoteEvent yok. İstemci `MobRenderer` modeli havuzdan çizer. Bosslar Humanoid kullanabilir ama yine de hasar ve can sunucuda hesaplanır.

## Gerekenleri netleştir

- ID: normal mob için `mob_<snake_case>`, boss için `boss_<snake_case>`. `src/shared/Config/Mobs/` altında yoksa kullan.
- MaxHealth, MoveSpeed (stud/sn), ContactDamage, HitboxRadius (stud), XpDrop, GoldDrop, IsBoss
- Hangi haritada, hangi dalgalarda çıkacağı
- Özel davranış var mı (atılma, menzilli saldırı, bölünme). Yoksa varsayılan "en yakın oyuncuyu kovala" kullanılır.

## Adımlar

1. **Config**: `src/shared/Config/Mobs/_Template.luau` dosyasını `src/shared/Config/Mobs/<id>.luau` olarak kopyala. `Id` dosya adıyla aynı. Can ve hasar taban değerdir; oyuncu sayısı ve zorluk çarpanları ayrı Config'ten uygulanır, burada çarpma.
2. **Özel davranış** (varsa): `src/server/Mobs/<id>.luau` modülü. SwarmService'in 15 Hz tick'inden çağrılır; döngüde tablo yaratma, yakın hedefi uzamsal ızgaradan bul, tüm oyuncu/mob listesini tarama.
3. **Dalga tablosu**: mob'u ilgili haritanın spawn/dalga Config'ine ekle. Toplam canlı mob sınırını (varsayılan 150) aşacak dalga yazma.
4. **Model sözleşmesi** (Kişi 3 için): model adı = `ModelName`, kökte `Root` Part, en fazla 6 parça, 1 doku, PointLight yok. Model `assets/` içinde yoksa geçici küp kullanılır; Kişi 3'e not düş.
5. **Boss ise**: can barı UI'ı, ara boss / main boss sırası ve chest düşürme (ara boss 2, main boss 3) Config'te.
6. **Kontrol**: `stylua src`, `selene src`, `rojo build -o Swarm.rbxl` temiz. Studio MCP bağlıysa Play'de spawn edip konsolu kontrol et; 150 mobla sunucu tick'i 5 ms altında kalmalı.

## Bitirirken

Dosyaları, değerleri, hangi dalgaya eklendiğini ve Kişi 3'ten beklenen modeli listele.
