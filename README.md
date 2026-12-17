# Casus Kim?

Casus Kim? çevrimdışı bir parti oyunudur.
Flutter ile geliştirilmiştir.
Oyuncular tek telefonu elden ele geçirir.
İnternet bağlantısı gerekmez.

## Özellikler

- En az 3 oyuncu ile oynanır.
- Casus oranı en fazla %30 olur.
- Oyunda Ana, Siyah ve Beyaz kartlar vardır.
- Dahili havuz 1.020  kelime çifti içerir.
- Tek kütüphanede kelime eklenir, düzenlenir, silinir.
- Türkçe karakter normalizasyonu desteklenir.
- Özel paketler ilk açılışta kütüphaneye aktarılır.
- Kart dağıtımında yeni kelime çifti çekilebilir.
- Eşit oylarda otomatik yeniden oylama yapılır.
- Beyaz kart sahibi son şans tahmini yapar.
- Her 10 tur sonunda skor özeti gösterilir.
- Tur sonunda oyuncular eklenir veya çıkarılır.
- Tur kelimeleri için yerel şikayet kaydı tutulur.

## Mimari ve Teknoloji

- **Durum yönetimi:** `Provider` ve `GameProvider` kullanılır.
- **Kalıcı kayıt:** `SharedPreferences` ile JSON verisi saklanır.
- **Otomatik kayıt:** Her faz geçişinde diske yazılır.
- **Arka plan kaydı:** Uygulama kapanırken durum kaydedilir.
- **Devam akışı:** `ResumeGate` yarım oyunu açılışta sorar.
- **Kelime yapısı:** `WordLibrary` sadece farkları saklar.
- **Çevrimdışı fontlar:** `Fredoka`, `Outfit` ve `Bungee` gömülüdür.
- **Ağ bağımsızlığı:** `google_fonts` paketi kaldırılmıştır.

## Güvenlik ve Kararlılık

- Kart dağıtımında arka plana geçince kart gizlenir.
- Android'de sadece dağıtımda `FLAG_SECURE` açılır.
- Bu bayrak ekran görüntüsünü ve önizlemeyi kısıtlar.
- `PopScope` yanlışlıkla geri basınca çıkış onayı ister.
- Oylamada geri tuşu önce seçmen listesine döner.
- Çekmece açıkken geri tuşu çekmeceyi kapatır.
- Global hata yakalayıcı beklenmeyen hataları kaydeder.
- Özel hata ekranı release modda bilgi verir.



## Kurulum ve Test

Projeyi çalıştırmak için şu komutları kullanın.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

`MainActivity.kt` değiştiği için projeyi baştan derleyin.

## Test Kapsamı

- `game_engine_test.dart`: Oyun kurallarını ve turları doğrular.
- `word_library_test.dart`: Çift doğrulama ve delta kaydını doğrular.
- `game_provider_test.dart`: Disk kaydı ve geri yüklemeyi doğrular.
- `security_and_pop_test.dart`: Gizlilik, `FLAG_SECURE` ve geri tuşunu doğrular.
