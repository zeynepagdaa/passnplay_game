// test/data/user_database_test.dart
// UserDatabase: şema, kısıtlar, sürüm yükseltme (geri alma dahil), sürüm düşürme
// koruması ve bozuk dosya kurtarma (karantina).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:casus_oyunu/data/user_database.dart';

import 'support/db_test_support.dart';

Set<String> tablesOf(Database db) => db
    .select("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'")
    .map((r) => r['name'] as String)
    .toSet();

void main() {
  group('migrate', () {
    test('Boş veritabanında güncel şemayı kurar', () {
      final db = sqlite3.openInMemory();
      UserDatabase.migrate(db);
      expect(db.userVersion, equals(UserDatabase.schemaVersion));
      expect(
        tablesOf(db),
        containsAll([
          'user_word_packs', 'user_word_pairs', 'seed_word_overrides', 'app_settings',
          'player_groups', 'player_group_members', 'player_stats', 'active_game', 'word_reports',
        ]),
      );
    });

    test('Yabancı anahtarlar açık (foreign_keys = 1)', () {
      final db = newUserDb();
      expect(db.select('PRAGMA foreign_keys').first.values.first, equals(1));
    });

    test('İkinci çağrı zararsızdır ve veriyi korur', () {
      final db = newUserDb();
      db.execute("INSERT INTO app_settings (key, value) VALUES ('k', 'v')");
      UserDatabase.migrate(db);
      expect(count(db, 'app_settings'), equals(1));
    });

    test('Uygulamadan DAHA YENİ şema StateError fırlatır ve veriye dokunmaz', () {
      final db = newUserDb();
      db.execute("INSERT INTO app_settings (key, value) VALUES ('k', 'v')");
      db.userVersion = UserDatabase.schemaVersion + 5;
      expect(() => UserDatabase.migrate(db), throwsStateError);
      expect(count(db, 'app_settings'), equals(1));
    });

    test('Sürüm yükseltme: yeni adım uygulanır, mevcut veri korunur', () {
      final db = newUserDb();
      db.execute("INSERT INTO app_settings (key, value) VALUES ('k', 'v')");
      UserDatabase.migrate(db, migrations: [
        (_) {}, // v1 zaten kurulu
        (d) => d.execute('CREATE TABLE game_history (id INTEGER PRIMARY KEY, started_at INTEGER)'),
      ]);
      expect(db.userVersion, equals(2));
      expect(tablesOf(db), contains('game_history'));
      expect(count(db, 'app_settings'), equals(1));
    });

    test('Başarısız adım GERİ ALINIR: sürüm ve şema değişmez', () {
      final db = newUserDb();
      expect(
        () => UserDatabase.migrate(db, migrations: [
          (_) {},
          (d) {
            d.execute('CREATE TABLE yarim_kalan (id INTEGER)');
            throw StateError('adım yarıda patladı');
          },
        ]),
        throwsStateError,
      );
      expect(db.userVersion, equals(1));
      expect(tablesOf(db), isNot(contains('yarim_kalan')));
    });

    test('Birden çok adım sırayla uygulanır', () {
      final db = sqlite3.openInMemory();
      final order = <int>[];
      UserDatabase.migrate(db, migrations: [
        (_) => order.add(1),
        (_) => order.add(2),
        (_) => order.add(3),
      ]);
      expect(order, equals([1, 2, 3]));
      expect(db.userVersion, equals(3));
    });
  });

  group('Şema kısıtları', () {
    test('Dahili çifti gizleyen kayıt kelime taşıyamaz (CHECK)', () {
      final db = newUserDb();
      expect(
        () => db.execute(
          "INSERT INTO seed_word_overrides (seed_pair_id, seed_pack_id, action, main_word, updated_at) "
          "VALUES ('s:1','p','hide','Kahve',1)",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('Düzenleme kaydı eksik alan taşıyamaz (CHECK)', () {
      final db = newUserDb();
      expect(
        () => db.execute(
          "INSERT INTO seed_word_overrides (seed_pair_id, seed_pack_id, action, updated_at) "
          "VALUES ('s:1','p','edit',1)",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('Paket silinince çiftleri de silinir (ON DELETE CASCADE)', () {
      final db = newUserDb();
      db.execute("INSERT INTO user_word_packs VALUES ('p','Paket',NULL,1,1)");
      db.execute(
        "INSERT INTO user_word_pairs (id, pack_id, main_word, spy_word, main_norm, tag, created_at, updated_at) "
        "VALUES ('a','p','Kahve','Çay','kahve','genel',1,1)",
      );
      db.execute("DELETE FROM user_word_packs WHERE id = 'p'");
      expect(count(db, 'user_word_pairs'), equals(0));
    });

    test('Olmayan pakete çift eklenemez (FK)', () {
      final db = newUserDb();
      expect(
        () => db.execute(
          "INSERT INTO user_word_pairs (id, pack_id, main_word, spy_word, main_norm, tag, created_at, updated_at) "
          "VALUES ('a','yok','Kahve','Çay','kahve','genel',1,1)",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('active_game tek satırla sınırlı (CHECK id = 1)', () {
      final db = newUserDb();
      db.execute("INSERT INTO active_game VALUES (1, 1, 1, '{}')");
      expect(() => db.execute("INSERT INTO active_game VALUES (2, 1, 1, '{}')"),
          throwsA(isA<SqliteException>()));
    });
  });

  group('openAt (dosya tabanlı)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('userdb_'));
    tearDown(() {
      UserDatabase.lastRecoveryNote = null;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    String path() => '${dir.path}${Platform.pathSeparator}user.db';
    List<FileSystemEntity> quarantined() =>
        dir.listSync().where((e) => e.path.contains('.corrupt-')).toList();

    test('Yeni dosya oluşturur; veri yeniden açılışta korunur', () {
      var db = UserDatabase.openAt(path());
      expect(db.userVersion, equals(UserDatabase.schemaVersion));
      db.execute("INSERT INTO app_settings (key, value) VALUES ('k', 'v')");
      db.close();

      db = UserDatabase.openAt(path());
      expect(db.select('SELECT value FROM app_settings').first['value'], equals('v'));
      expect(UserDatabase.lastRecoveryNote, isNull);
      db.close();
    });

    test('Bozuk (SQLite olmayan) dosya KARANTİNAYA alınır, temiz veritabanı açılır', () {
      final garbage = List<int>.generate(2000, (i) => (i * 7 + 3) % 251);
      File(path()).writeAsBytesSync(garbage);

      final db = UserDatabase.openAt(path());
      expect(db.userVersion, equals(UserDatabase.schemaVersion));
      expect(count(db, 'app_settings'), equals(0));
      expect(UserDatabase.lastRecoveryNote, isNotNull);

      final q = quarantined();
      expect(q.length, equals(1));
      expect((q.first as File).readAsBytesSync(), equals(garbage)); // veri SİLİNMEDİ
      db.close();
    });

    test('Yarım kesilmiş (kırpılmış) veritabanı karantinaya alınır', () {
      var db = UserDatabase.openAt(path());
      for (var i = 0; i < 300; i++) {
        db.execute("INSERT INTO app_settings (key, value) VALUES ('k$i', '${'x' * 200}')");
      }
      db.close();
      final bytes = File(path()).readAsBytesSync();
      File(path()).writeAsBytesSync(bytes.sublist(0, 5000)); // sayfaların bir kısmı kayıp

      db = UserDatabase.openAt(path());
      expect(count(db, 'app_settings'), equals(0));
      expect(quarantined().length, equals(1));
      db.close();
    });

    test('Daha yeni şema bozulma SAYILMAZ: StateError, dosya yerinde kalır', () {
      final db = UserDatabase.openAt(path());
      db.execute("INSERT INTO app_settings (key, value) VALUES ('k', 'v')");
      db.userVersion = UserDatabase.schemaVersion + 1;
      db.close();

      expect(() => UserDatabase.openAt(path()), throwsStateError);
      expect(quarantined(), isEmpty);
      expect(File(path()).existsSync(), isTrue);
    });
  });
}
