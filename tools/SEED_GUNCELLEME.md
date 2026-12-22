# Seed (dahili kelime listesi) nasıl güncellenir

`assets/db/seed.db`, `lib/engine/builtin_word_pairs.dart` listesinden ÜRETİLİR.
Liste tek doğruluk kaynağıdır; `test/data/seed_db_guard_test.dart` ikisinin
ayrışmasını yakalar.

1. `lib/engine/builtin_word_pairs.dart` dosyasını düzenleyin (bölüm yorumları etiketi belirler).
2. `python tools/generate_seed_sql.py`  → `tools/seed_data.sql` (doğrulama hataları burada çıkar).
3. PostgreSQL'e yükleyin:
   `psql -d casus_seed -f tools/seed.sql` ardından `psql -d casus_seed -f tools/seed_data.sql`
4. SQLite'a çevirin ve sürümü ARTIRIN:
   `python tools/pg_to_sqlite.py --dsn "..." --out assets/db/seed.db --user-version N`
5. `lib/data/seed_database.dart` içindeki `SeedDatabase.version` değerini N yapın.
6. `flutter test` — `seed_db_guard_test` sürüm/liste/aile dostu kontrolleri yapar.

## Kimlikler
Çift kimlikleri artık SIRAYA DEĞİL içeriğe bağlıdır:
`builtin_default:<sha1("ana_norm|siyah_norm")[:10]>`.
Listeye çift eklemek/çıkarmak/sıralamayı değiştirmek diğer çiftlerin kimliğini
DEĞİŞTİRMEZ; kullanıcının gizle/düzenle kayıtları doğru çiftlerde kalır.
Bir çiftin kelimesini düzeltirseniz kimliği değişir: gizlenmişse tekrar görünür
(yanlış bir çift ASLA gizlenmez). Seed'de artık olmayan çiftlere ait kayıtlar
açılışta `WordRepository.runMaintenance()` ile temizlenir.

`legacy_id` sütunu, eski sıra numaralı kimliklerden (`builtin_default:0042`)
yeni kimliklere tek seferlik geçiş içindir. Bütün cihazlar güncellendikten
sonra bir sonraki seed sürümünde kaldırılabilir.
