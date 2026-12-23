# Casus Kim?

Casus Kim?, Flutter ile geliştirilmiş dijital bir kutu oyunudur.
Oyuncular tek telefonu elden ele geçirerek oynar; internet bağlantısı gerekmez.

## Özellikler

- En az 3 oyuncu ile oynanır.
- Casus oranı en fazla %30 olur.
- Oyunda Ana, Siyah ve Beyaz kartlar vardır.
- Dahili havuz 1.020 kelime çifti ve 8 genel etiket içerir.
- Tek kütüphanede kelime eklenir, düzenlenir, silinir.
- Türkçe karakter normalizasyonu desteklenir.
- Eski özel paketler ilk açılışta kütüphaneye aktarılır.
- Kart dağıtımında yeni kelime çifti çekilebilir.
- Eşit oylarda otomatik yeniden oylama yapılır.
- Beyaz kart sahibi son şans tahmini yapar.
- Her 10 tur sonunda skor özeti gösterilir.
- Tur sonunda oyuncular eklenir veya çıkarılır.
- Tur kelimeleri için yerel şikayet kaydı tutulur.

## Mimari ve Teknoloji

- **Durum yönetimi:** `Provider` ve `GameProvider` kullanılır.
- **Kalıcı kayıt (hibrit):** Yerleşik kelime havuzu salt okunur `assets/db/seed.db` içinde, özel kelimeler ile düzenleme/gizleme fark kayıtları `user.db` içinde (SQLite) tutulur. Aktif oyun anlık görüntüsü, kayıtlı gruplar, istatistikler ve şikayetler `SharedPreferences` üzerinde JSON olarak saklanır (SQLite açılamazsa kelime kütüphanesi de bu yedek yola düşer).
- **Otomatik kayıt:** Her faz geçişinde diske yazılır.
- **Arka plan kaydı:** Uygulama kapanırken durum kaydedilir.
- **Devam akışı:** `ResumeGate` yarım oyunu açılışta sorar.
- **Kelime yapısı:** `WordLibrary` yerleşik havuz üzerine sadece farkları saklar.
- **Çevrimdışı fontlar:** Tam Türkçe karakter destekli statik `Nunito` ve `Outfit` (`Regular`, `SemiBold`, `Bold`) gömülüdür. `Bungee` kaldırılmış, `ş/Ş/ğ/İ` glifleri eksik olduğu için `Fredoka` yerine `Nunito` kullanılmıştır.
- **Ağ bağımsızlığı:** `google_fonts` paketi kaldırılmıştır.

## Güvenlik ve Kararlılık

- Kart dağıtımında arka plana geçince kart gizlenir.
- Android'de sadece dağıtımda `FLAG_SECURE` açılır; ekran görüntüsünü ve önizlemeyi kısıtlar.
- Google bulut yedeği ve cihazdan cihaza veri aktarımı kapatılmıştır (`allowBackup="false"`, `fullBackupContent="false"` ve `android/app/src/main/res/xml/data_extraction_rules.xml`); gizli roller ve yerel veritabanı yedeklere gitmez.
- Release derlemesinde R8 kod ve kaynak küçültme (`isMinifyEnabled`, `isShrinkResources`) ile `android/app/proguard-rules.pro` etkindir.
- `PopScope` yanlışlıkla geri basınca çıkış onayı ister.
- Oylamada geri tuşu önce seçmen listesine döner.
- Çekmece açıkken geri tuşu çekmeceyi kapatır.
- Global hata yakalayıcı beklenmeyen hataları kaydeder.
- Özel hata ekranı release modda bilgi verir.

## Android Yapılandırması

- **Paket adı (`applicationId` / `namespace`):** `com.zeynepagda.casuskim`
- **Java / Kotlin hedefi:** `17`
- **NDK sürümü:** `28.2.13676358`
- **Release imzalama:** `android/key.properties` ve keystore dosyası güvenlik nedeniyle repoda tutulmaz; release derlemesi için yerelde sağlanmalıdır.

## Kurulum ve Test

Projeyi çalıştırmak ve test etmek için şu komutları kullanın:

```bash
flutter pub get
flutter analyze
flutter test
flutter test test/data
python tools/test_generate_seed.py
flutter run
```

Release APK almak için (çıktı: `build/app/outputs/flutter-apk/app-release.apk`):

```bash
flutter build apk --release
```

`android/` altındaki `MainActivity.kt`, Gradle veya manifest/XML ayarları ile font dosyaları değiştiğinde projeyi temizleyip baştan derleyin:

```bash
flutter clean
flutter pub get
flutter build apk --release
```

## Test Kapsamı

