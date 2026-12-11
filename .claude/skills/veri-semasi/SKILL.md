---
name: veri-semasi
description: Oyuncu profil şemasını veya DataStore kullanımını değiştirir; SchemaVersion artırma, migration yazma ve test. Kullanıcı profile yeni alan eklemek, alan değiştirmek/silmek, kayıt formatını değiştirmek veya yeni bir DataStore/OrderedDataStore kullanmak istediğinde kullan.
---

# Veri şeması / DataStore değişikliği

Kayıt sistemi sonradan değiştirmesi en pahalı şeydir; yanlış bir migration oyuncu verisini kalıcı bozar. Bu adımları atlamadan izle.

Dosyalar: `src/server/Data/Schema.luau` (tip + `Default()` + `SCHEMA_VERSION`), `src/server/Data/Migrations.luau` (sürüm adımları). Profil sadece `DataService` üzerinden okunur ve yazılır.

## Önce düşün

- Bu veri gerçekten kalıcı mı olmalı? Run içi veri profile girmez.
- Sadece ID ve sayı tut. Görünen ad, model, Instance, `Vector3`, `CFrame`, fonksiyon kayda girmez.
- Türetilebilen veriyi kaydetme (item statları `Seed`'den üretilir).
- Boyut: liste sınırsız büyüyebiliyor mu? Büyüyorsa üst sınır koy ve 5.000 item'lı profilin 4 MB altında kaldığını hesapla.

## Adımlar

1. **Schema.luau**: `Profile` tipine alanı ekle/değiştir, `Default()`'u güncelle, `SCHEMA_VERSION`'ı **1 artır**.
2. **Migrations.luau**: `Migrations[<eski sürüm>] = function(profile) ... end` ekle. Bu fonksiyon eski sürümdeki bir profili yeni sürüme taşır:
   - yeni alan için varsayılan değer ata;
   - yeniden adlandırmada eski alanı yeni alana kopyala, sonra eskiyi `nil` yap;
   - silmede önceki sürümlerde alanın kullanımdan kalktığından emin ol.
   Eski migration adımlarını **asla** silme veya değiştirme. Migration idempotent olmalı (iki kez çalışsa da bozmamalı).
3. **Kullanım**: alanı okuyan/yazan kodu `DataService` üzerinden güncelle. Başka servis DataStore'a doğrudan erişmez.
4. **Para ile ilgiliyse**: satın alma kaydı `ProcessedPurchases[PurchaseId] = true` ile idempotent kalmalı; profil kaydedilmeden `PurchaseGranted` dönülmez.
5. **Yeni DataStore / OrderedDataStore** (ör. liderlik tablosu): adını sürümlü koy (`Leaderboard_Endless_v1`), istek bütçesine (`DataStoreService:GetRequestBudgetForRequestType`) dikkat et, çağrıları `pcall` + geri çekilmeli yeniden deneme ile sar.
6. **Test**: `Migrations` fonksiyonu test için `migrate(profil, adımlar, hedefSürüm)` alır; sahte adımlarla zinciri `execute_luau`'da deneyebilirsin. Studio'da DataService varsayılan olarak mock DataStore kullanır. Gerçek kayıtla denemek için (API Services açık, Test place, Workspace `SwarmUseRealData = true`) eski sürümde bir profil oluştur, yeni kodla yükle, alanların doğru taşındığını `execute_luau` veya konsolla kontrol et. Hem yeni hesap hem eski hesap senaryosunu dene.
7. **Kontrol**: `stylua src`, `selene src`, `rojo build -o Swarm.rbxl` temiz.

## Bitirirken

Kullanıcıya eski ve yeni `SCHEMA_VERSION`'ı, eklenen migration'ı ve test ettiğin senaryoları yaz. PR açıklamasına "Şema değişikliği: vX -> vY" satırını ekle.
