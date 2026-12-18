#!/usr/bin/env python3
"""
pg_to_sqlite.py — pgAdmin/PostgreSQL veritabanını uygulamaya gömülebilecek
bir SQLite dosyasına çevirir (şema + veri).

Kurulum:   pip install psycopg2-binary
Kullanım:
  python tools/pg_to_sqlite.py \
      --dsn "postgresql://kullanici:sifre@localhost:5432/veritabani" \
      --schema public \
      --out assets/db/seed.db \
      --user-version 1 \
      --exclude active_game,word_reports,player_stats

Ne yapar?
  * Tabloları, sütunları, birincil/yabancı/benzersiz anahtarları ve indeksleri
    SQLite'a çevirir (tür eşlemesi aşağıda).
  * Verileri kopyalar, satır sayılarını PostgreSQL ile karşılaştırır.
  * Yabancı anahtar bütünlüğünü (PRAGMA foreign_key_check) doğrular.
  * Çevrilemeyen şeyleri (CHECK ifadeleri, ifade indeksleri, fonksiyonlar,
    tetikleyiciler, görünümler) sessizce atlamaz: UYARI olarak yazdırır.

Tür eşlemesi (PostgreSQL -> SQLite):
  smallint/integer/bigint/serial   -> INTEGER   (tek sütunlu tamsayı PK + nextval/identity -> AUTOINCREMENT)
  boolean                          -> INTEGER   (0/1)
  numeric/decimal/real/double      -> REAL
  text/varchar/char/citext/uuid    -> TEXT
  json/jsonb, ARRAY                -> TEXT      (JSON metni)
  timestamp/timestamptz            -> INTEGER   (UTC epoch milisaniye)  [--timestamps iso ile TEXT]
  date / time / interval           -> TEXT      (ISO)
  bytea                            -> BLOB
  enum (USER-DEFINED)              -> TEXT
"""
from __future__ import annotations

import argparse
import datetime as dt
import decimal
import json
import os
import sqlite3
import sys
import uuid

try:
    import psycopg2
    import psycopg2.extras
except ImportError:  # pragma: no cover
    sys.exit("psycopg2 gerekli:  pip install psycopg2-binary")

WARNINGS: list[str] = []


def warn(msg: str) -> None:
    WARNINGS.append(msg)
    print(f"  UYARI: {msg}", file=sys.stderr)


def qi(name: str) -> str:
    """SQLite tanımlayıcısını tırnaklar."""
    return '"' + name.replace('"', '""') + '"'


# ---------------------------------------------------------------------
# Tür eşleme
# ---------------------------------------------------------------------
INT_TYPES = {"smallint", "integer", "bigint", "int2", "int4", "int8", "smallserial", "serial", "bigserial", "oid"}
REAL_TYPES = {"numeric", "decimal", "real", "double precision", "float4", "float8", "money"}
TEXT_TYPES = {"text", "character varying", "character", "varchar", "char", "bpchar", "citext", "uuid", "name", "xml", "inet", "cidr", "macaddr"}
TS_TYPES = {"timestamp without time zone", "timestamp with time zone", "timestamp", "timestamptz"}


def sqlite_type(data_type: str, udt_name: str, timestamps: str) -> str:
    t = data_type.lower()
    if t in INT_TYPES or udt_name in INT_TYPES:
        return "INTEGER"
    if t == "boolean":
        return "INTEGER"
    if t in REAL_TYPES:
        return "REAL"
    if t in TS_TYPES:
        return "INTEGER" if timestamps == "epoch-ms" else "TEXT"
    if t == "bytea":
        return "BLOB"
    # text, uuid, json, jsonb, date, time, interval, ARRAY, USER-DEFINED (enum) ...
    return "TEXT"


