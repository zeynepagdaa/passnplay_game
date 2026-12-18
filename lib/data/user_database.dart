import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// Kullanıcıya ait yazılabilir SQLite veritabanı (`user.db`).
///
/// Yerleşik `seed.db` dosyasından ayrı tutulur; uygulama veya kelime havuzu
/// güncellendiğinde kullanıcı verileri korunur.
class UserDatabase {
  UserDatabase._();

  static const String fileName = 'user.db';
  static const int schemaVersion = 1;

  static Database? _db;
  static Future<Database>? _opening;

  /// Tekil `user.db` bağlantısını açar; ilk açılışta tabloları oluşturur.
  static Future<Database> open() async {
    final existing = _db;
    if (existing != null) return existing;

    final pending = _opening;
    if (pending != null) return pending;

    final future = _init();
    _opening = future;
    try {
      final db = await future;
      _db = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  static Future<Database> _init() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    final db = sqlite3.open(file.path);

    try {
      db.execute('PRAGMA journal_mode = WAL;');
      migrate(db);
      return db;
      } catch (_) {
  db.close();
  rethrow;
      }
  }

  /// Bağlantı ayarlarını uygular ve şema sürümünü günceller.
  /// Birim testlerinde `sqlite3.openInMemory()` ile doğrudan çağrılabilir.
  static void migrate(Database db) {
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('PRAGMA busy_timeout = 5000;');

    final currentVersion = db.userVersion;
    if (currentVersion > schemaVersion) {
      throw StateError(
        'user.db şema sürümü ($currentVersion) uygulama sürümünden '
        '($schemaVersion) daha yeni.',
      );
    }

    if (currentVersion < 1) {
      db.execute('BEGIN;');
      try {
        _createSchemaV1(db);
        db.userVersion = 1;
        db.execute('COMMIT;');
      } catch (_) {
        db.execute('ROLLBACK;');
        rethrow;
      }
    }
  }

  /// Açık bağlantıyı kapatır (test ve kapanış temizliği için).
 static void close() {
  _db?.close();
  _db = null;
}

  static void _createSchemaV1(Database db) {
    db.execute('''
      CREATE TABLE IF NOT EXISTS user_word_packs (
        id          TEXT PRIMARY KEY,
        name        TEXT NOT NULL CHECK (length(trim(name)) > 0),
        description TEXT,
        created_at  INTEGER NOT NULL,
        updated_at  INTEGER NOT NULL
      );

      CREATE TABLE IF NOT EXISTS user_word_pairs (
        id          TEXT PRIMARY KEY,
        pack_id     TEXT NOT NULL REFERENCES user_word_packs(id) ON DELETE CASCADE,
        main_word   TEXT NOT NULL CHECK (length(trim(main_word)) > 0),
        spy_word    TEXT NOT NULL CHECK (length(trim(spy_word)) > 0),
        main_norm   TEXT NOT NULL CHECK (length(trim(main_norm)) > 0),
        tag         TEXT NOT NULL DEFAULT 'genel' CHECK (length(trim(tag)) > 0),
        created_at  INTEGER NOT NULL,
        updated_at  INTEGER NOT NULL,
        UNIQUE (pack_id, main_norm, tag)
      );

      -- İki ayrı DB dosyası arasında FK olmadığı için seed_pair_id / seed_pack_id
      -- mantıksal referanstır.
      CREATE TABLE IF NOT EXISTS seed_word_overrides (
        seed_pair_id TEXT PRIMARY KEY,
        seed_pack_id TEXT NOT NULL,
        action       TEXT NOT NULL CHECK (action IN ('edit', 'hide')),
        main_word    TEXT,
        spy_word     TEXT,
        main_norm    TEXT,
        tag          TEXT,
        updated_at   INTEGER NOT NULL,
        CHECK (
          (action = 'hide'
            AND main_word IS NULL
            AND spy_word  IS NULL
            AND main_norm IS NULL
            AND tag       IS NULL)
          OR
          (action = 'edit'
            AND main_word IS NOT NULL AND length(trim(main_word)) > 0
            AND spy_word  IS NOT NULL AND length(trim(spy_word))  > 0
            AND main_norm IS NOT NULL AND length(trim(main_norm)) > 0
            AND tag       IS NOT NULL AND length(trim(tag))       > 0)
        )
      );

      CREATE INDEX IF NOT EXISTS idx_seed_overrides_pack
        ON seed_word_overrides(seed_pack_id);

      CREATE TABLE IF NOT EXISTS player_groups (
        id          TEXT PRIMARY KEY,
        name        TEXT NOT NULL CHECK (length(trim(name)) > 0),
        created_at  INTEGER NOT NULL
      );

      CREATE TABLE IF NOT EXISTS player_group_members (
        group_id    TEXT NOT NULL REFERENCES player_groups(id) ON DELETE CASCADE,
        position    INTEGER NOT NULL CHECK (position >= 0),
        name        TEXT NOT NULL CHECK (length(trim(name)) > 0),
        PRIMARY KEY (group_id, position)
      );

      CREATE TABLE IF NOT EXISTS player_stats (
        name_key      TEXT PRIMARY KEY,
        display_name  TEXT NOT NULL,
        games_played  INTEGER NOT NULL DEFAULT 0,
        game_wins     INTEGER NOT NULL DEFAULT 0,
        rounds_played INTEGER NOT NULL DEFAULT 0,
        total_score   INTEGER NOT NULL DEFAULT 0
      );

      CREATE TABLE IF NOT EXISTS app_settings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );

      CREATE TABLE IF NOT EXISTS active_game (
        id             INTEGER PRIMARY KEY CHECK (id = 1),
        schema_version INTEGER NOT NULL,
        updated_at     INTEGER NOT NULL,
        snapshot_json  TEXT NOT NULL
      );

      CREATE TABLE IF NOT EXISTS word_reports (
        id         TEXT PRIMARY KEY,
        pack_id    TEXT NOT NULL,
        pair_id    TEXT,
        main_word  TEXT NOT NULL,
        spy_word   TEXT NOT NULL,
        reason     TEXT NOT NULL,
        note       TEXT,
        status     TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'exported')),
        created_at INTEGER NOT NULL
      );
    ''');
  }
}