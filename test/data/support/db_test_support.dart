// test/data/support/db_test_support.dart
// Veri katmanı testleri için ortak yardımcılar (gerçek SQLite, bellek içi).

import 'package:sqlite3/sqlite3.dart';

import 'package:casus_oyunu/data/user_database.dart';
import 'package:casus_oyunu/data/word_repo.dart';

/// Projedeki gerçek seed dosyası (testler proje kökünden çalışır).
const String realSeedPath = 'assets/db/seed.db';

Database openRealSeed() => sqlite3.open(realSeedPath, mode: OpenMode.readOnly);

class SeedRow {
  final String id;
  final String main;
  final String spy;
  final String tag;
  final String? legacyId;
  const SeedRow(this.id, this.main, this.spy, {this.tag = 'genel', this.legacyId});
}

String _norm(String w) =>
    w.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Küçük, kontrollü bir seed (v2 şeması). Satır sırası = sort_order sırasıdır.
Database buildSeed(
  List<SeedRow> rows, {
  bool withLegacyId = true,
  bool withSortOrder = true,
}) {
  final db = sqlite3.openInMemory();
  db.execute('''
    CREATE TABLE word_packs (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT,
      is_default INTEGER NOT NULL DEFAULT 0, sort_order INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1
    );
    CREATE TABLE word_pairs (
      id TEXT PRIMARY KEY, pack_id TEXT NOT NULL, main_word TEXT NOT NULL,
      spy_word TEXT NOT NULL, main_norm TEXT NOT NULL, tag TEXT NOT NULL DEFAULT 'genel'
      ${withSortOrder ? ', sort_order INTEGER NOT NULL DEFAULT 0' : ''}
      ${withLegacyId ? ', legacy_id TEXT' : ''}
    );
  ''');
  db.execute("INSERT INTO word_packs VALUES ('builtin_default','Genel','',1,0,1)");
  for (var i = 0; i < rows.length; i++) {
    final r = rows[i];
    final cols = ['id', 'pack_id', 'main_word', 'spy_word', 'main_norm', 'tag'];
    final vals = <Object?>[r.id, 'builtin_default', r.main, r.spy, _norm(r.main), r.tag];
    if (withSortOrder) {
      cols.add('sort_order');
      vals.add(i + 1);
    }
    if (withLegacyId) {
      cols.add('legacy_id');
      vals.add(r.legacyId);
    }
    db.execute(
      'INSERT INTO word_pairs (${cols.join(',')}) VALUES (${List.filled(cols.length, '?').join(',')})',
      vals,
    );
  }
  return db;
}

Database newUserDb() {
  final db = sqlite3.openInMemory();
  UserDatabase.migrate(db);
  return db;
}

/// 3 çiftli küçük seed + boş user.db'li repository.
({WordRepository repo, Database seed, Database user}) smallRepo() {
  final seed = buildSeed(const [
    SeedRow('s:kahve', 'Kahve', 'Çay', tag: 'yemek'),
    SeedRow('s:deniz', 'Deniz', 'Göl', tag: 'doga'),
    SeedRow('s:elma', 'Elma', 'Armut', tag: 'yemek'),
  ]);
  final user = newUserDb();
  return (
    repo: WordRepository.fromDatabases(seedDb: seed, userDb: user),
    seed: seed,
    user: user,
  );
}

int count(Database db, String table) =>
    db.select('SELECT COUNT(*) AS c FROM $table').first['c'] as int;