- `game_engine_test.dart`: Oyun kurallarını ve turları doğrular.
- `word_library_test.dart`: Çift doğrulama ve delta kaydını doğrular.
- `game_provider_test.dart`: Disk kaydı, geri yükleme ve kütüphane göçünü doğrular. *(Test ortamında `path_provider` eklentisi tanımlı olmadığından loglarda `MissingPluginException` görülmesi ve testlerin `SharedPreferences` yedek yolundan çalışması beklenen bir durumdur.)*
- `security_and_pop_test.dart`: Gizlilik, `FLAG_SECURE` ve geri tuşunu doğrular.
- `test/data/word_repo_test.dart` (ve `test/data/` altındaki diğer testler): SQLite kelime deposu katmanını doğrular.
- `tools/test_generate_seed.py`: Seed üretimi ile Dart kelime listesinin tutarlılığını kontrol eder.

## Veritabanı Mimarisi (`seed.db` ve `user.db`)

Uygulama çevrimdışı çalışır ve iki ayrı SQLite veritabanı kullanır:

- **`assets/db/seed.db` (salt okunur):** Yerleşik kelime paketleri ve kelime çiftleri (`word_packs`, `word_pairs`) APK içine gömülü olarak gelir.
- **`user.db` (okuma/yazma):** Özel kelimeler ve kelime düzenleme/gizleme kayıtları için uygulama cihazda ilk açıldığında Flutter tarafında otomatik oluşturulur. Aktif oyun durumu, gruplar, istatistikler ve şikayetler şu an `SharedPreferences` üzerinde tutulur (`tools/user.sql` daha geniş şema tasarım referansıdır).

### Projeyi Sadece Derlemek / Çalıştırmak İçin

`assets/db/seed.db` dosyası repoya dahildir; bu nedenle PostgreSQL, pgAdmin veya Python araçlarını kurmanız **gerekmez**:

```bash
flutter pub get
flutter run          # veya: flutter build apk --debug
```

*(Not: `.gitignore` içinde `*.db` kuralı varsa `!assets/db/seed.db` istisnasının bulunduğundan emin olun.)*

### Geliştiriciler İçin: `seed.db` Dosyasını Yeniden Üretmek

`tools/` altındaki dosyalar yalnızca dahili kelime havuzu veya şema güncellendiğinde kullanılır (`tools/user.sql` PostgreSQL'de çalıştırılmaz; yalnızca tasarım referansıdır).

**Gereksinimler:**
- PostgreSQL (`casus_kim` veritabanı, `UTF8` kodlama)
- Python 3 ve `psycopg2-binary` (`pip install psycopg2-binary`)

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
   python tools/pg_to_sqlite.py --dsn "postgresql://postgres@127.0.0.1:5432/casus_kim" --schema public --out assets/db/seed.db --user-version 2
   ```

   - Parola gerektiren kurulumlarda `DATABASE_URL` ortam değişkenini veya `postgresql://postgres:SIFRE@127.0.0.1:5432/casus_kim` biçimini kullanın (şifreyi `.sql` dosyalarına veya repoya yazmayın).
   - `seed.db` her güncellendiğinde `--user-version` değerini ve `lib/data/seed_database.dart` içindeki `SeedDatabase.version` sabitini birlikte artırın.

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

- **`ERROR: character with byte sequence 0x9e in encoding "WIN1254" has no equivalent in encoding "UTF8"`**
  `tools/seed_data.sql` UTF-8 olarak üretilir; Türkçe Windows'ta `psql` varsayılan olarak istemci kodlamasını `WIN1254` kabul ettiği için `Ş` gibi karakterlerde bu hata oluşur (`BEGIN; ... COMMIT;` ve `-v ON_ERROR_STOP=1` nedeniyle işlem geri alınır). `psql` komutundan önce `$env:PGCLIENTENCODING = "UTF8"` ayarlayın. Kalıcı çözüm olarak `tools/seed_data.sql` (veya `tools/generate_seed_sql.py` çıktısının) en üstüne `SET client_encoding = 'UTF8';` ekleyebilirsiniz.
- **`psql` komutu tanınmıyor (Windows taşınabilir kurulum):**
  PostgreSQL `PATH` içinde değilse `psql` yerine doğrudan kurulum yolunu yazın (ör. `C:\pgsql\bin\psql.exe`).
- **`ERROR: relation "word_packs" already exists`:**
  `tools/seed.sql` tabloları yeniden oluşturmadan önce silmez; deneme kurulumunu sıfırlamak için önce `psql ... -c "DROP TABLE IF EXISTS word_pairs, word_packs;"` çalıştırın.
- **`seed.db` GitHub'a gitmiyor:**
  `.gitignore` dosyasındaki `*.db` kuralının altına `!assets/db/seed.db` satırını ekleyin.
- **Paket adı değişikliğinden sonra verilerin sıfır görünmesi:**
  `applicationId` değeri `com.example.casus_oyunu` yerine `com.zeynepagda.casuskim` olarak güncellendiği için Android yeni sürümü ayrı bir uygulama olarak kurar; eski veriler otomatik taşınmaz.
