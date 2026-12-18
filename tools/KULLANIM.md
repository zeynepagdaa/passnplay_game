# PostgreSQL (pgAdmin) -> uygulamaya SQLite aktarımı

1) pip install psycopg2-binary
2) python tools/pg_to_sqlite.py --dsn "postgresql://KULLANICI:SIFRE@localhost:5432/VERITABANI" \
       --schema public --out assets/db/seed.db --user-version 1 \
       --exclude kullaniciya_ozel_tablo1,kullaniciya_ozel_tablo2
   (Şifreyi komuta yazmak yerine:  set DATABASE_URL=postgresql://...  ve --dsn'i atlayın)
3) Çıktıdaki "UYARI" satırlarını okuyun: CHECK, ifade indeksi, tetikleyici gibi çevrilemeyen şeyleri listeler.
4) pubspec.yaml:   flutter: assets: [ - assets/db/seed.db ]
5) lib/data/seed_database.dart içindeki `version` sabitini --user-version ile AYNI yapın.
6) Seed verisini her güncellediğinizde ikisini birlikte artırın.

ornek_postgres_semasi.sql: betiği denediğim örnek PostgreSQL şeması (psql -f ile yükleyip deneyebilirsiniz).
assets/db/ORNEK_seed.db: o şemadan üretilmiş örnek çıktı (uygulamaya KOYMAYIN, sadece inceleme içindir).
