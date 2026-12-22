// test/data/seed_db_guard_test.dart
// GERÇEK assets/db/seed.db için koruma testleri: seed bozulursa, Dart listesiyle
// ayrışırsa ya da aile dostu olmayan bir kelime girerse CI'da kırılır.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:casus_oyunu/data/seed_database.dart';
import 'package:casus_oyunu/data/word_repo.dart';
import 'package:casus_oyunu/engine/builtin_word_pairs.dart';
import 'package:casus_oyunu/models/word_pair.dart';

import 'support/db_test_support.dart';

const _allowedTags = {'yemek', 'doga', 'yer', 'esya', 'insan', 'kultur', 'teknoloji', 'genel'};

const _bannedTerms = {
  'bira', 'şarap', 'rakı', 'votka', 'viski', 'konyak', 'şampanya', 'kokteyl', 'tekila',
  'likör', 'barmen', 'sigara', 'nargile', 'puro', 'kül tablası', 'poker', 'rulet', 'kumar',
  'bahis', 'işkence', 'kabare',
};

void main() {
  late Database seed;
  late List<Row> rows;

  setUpAll(() {
    seed = openRealSeed();
    rows = seed
        .select('SELECT id, pack_id, main_word, spy_word, main_norm, tag, sort_order, legacy_id '
            'FROM word_pairs ORDER BY sort_order')
        .toList();
  });

  tearDownAll(() => seed.close());

  test('user_version, SeedDatabase.version ile aynı (sürüm unutulmamış)', () {
    expect(seed.userVersion, equals(SeedDatabase.version));
  });

  test('Bütünlük kontrolü geçer', () {
    expect(seed.select('PRAGMA integrity_check').first.values.first, equals('ok'));
  });

  test('En az 1000 çift ve varsayılan paket tanımlı', () {
    expect(rows.length, greaterThanOrEqualTo(1000));
    final pack = seed.select('SELECT id, is_default, is_active FROM word_packs');
    expect(pack.any((p) => p['id'] == defaultSeedPackId && p['is_default'] == 1 && p['is_active'] == 1),
        isTrue);
  });

  test('Kimlikler benzersiz, içerikten türeyen biçimde (sıra numarası DEĞİL)', () {
    final ids = rows.map((r) => r['id'] as String).toList();
    expect(ids.toSet().length, equals(ids.length));
    final pattern = RegExp('^$defaultSeedPackId:[0-9a-f]{10}\$');
    for (final id in ids) {
      expect(pattern.hasMatch(id), isTrue, reason: id);
    }
  });

  test('sort_order 1..N kesintisiz', () {
    expect(rows.map((r) => r['sort_order']).toList(),
        equals(List<int>.generate(rows.length, (i) => i + 1)));
  });

  test('Her çiftin eski sıra numaralı kimliği (legacy_id) benzersiz ve dolu', () {
    final legacy = rows.map((r) => r['legacy_id'] as String?).toList();
    expect(legacy.every((l) => l != null && l.startsWith('$defaultSeedPackId:')), isTrue);
    expect(legacy.toSet().length, equals(rows.length));
  });

  test('main_norm, Dart normalizeTr ile BİREBİR aynı (Türkçe İ/I uyumu)', () {
    for (final r in rows) {
      expect(r['main_norm'], equals(normalizeTr(r['main_word'] as String)), reason: '${r['main_word']}');
    }
  });

  test('Ana ve siyah kelime aynı değil, boş değil', () {
    for (final r in rows) {
      final main = (r['main_word'] as String).trim();
      final spy = (r['spy_word'] as String).trim();
      expect(main.isNotEmpty && spy.isNotEmpty, isTrue);
      expect(normalizeTr(main) == normalizeTr(spy), isFalse, reason: main);
    }
  });

  test('Etiketler tanımlı kümeden ve normalize edilmiş', () {
    for (final r in rows) {
      final tag = r['tag'] as String;
      expect(_allowedTags.contains(tag), isTrue, reason: '$tag (${r['main_word']})');
      expect(normalizeTag(tag), equals(tag));
    }
  });

  test('Aynı (ana, siyah) çifti ikinci kez yok', () {
    final seen = <String>{};
    for (final r in rows) {
      final key = '${normalizeTr(r['main_word'] as String)}|${normalizeTr(r['spy_word'] as String)}';
      expect(seen.add(key), isTrue, reason: key);
    }
  });

  test('AİLE DOSTU: alkol, sigara, kumar, işkence gibi terimler yok', () {
    for (final r in rows) {
      for (final w in [r['main_word'] as String, r['spy_word'] as String]) {
        expect(_bannedTerms.contains(normalizeTr(w)), isFalse, reason: 'yasaklı terim: $w');
      }
    }
  });

  test('seed.db, lib/engine/builtin_word_pairs.dart ile AYNI (tek doğruluk kaynağı)', () {
    expect(rows.length, equals(builtinWordPairsRaw.length));
    for (var i = 0; i < rows.length; i++) {
      expect(
        [rows[i]['main_word'], rows[i]['spy_word']],
        equals([builtinWordPairsRaw[i][0], builtinWordPairsRaw[i][1]]),
        reason: 'sıra ${i + 1}: Dart listesi değişti ama seed.db yeniden üretilmedi '
            '(python tools/generate_seed_sql.py ... + pg_to_sqlite.py)',
      );
    }
  });

  group('Gerçek seed ile WordRepository', () {
    test('Temiz kullanıcı veritabanında bakım hiçbir şey değiştirmez', () {
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      final r = repo.runMaintenance();
      expect((r.remapped, r.pruned), equals((0, 0)));
      final snap = repo.loadSnapshot();
      expect(snap.builtinTotal, equals(rows.length));
      expect(snap.pairs.length, equals(rows.length));
      expect(snap.hiddenCount, equals(0));
    });

    test('Sıra, kaynak listesindeki (kategori) sırayla aynı', () {
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      final pairs = repo.loadSnapshot().pairs;
      for (var i = 0; i < pairs.length; i++) {
        expect(pairs[i].mainWord, equals(builtinWordPairsRaw[i][0]));
      }
    });

    test('Her çifti gizleyip geri yüklemek tutarlı çalışır (örnek: 25 çift)', () {
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      final ids = repo.loadSnapshot().pairs.take(25).map((p) => p.id).toList();
      expect(repo.hideSeedPairs(ids), equals(25));
      expect(repo.loadSnapshot().pairs.length, equals(rows.length - 25));
      repo.restoreHiddenSeedPairs();
      expect(repo.loadSnapshot().pairs.length, equals(rows.length));
    });
  });
}