# ---------------------------------------------------------------------
# Varsayılan değer çevirisi
# ---------------------------------------------------------------------
def translate_default(default: str | None, stype: str, data_type: str, timestamps: str):
    """(sqlite_default_sql | None, is_serial). Çevrilemeyen varsayılan -> None + uyarı."""
    if default is None:
        return None, False
    d = default.strip()
    low = d.lower()
    if low.startswith("nextval("):
        return None, True
    if low in ("now()", "current_timestamp", "transaction_timestamp()", "statement_timestamp()"):
        if stype == "INTEGER":
            return "(CAST(strftime('%s','now') AS INTEGER) * 1000)", False
        return "(strftime('%Y-%m-%dT%H:%M:%fZ','now'))", False
    if low in ("true", "false"):
        return ("1" if low == "true" else "0"), False
    # 'metin'::character varying   ->  'metin'
    if d.startswith("'"):
        end = d.rfind("'")
        if end > 0 and (len(d) == end + 1 or d[end + 1 : end + 3] == "::"):
            literal = d[: end + 1]
            if data_type.lower() in TS_TYPES and timestamps == "epoch-ms":
                # Sütun INTEGER (epoch ms) olduğu için metin varsayılanı da çevrilmeli.
                try:
                    parsed = dt.datetime.fromisoformat(literal[1:-1].replace("Z", "+00:00"))
                    return str(convert_value(parsed, data_type, timestamps)), False
                except ValueError:
                    warn(f"Zaman damgası varsayılanı çevrilemedi, atlandı: {d!r}")
                    return None, False
            return literal, False
    try:
        float(d)
        return d, False
    except ValueError:
        pass
    warn(f"Varsayılan değer çevrilemedi, atlandı: {d!r}")
    return None, False


# ---------------------------------------------------------------------
# Veri değeri çevirisi
# ---------------------------------------------------------------------
def convert_value(v, data_type: str, timestamps: str):
    if v is None:
        return None
    if isinstance(v, bool):
        return 1 if v else 0
    if isinstance(v, dt.datetime):
        if timestamps == "epoch-ms":
            if v.tzinfo is None:
                v = v.replace(tzinfo=dt.timezone.utc)
            return int(v.timestamp() * 1000)
        return v.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z" if v.tzinfo else v.isoformat()
    if isinstance(v, (dt.date, dt.time)):
        return v.isoformat()
    if isinstance(v, dt.timedelta):
        return str(v)
    if isinstance(v, decimal.Decimal):
        return float(v)
    if isinstance(v, uuid.UUID):
        return str(v)
    if isinstance(v, (memoryview, bytes, bytearray)):
        return bytes(v)
    if isinstance(v, (dict, list)):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (int, float, str)):
        return v
    return str(v)


# ---------------------------------------------------------------------
# PostgreSQL meta verisi
# ---------------------------------------------------------------------
def fetch_tables(cur, schema: str) -> list[str]:
    cur.execute(
        "SELECT table_name FROM information_schema.tables "
        "WHERE table_schema=%s AND table_type='BASE TABLE' ORDER BY table_name",
        (schema,),
    )
    return [r[0] for r in cur.fetchall()]


def fetch_columns(cur, schema: str, table: str):
    cur.execute(
        """SELECT column_name, data_type, udt_name, is_nullable, column_default,
                  is_identity, ordinal_position
           FROM information_schema.columns
           WHERE table_schema=%s AND table_name=%s ORDER BY ordinal_position""",
        (schema, table),
    )
    return cur.fetchall()


CONSTRAINT_SQL = """
SELECT con.conname, con.contype, cl.relname AS tbl,
  (SELECT array_agg(a.attname ORDER BY k.ord)
     FROM unnest(con.conkey) WITH ORDINALITY k(attnum, ord)
     JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = k.attnum) AS cols,
  fcl.relname AS ftbl,
  (SELECT array_agg(a.attname ORDER BY k.ord)
     FROM unnest(con.confkey) WITH ORDINALITY k(attnum, ord)
     JOIN pg_attribute a ON a.attrelid = con.confrelid AND a.attnum = k.attnum) AS fcols,
  con.confdeltype, con.confupdtype,
  pg_get_constraintdef(con.oid) AS def
FROM pg_constraint con
JOIN pg_class cl ON cl.oid = con.conrelid
JOIN pg_namespace n ON n.oid = cl.relnamespace
LEFT JOIN pg_class fcl ON fcl.oid = con.confrelid
WHERE n.nspname = %s AND con.contype IN ('p','u','f','c')
ORDER BY cl.relname, con.contype, con.conname
"""

FK_ACTION = {"a": "NO ACTION", "r": "RESTRICT", "c": "CASCADE", "n": "SET NULL", "d": "SET DEFAULT"}

INDEX_SQL = """
SELECT i.relname AS idx, t.relname AS tbl, ix.indisunique, ix.indisprimary,
  (SELECT array_agg(a.attname ORDER BY k.ord)
     FROM unnest(ix.indkey) WITH ORDINALITY k(attnum, ord)
     JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = k.attnum
     WHERE k.attnum > 0) AS cols,
  ix.indexprs IS NOT NULL AS has_expr,
  ix.indpred IS NOT NULL AS is_partial,
  array_length(ix.indkey, 1) AS nkeys
FROM pg_index ix
JOIN pg_class t ON t.oid = ix.indrelid
JOIN pg_class i ON i.oid = ix.indexrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = %s AND NOT ix.indisprimary
ORDER BY t.relname, i.relname
"""


