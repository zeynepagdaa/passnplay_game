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

## Veritabanı Mimarisi (`seed.db` ve `user.db`)

Uygulama çevrimdışı çalışır ve iki ayrı SQLite veritabanı kullanır:

* **`assets/db/seed.db` (salt okunur):** Yerleşik kelime paketleri ve kelime çiftleri (`word_packs`, `word_pairs`) APK içine gömülü olarak gelir.
* **`user.db` (okuma/yazma):** Oyuncu istatistikleri, özel paketler, kelime düzenleme/gizleme kayıtları ve uygulama ayarları uygulama cihazda ilk açıldığında Flutter tarafında otomatik oluşturulur.

### Projeyi Sadece Derlemek / Çalıştırmak İçin

`assets/db/seed.db` dosyası repoya dahildir; bu nedenle PostgreSQL, pgAdmin veya Python araçlarını kurmanız **gerekmez**:

```bash
flutter pub get
flutter run          # veya: flutter build apk --debug
```

*(Not: `.gitignore` içinde `*.db` kuralı varsa `!assets/db/seed.db` istisnasının bulunduğundan emin olun.)*

---

### Geliştiriciler İçin: `seed.db` Dosyasını Yeniden Üretmek

`tools/` altındaki dosyalar yalnızca dahili kelime havuzu veya şema güncellendiğinde kullanılır (`tools/user.sql` PostgreSQL'de çalıştırılmaz; yalnızca tasarım referansıdır).

**Gereksinimler:**
* PostgreSQL (`casus_kim` veritabanı, `UTF8` kodlama)
* Python 3 ve `psycopg2-binary` (`pip install psycopg2-binary`)

**Adımlar (proje kök dizininde):**

1. **Şemayı uygulayın (`tools/seed.sql`):**
   İlk kurulumda veya şema yenilenirken `word_packs` / `word_pairs` tabloları zaten varsa önce temizlemeniz gerekir (`DROP TABLE` verileri sileceği için yayından sonra kalıcı değişikliklerde `ALTER TABLE` kullanın):

   ```powershell
   psql -U postgres -h 127.0.0.1 -p 5432 -d casus_kim -v ON_ERROR_STOP=1 -f tools\seed.sql
   ```

2. **Kelime havuzundan SQL üretin (`tools/generate_seed_sql.py`):**
   Betik `lib/engine/builtin_word_pairs.dart` dosyasındaki bölüm başlıklarını 8 genel etikete (`doga`, `esya`, `genel`, `insan`, `kultur`, `teknoloji`, `yemek`, `yer`) eşleyip Türkçe normalizasyon (`main_norm`) uygulayarak `tools/seed_data.sql` dosyasını üretir.

   ```powershell
   python tools/generate_seed_sql.py
   ```

3. **Üretilen UTF-8 veriyi PostgreSQL'e yükleyin (`tools/seed_data.sql`):**
   Windows (PowerShell):

   ```powershell
   $env:PGCLIENTENCODING = "UTF8"
   psql -U postgres -h 127.0.0.1 -p 5432 -d casus_kim -v ON_ERROR_STOP=1 -f tools\seed_data.sql
   ```

   macOS / Linux / Git Bash:

   ```bash
   PGCLIENTENCODING=UTF8 psql -U postgres -h 127.0.0.1 -p 5432 -d casus_kim -v ON_ERROR_STOP=1 -f tools/seed_data.sql
   ```

4. **PostgreSQL'den SQLite `seed.db` dosyasını dışa aktarın:**

   ```powershell
   python tools/pg_to_sqlite.py --dsn "postgresql://postgres@127.0.0.1:5432/casus_kim" --schema public --out assets/db/seed.db --user-version 1
   ```

   * Parola gerektiren kurulumlarda `DATABASE_URL` ortam değişkenini veya `postgresql://postgres:SIFRE@127.0.0.1:5432/casus_kim` biçimini kullanın (şifreyi `.sql` dosyalarına veya repoya yazmayın).
   * `seed.db` her güncellendiğinde `--user-version` değerini ve `lib/data/seed_database.dart` içindeki `SeedDatabase.version` sabitini birlikte artırın.

5. **Çıktıyı hızlıca doğrulayın:**

   ```powershell
   @'
   import sqlite3, sys
   sys.stdout.reconfigure(encoding="utf-8")
   c = sqlite3.connect("assets/db/seed.db")
   print("user_version:", c.execute("PRAGMA user_version").fetchone()[0])
   print("word_packs:", c.execute("SELECT COUNT(*) FROM word_packs").fetchone()[0])
   print("word_pairs:", c.execute("SELECT COUNT(*) FROM word_pairs").fetchone()[0])
   print("tags:", c.execute("SELECT tag, COUNT(*) FROM word_pairs GROUP BY tag ORDER BY tag").fetchall())
   '@ | python -
   ```

   Mevcut `builtin_default` ("Genel") paketi 1.020 kelime çifti ve 8 etiket içerir (`doga: 150`, `esya: 210`, `genel: 130`, `insan: 120`, `kultur: 90`, `teknoloji: 40`, `yemek: 190`, `yer: 90`).

### Sık Karşılaşılan Sorunlar

* **`ERROR: character with byte sequence 0x9e in encoding "WIN1254" has no equivalent in encoding "UTF8"`**
  `tools/seed_data.sql` UTF-8 olarak üretilir; Türkçe Windows'ta `psql` varsayılan olarak istemci kodlamasını `WIN1254` kabul ettiği için `Ş` gibi karakterlerde bu hata oluşur (`BEGIN; ... COMMIT;` ve `-v ON_ERROR_STOP=1` nedeniyle işlem geri alınır). `psql` komutundan önce `$env:PGCLIENTENCODING = "UTF8"` ayarlayın. Kalıcı çözüm olarak `tools/seed_data.sql` (veya `tools/generate_seed_sql.py` çıktısının) en üstüne `SET client_encoding = 'UTF8';` ekleyebilirsiniz.
* **`psql` komutu tanınmıyor (Windows taşınabilir kurulum):**
  PostgreSQL `PATH` içinde değilse `psql` yerine doğrudan kurulum yolunu yazın (ör. `C:\pgsql\bin\psql.exe`).
* **`ERROR: relation "word_packs" already exists`:**
  `tools/seed.sql` tabloları yeniden oluşturmadan önce silmez; deneme kurulumunu sıfırlamak için önce `psql ... -c "DROP TABLE IF EXISTS word_pairs, word_packs;"` çalıştırın.
* **`seed.db` GitHub'a gitmiyor:**
  `.gitignore` dosyasındaki `*.db` kuralının altına `!assets/db/seed.db` satırını ekleyin.
