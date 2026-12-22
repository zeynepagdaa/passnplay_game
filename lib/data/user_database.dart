import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// Şema sürümü N-1'den N'ye geçiş adımı.
typedef Migration = void Function(Database db);

/// Bozulma (SQLITE_CORRUPT / SQLITE_NOTADB / quick_check hatası) sinyali.
class _CorruptDatabaseException implements Exception {
  final String detail;
  const _CorruptDatabaseException(this.detail);
  @override
  String toString() => 'CorruptDatabase: $detail';
}

/// Kullanıcıya ait yazılabilir SQLite veritabanı (`user.db`).
///
/// Yerleşik `seed.db` dosyasından ayrı tutulur; uygulama veya kelime havuzu
/// güncellendiğinde kullanıcı verileri korunur.
///
/// Sağlamlık kuralları:
///  * Şema değişikliği = [_migrations] listesine YENİ bir adım eklemek. Her adım
///    kendi işleminde (transaction) çalışır; hata olursa geri alınır ve
///    `user_version` değişmez.
///  * Dosya bozuksa SİLİNMEZ: `user.db.corrupt-<zaman>` adıyla karantinaya alınır
///    ve temiz bir veritabanı oluşturulur (bkz. [lastRecoveryNote]).
///  * Uygulamadan DAHA YENİ bir şema (sürüm düşürme) bozulma sayılmaz: veri
///    korunur ve [StateError] fırlatılır.
class UserDatabase {
  UserDatabase._();

  static const String fileName = 'user.db';

  /// Sürüm N'ye geçiş adımı `_migrations[N - 1]`dir.
  static final List<Migration> _migrations = [_createSchemaV1];

  /// Güncel şema sürümü (= adım sayısı).
  static int get schemaVersion => _migrations.length;

  static Database? _db;
  static Future<Database>? _opening;

  /// Son açılışta bozuk dosya karantinaya alındıysa açıklaması, aksi halde null.
  static String? lastRecoveryNote;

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
    return openAt('${dir.path}${Platform.pathSeparator}$fileName');
  }

  /// Verilen yoldaki veritabanını açar, bütünlüğünü doğrular ve şemayı günceller.
  /// Bozuk dosya karantinaya alınıp temiz bir veritabanı oluşturulur.
  static Database openAt(String path) {
    try {
      return _openChecked(path);
    } on _CorruptDatabaseException catch (e) {
      return _recover(path, e.detail);
    } on SqliteException catch (e) {
      if (!_isCorruption(e)) rethrow;
      return _recover(path, e.message);
    }
  }

  static Database _recover(String path, String detail) {
    final moved = _quarantine(path);
    lastRecoveryNote = 'user.db bozuktu ($detail). '
        '${moved == null ? 'Dosya taşınamadı' : 'Dosya "$moved" olarak ayrıldı'}; '
        'temiz bir veritabanı oluşturuldu.';
    return _openChecked(path); // ikinci denemede de hata olursa yukarı fırlar
  }

  static Database _openChecked(String path) {
    final db = sqlite3.open(path);
    try {
      // Bozuk/yanlış dosyada ilk ifade SQLITE_NOTADB / SQLITE_CORRUPT ile düşer.
      final check = db.select('PRAGMA quick_check;');
      final verdict = check.isEmpty ? 'ok' : '${check.first.values.first}';
      if (verdict != 'ok') throw _CorruptDatabaseException(verdict);
      db.execute('PRAGMA journal_mode = WAL;');
      migrate(db);
      return db;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  /// SQLITE_CORRUPT (11) ve SQLITE_NOTADB (26).
  static bool _isCorruption(SqliteException e) =>
      e.resultCode == 11 || e.resultCode == 26;

  static String? _quarantine(String path) {
    final target = '$path.corrupt-${DateTime.now().millisecondsSinceEpoch}';
    try {
      File(path).renameSync(target);
      for (final ext in const ['-wal', '-shm']) {
        final side = File('$path$ext');
        if (side.existsSync()) side.renameSync('$target$ext');
      }
      return target;
    } on FileSystemException {
      return null;
    }
  }

  /// Bağlantı ayarlarını uygular ve şemayı güncel sürüme getirir.
  /// Birim testlerinde `sqlite3.openInMemory()` ile doğrudan çağrılabilir;
  /// [migrations] ile test için özel adım listesi verilebilir.
  static void migrate(Database db, {List<Migration>? migrations}) {
    final steps = migrations ?? _migrations;
    db.execute('PRAGMA foreign_keys = ON;');
    db.execute('PRAGMA busy_timeout = 5000;');

    final current = db.userVersion;
    if (current > steps.length) {
      throw StateError(
        'user.db şema sürümü ($current) uygulama sürümünden '
        '(${steps.length}) daha yeni.',
      );
    }

    for (var v = current; v < steps.length; v++) {
      db.execute('BEGIN IMMEDIATE;');
      try {
        steps[v](db);
        db.userVersion = v + 1;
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