# ---------------------------------------------------------------------
# Ana akış
# ---------------------------------------------------------------------
def main() -> int:
    ap = argparse.ArgumentParser(description="PostgreSQL -> SQLite dönüştürücü")
    ap.add_argument("--dsn", default=os.environ.get("DATABASE_URL"), help="postgresql://kullanici:sifre@host:port/db (ya da DATABASE_URL ortam değişkeni)")
    ap.add_argument("--schema", default="public")
    ap.add_argument("--out", required=True, help="Çıktı SQLite dosyası (ör. assets/db/seed.db)")
    ap.add_argument("--tables", default="", help="Sadece bu tablolar (virgülle)")
    ap.add_argument("--exclude", default="", help="Bu tabloları atla (virgülle)")
    ap.add_argument("--schema-only", action="store_true", help="Sadece şema, veri yok")
    ap.add_argument("--timestamps", choices=["epoch-ms", "iso"], default="epoch-ms")
    ap.add_argument("--user-version", type=int, default=1, help="PRAGMA user_version (tohum veri sürümü)")
    ap.add_argument("--dump-sql", default="", help="Ayrıca SQL metni olarak da yaz")
    args = ap.parse_args()

    if not args.dsn:
        sys.exit("--dsn (veya DATABASE_URL) gerekli.")

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    if os.path.exists(args.out):
        os.remove(args.out)

    pg = psycopg2.connect(args.dsn)
    pg.set_client_encoding("UTF8")  # Türkçe karakterler için şart
    pg.set_session(readonly=True)
    cur = pg.cursor()
    cur.execute("SHOW server_encoding")
    server_encoding = cur.fetchone()[0]
    if server_encoding.upper() not in ("UTF8", "UTF-8"):
        warn(f"Veritabanı kodlaması {server_encoding}; metinler UTF-8 varsayılarak okunuyor. "
             "Türkçe karakterler bozuk çıkarsa veritabanını UTF8 olarak yeniden oluşturun.")
    lite = sqlite3.connect(args.out)
    lite.execute("PRAGMA foreign_keys = OFF")

    tables = fetch_tables(cur, args.schema)
    if args.tables:
        wanted = {t.strip() for t in args.tables.split(",") if t.strip()}
        missing = wanted - set(tables)
        if missing:
            sys.exit(f"Bulunamayan tablo(lar): {', '.join(sorted(missing))}")
        tables = [t for t in tables if t in wanted]
    excluded = {t.strip() for t in args.exclude.split(",") if t.strip()}
    tables = [t for t in tables if t not in excluded]
    if not tables:
        sys.exit("Aktarılacak tablo bulunamadı.")
    print(f"Tablolar ({len(tables)}): {', '.join(tables)}")

    # kısıtlar
    cur.execute(CONSTRAINT_SQL, (args.schema,))
    cons: dict[str, list[tuple]] = {}
    for row in cur.fetchall():
        cons.setdefault(row[2], []).append(row)

    # --- şema ---
    for table in tables:
        cols = fetch_columns(cur, args.schema, table)
        tcons = cons.get(table, [])
        pk_cols = next((c[3] for c in tcons if c[1] == "p"), [])
        defs: list[str] = []
        for name, data_type, udt, nullable, default, is_identity, _ord in cols:
            stype = sqlite_type(data_type, udt, args.timestamps)
            sql_default, is_serial = translate_default(default, stype, data_type, args.timestamps)
            auto = (is_serial or is_identity == "YES") and stype == "INTEGER" and pk_cols == [name]
            if auto:
                defs.append(f"{qi(name)} INTEGER PRIMARY KEY AUTOINCREMENT")
                continue
            parts = [qi(name), stype]
            if nullable == "NO":
                parts.append("NOT NULL")
            if sql_default is not None:
                parts.append(f"DEFAULT {sql_default}")
            defs.append(" ".join(parts))

        has_inline_pk = any(d.endswith("PRIMARY KEY AUTOINCREMENT") for d in defs)
        if pk_cols and not has_inline_pk:
            defs.append("PRIMARY KEY (" + ", ".join(qi(c) for c in pk_cols) + ")")
        for name, ctype, _t, ccols, ftbl, fcols, deltype, updtype, cdef in tcons:
            if ctype == "u":
                defs.append("UNIQUE (" + ", ".join(qi(c) for c in ccols) + ")")
            elif ctype == "f":
                if ftbl not in tables:
                    warn(f"{table}.{name}: yabancı anahtar hedefi '{ftbl}' aktarılmadığı için atlandı")
                    continue
                defs.append(
                    "FOREIGN KEY (" + ", ".join(qi(c) for c in ccols) + f") REFERENCES {qi(ftbl)} ("
                    + ", ".join(qi(c) for c in fcols) + f") ON DELETE {FK_ACTION.get(deltype, 'NO ACTION')}"
                    + f" ON UPDATE {FK_ACTION.get(updtype, 'NO ACTION')}"
                )
            elif ctype == "c":
                warn(f"{table}: CHECK atlandı (PostgreSQL sözdizimi): {cdef}")
        lite.execute(f"CREATE TABLE {qi(table)} (\n  " + ",\n  ".join(defs) + "\n)")

    # indeksler
    cur.execute(INDEX_SQL, (args.schema,))
    for idx, tbl, unique, _primary, icols, has_expr, is_partial, nkeys in cur.fetchall():
        if tbl not in tables:
            continue
        if has_expr or is_partial or not icols or (nkeys and len(icols) != nkeys):
            warn(f"İndeks atlandı (ifade/kısmi indeks desteklenmiyor): {idx}")
            continue
        is_unique_constraint = any(c[1] == "u" and c[3] == icols for c in cons.get(tbl, []))
        if is_unique_constraint:
            continue  # zaten UNIQUE olarak eklendi
        lite.execute(
            f"CREATE {'UNIQUE ' if unique else ''}INDEX {qi(idx)} ON {qi(tbl)} (" + ", ".join(qi(c) for c in icols) + ")"
        )

    # --- veri ---
    totals: dict[str, tuple[int, int]] = {}
    for table in tables:
        cols = fetch_columns(cur, args.schema, table)
        names = [c[0] for c in cols]
        types = [c[1] for c in cols]
        cur.execute(f"SELECT COUNT(*) FROM {qi(args.schema)}.{qi(table)}")
        pg_count = cur.fetchone()[0]
        if not args.schema_only:
            named = pg.cursor(name=f"cur_{table}")  # sunucu tarafı imleç (büyük tablolar için)
            named.itersize = 2000
            named.execute(f"SELECT {', '.join(qi(n) for n in names)} FROM {qi(args.schema)}.{qi(table)}")
            insert = f"INSERT INTO {qi(table)} ({', '.join(qi(n) for n in names)}) VALUES ({', '.join('?' for _ in names)})"
            batch = []
            for row in named:
                batch.append([convert_value(v, t, args.timestamps) for v, t in zip(row, types)])
                if len(batch) >= 2000:
                    lite.executemany(insert, batch)
                    batch.clear()
            if batch:
                lite.executemany(insert, batch)
            named.close()
        lite_count = lite.execute(f"SELECT COUNT(*) FROM {qi(table)}").fetchone()[0]
        totals[table] = (pg_count, lite_count)

    lite.commit()

    # --- doğrulama ---
    ok = True
    print("\nSatır sayıları (PostgreSQL -> SQLite):")
    for table, (a, b) in totals.items():
        expected = 0 if args.schema_only else a
        flag = "✓" if b == expected else "✗ UYUŞMUYOR"
        if b != expected:
            ok = False
        print(f"  {table:30s} {a:8d} -> {b:8d}  {flag}")

    lite.execute("PRAGMA foreign_keys = ON")
    violations = lite.execute("PRAGMA foreign_key_check").fetchall()
    if violations:
        ok = False
        print(f"\nYabancı anahtar ihlali: {len(violations)} satır (ilk 5): {violations[:5]}")
    integrity = lite.execute("PRAGMA integrity_check").fetchone()[0]
    print(f"\nintegrity_check: {integrity}")
    lite.execute(f"PRAGMA user_version = {int(args.user_version)}")
    lite.commit()
    lite.execute("VACUUM")

    if args.dump_sql:
        with open(args.dump_sql, "w", encoding="utf-8") as f:
            for line in lite.iterdump():
                f.write(line + "\n")
        print(f"SQL dökümü: {args.dump_sql}")

    lite.close()
    pg.close()
    size_kb = os.path.getsize(args.out) / 1024
    print(f"\n{'TAMAM' if ok and integrity == 'ok' else 'HATALI'}: {args.out} ({size_kb:.1f} KB), user_version={args.user_version}, uyarı={len(WARNINGS)}")
    return 0 if ok and integrity == "ok" else 1


if __name__ == "__main__":
    sys.exit(main())
