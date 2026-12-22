// test/data/word_repo_test.dart
// WordRepository: birleşik okuma, dahili çift değişiklikleri, kullanıcı çiftleri,
// işlemler (atomiklik), seed kimlik göçü ve sahipsiz kayıt temizliği.

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:casus_oyunu/data/word_repo.dart';
import 'package:casus_oyunu/models/word_pair.dart';

import 'support/db_test_support.dart';

void main() {
  group('Okuma (loadSnapshot)', () {
    test('Sıra seed.sort_order ile belirlenir, kimlikle DEĞİL', () {
      final seed = buildSeed(const [
        SeedRow('s:zzz', 'Birinci', 'A1'),
        SeedRow('s:aaa', 'İkinci', 'B2'),
      ]);
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      expect(repo.loadSnapshot().pairs.map((p) => p.mainWord).toList(),
          equals(['Birinci', 'İkinci']));
    });

    test('sort_order sütunu olmayan eski seed kimliğe göre sıralanır (çökmez)', () {
      final seed = buildSeed(const [
        SeedRow('s:b', 'B', 'x'),
        SeedRow('s:a', 'A', 'y'),
      ], withSortOrder: false);
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      expect(repo.loadSnapshot().pairs.map((p) => p.mainWord).toList(), equals(['A', 'B']));
    });

    test('Sayılar çiftlerle tutarlı: toplam, gizli, kullanıcı', () {
      final t = smallRepo();
      t.repo.hideSeedPair('s:deniz');
      t.repo.addUserPair(createWordPair('Masa', 'Sandalye'));
      final snap = t.repo.loadSnapshot();
      expect(snap.builtinTotal, equals(3));
      expect(snap.hiddenCount, equals(1));
      expect(snap.userCount, equals(1));
      expect(snap.pairs.length, equals(3)); // 3 - 1 gizli + 1 kullanıcı
      expect(snap.pairs.last.isBuiltin, isFalse);
    });

    test('Kullanıcı çiftleri dahili çiftlerden sonra, eklenme sırasıyla gelir', () {
      final t = smallRepo();
      t.repo.addUserPair(createWordPair('Masa', 'Sandalye'));
      t.repo.addUserPair(createWordPair('Kalem', 'Silgi'));
      final names = t.repo.loadSnapshot().pairs.map((p) => p.mainWord).toList();
      expect(names.sublist(3), equals(['Masa', 'Kalem']));
    });

    test('loadMergedPairs geriye dönük uyumlu (snapshot ile aynı çiftler)', () {
      final t = smallRepo();
      expect(t.repo.loadMergedPairs().length, equals(t.repo.loadSnapshot().pairs.length));
    });
  });

  group('Dahili çift değişiklikleri', () {
    test('Gizle ve geri yükle', () {
      final t = smallRepo();
      expect(t.repo.hideSeedPair('s:kahve'), isTrue);
      expect(t.repo.loadSnapshot().pairs.any((p) => p.id == 's:kahve'), isFalse);
      expect(t.repo.countRemovedBuiltinPairs(), equals(1));
      t.repo.restoreHiddenSeedPair('s:kahve');
      expect(t.repo.loadSnapshot().pairs.any((p) => p.id == 's:kahve'), isTrue);
      expect(t.repo.countRemovedBuiltinPairs(), equals(0));
    });

    test('Seed\'de olmayan kimlik gizlenemez ve sahipsiz kayıt OLUŞMAZ', () {
      final t = smallRepo();
      expect(t.repo.hideSeedPair('s:yok'), isFalse);
      expect(count(t.user, 'seed_word_overrides'), equals(0));
    });

    test('Düzenleme kelimeleri değiştirir; orijinale döndürmek kaydı siler', () {
      final t = smallRepo();
      final original = t.repo.loadSnapshot().pairs.first;
      t.repo.editSeedPair(original.copyWith(mainWord: 'Latte', spyWord: 'Mocha'));
      final edited = t.repo.loadSnapshot().pairs.first;
      expect([edited.mainWord, edited.spyWord], equals(['Latte', 'Mocha']));
      expect(edited.isBuiltin, isTrue);
      expect(count(t.user, 'seed_word_overrides'), equals(1));

      t.repo.editSeedPair(original); // orijinal hâle getir
      expect(count(t.user, 'seed_word_overrides'), equals(0));
      expect(t.repo.loadSnapshot().pairs.first.mainWord, equals('Kahve'));
    });

    test('Olmayan dahili çift düzenlenemez (ArgumentError)', () {
      final t = smallRepo();
      const ghost = WordPair(id: 's:yok', mainWord: 'A', spyWord: 'B', isBuiltin: true);
      expect(() => t.repo.editSeedPair(ghost), throwsArgumentError);
    });

    test('GERİ AL: düzenlenmiş çifti gizleyip geri alınca düzenleme korunur', () {
      final t = smallRepo();
      final original = t.repo.loadSnapshot().pairs.first;
      final edited = original.copyWith(mainWord: 'Latte', spyWord: 'Mocha');
      t.repo.editSeedPair(edited);
      t.repo.hideSeedPair(edited.id);
      t.repo.restoreSeedPair(edited); // snackbar "geri al"
      final back = t.repo.loadSnapshot().pairs.first;
      expect([back.mainWord, back.spyWord], equals(['Latte', 'Mocha']));
    });

    test('Boş ya da aynı kelimeler reddedilir', () {
      final t = smallRepo();
      final p = t.repo.loadSnapshot().pairs.first;
      expect(() => t.repo.editSeedPair(p.copyWith(mainWord: '  ')), throwsArgumentError);
      expect(() => t.repo.editSeedPair(p.copyWith(mainWord: 'Çay', spyWord: 'çay')),
          throwsArgumentError);
    });

    test('Gizlenmiş çift kelimelerle bulunur (Türkçe İ/I duyarsız)', () {
      final seed = buildSeed(const [SeedRow('s:isik', 'Işık', 'Lamba')]);
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: newUserDb());
      repo.hideSeedPair('s:isik');
      expect(repo.findHiddenSeedPairId('IŞIK', 'lamba'), equals('s:isik'));
      expect(repo.findHiddenSeedPairId('Irmak', 'Dere'), isNull);
      expect(repo.hasSeedPair('ışık', 'LAMBA'), isTrue);
    });
  });

  group('Kullanıcı çiftleri', () {
    test('Ekle, güncelle, sil', () {
      final t = smallRepo();
      final pair = createWordPair('Masa', 'Sandalye');
      t.repo.addUserPair(pair);
      expect(t.repo.countUserPairs(), equals(1));
      t.repo.updateUserPair(pair.copyWith(spyWord: 'Koltuk'));
      expect(t.repo.loadSnapshot().pairs.last.spyWord, equals('Koltuk'));
      t.repo.deleteUserPair(pair.id);
      expect(t.repo.countUserPairs(), equals(0));
    });

    test('Aynı etikette aynı ana kelime reddedilir ve hiçbir kalıntı bırakmaz', () {
      final t = smallRepo();
      t.repo.addUserPair(createWordPair('Masa', 'Sandalye'));
      expect(() => t.repo.addUserPair(createWordPair('MASA', 'Koltuk')),
          throwsA(isA<SqliteException>()));
      expect(t.repo.countUserPairs(), equals(1));
      expect(count(t.user, 'user_word_packs'), equals(1));
    });

    test('Farklı etikette aynı ana kelime serbesttir', () {
      final t = smallRepo();
      t.repo.addUserPair(createWordPair('Elma', 'Muz', tag: 'yemek'));
      t.repo.addUserPair(createWordPair('Elma', 'Telefon', tag: 'teknoloji'));
      expect(t.repo.countUserPairs(), equals(2));
    });
  });

  group('İşlemler (atomiklik)', () {
    test('Hata olursa transaction içindeki HİÇBİR değişiklik kalmaz', () {
      final t = smallRepo();
      expect(
        () => t.repo.transaction(() {
          t.repo.hideSeedPair('s:kahve');
          t.repo.hideSeedPair('s:deniz');
          throw StateError('yarıda kesildi');
        }),
        throwsStateError,
      );
      expect(count(t.user, 'seed_word_overrides'), equals(0));
    });

    test('İç içe işlem: iç hata sadece iç değişiklikleri geri alır', () {
      final t = smallRepo();
      t.repo.transaction(() {
        t.repo.hideSeedPair('s:kahve');
        try {
          t.repo.transaction(() {
            t.repo.hideSeedPair('s:deniz');
            throw StateError('iç hata');
          });
        } on StateError {
          // dışarıda yakalandı
        }
      });
      final hidden = t.user
          .select('SELECT seed_pair_id FROM seed_word_overrides')
          .map((r) => r['seed_pair_id'])
          .toList();
      expect(hidden, equals(['s:kahve']));
    });

    test('hideSeedPairs toplu gizler, geçersiz kimlikleri atlar', () {
      final t = smallRepo();
      expect(t.repo.hideSeedPairs(['s:kahve', 's:yok', 's:elma']), equals(2));
      expect(t.repo.loadSnapshot().pairs.length, equals(1));
    });

    test('deleteUserPairs toplu siler', () {
      final t = smallRepo();
      final a = createWordPair('Masa', 'Sandalye');
      final b = createWordPair('Kalem', 'Silgi');
      t.repo.addUserPair(a);
      t.repo.addUserPair(b);
      t.repo.deleteUserPairs([a.id, b.id]);
      expect(t.repo.countUserPairs(), equals(0));
    });

    test('resetLibrary override ve kullanıcı çiftlerini tek işlemde temizler', () {
      final t = smallRepo();
      t.repo.hideSeedPair('s:kahve');
      t.repo.addUserPair(createWordPair('Masa', 'Sandalye'));
      t.repo.resetLibrary();
      expect(count(t.user, 'seed_word_overrides'), equals(0));
      expect(t.repo.countUserPairs(), equals(0));
      expect(t.repo.loadSnapshot().pairs.length, equals(3));
    });

    test('İşlem sayacı hata sonrası da sıfırlanır (sonraki işlem çalışır)', () {
      final t = smallRepo();
      expect(() => t.repo.transaction(() => throw StateError('x')), throwsStateError);
      expect(t.repo.hideSeedPairs(['s:kahve']), equals(1));
    });
  });

  group('Seed kimlik göçü (sıra numaralı -> içerikten türeyen)', () {
    // Eski seed: sıra numaralı kimlikler.
    Database oldSeed() => buildSeed(const [
          SeedRow('builtin_default:0001', 'Kahve', 'Çay'),
          SeedRow('builtin_default:0002', 'Deniz', 'Göl'),
          SeedRow('builtin_default:0003', 'Kombucha', 'Matcha'),
          SeedRow('builtin_default:0004', 'Elma', 'Armut'),
        ], withLegacyId: false);

    // Yeni seed: başa bir çift EKLENDİ + kimlikler içerikten türüyor.
    Database newSeed() => buildSeed(const [
          SeedRow('builtin_default:h-yeni', 'Yeni', 'Çift'),
          SeedRow('builtin_default:h-kahve', 'Kahve', 'Çay', legacyId: 'builtin_default:0001'),
          SeedRow('builtin_default:h-deniz', 'Deniz', 'Göl', legacyId: 'builtin_default:0002'),
          SeedRow('builtin_default:h-komb', 'Kombucha', 'Matcha', legacyId: 'builtin_default:0003'),
          SeedRow('builtin_default:h-elma', 'Elma', 'Armut', legacyId: 'builtin_default:0004'),
        ]);

    test('REGRESYON: seed güncellenince gizlenen çift YANLIŞ çifte kaymaz', () {
      final user = newUserDb();
      final before = WordRepository.fromDatabases(seedDb: oldSeed(), userDb: user);
      before.hideSeedPair('builtin_default:0003'); // kullanıcı Kombucha'yı gizledi

      final after = WordRepository.fromDatabases(seedDb: newSeed(), userDb: user);
      final result = after.runMaintenance();
      expect(result.remapped, equals(1));

      final visible = after.loadSnapshot().pairs.map((p) => p.mainWord).toSet();
      expect(visible.contains('Kombucha'), isFalse); // hâlâ gizli
      expect(visible, containsAll(['Yeni', 'Kahve', 'Deniz', 'Elma'])); // diğerleri görünür
    });

    test('Düzenlenmiş dahili çiftin düzenlemesi de yeni kimliğe taşınır', () {
      final user = newUserDb();
      final before = WordRepository.fromDatabases(seedDb: oldSeed(), userDb: user);
      final p = before.loadSnapshot().pairs[1]; // Deniz
      before.editSeedPair(p.copyWith(mainWord: 'Okyanus', spyWord: 'Nehir'));

      final after = WordRepository.fromDatabases(seedDb: newSeed(), userDb: user);
      after.runMaintenance();
      final names = after.loadSnapshot().pairs.map((x) => x.mainWord).toList();
      expect(names, contains('Okyanus'));
      expect(names, isNot(contains('Deniz')));
    });

    test('Bakım tekrar çalıştırılırsa hiçbir şey değişmez (idempotent)', () {
      final user = newUserDb();
      WordRepository.fromDatabases(seedDb: oldSeed(), userDb: user).hideSeedPair('builtin_default:0002');
      final after = WordRepository.fromDatabases(seedDb: newSeed(), userDb: user);
      expect(after.runMaintenance().remapped, equals(1));
      final again = after.runMaintenance();
      expect((again.remapped, again.pruned), equals((0, 0)));
    });

    test('legacy_id sütunu olmayan seed\'de göç atlanır (çökmez)', () {
      final t = smallRepo();
      final seedNoLegacy = buildSeed(const [SeedRow('s:a', 'A', 'B')], withLegacyId: false);
      final repo = WordRepository.fromDatabases(seedDb: seedNoLegacy, userDb: t.user);
      expect(repo.remapLegacySeedIds(), equals(0));
    });

    test('Eşleşmeyen eski kimlik sahipsiz kalır ve temizlenir', () {
      final user = newUserDb();
      WordRepository.fromDatabases(seedDb: oldSeed(), userDb: user).hideSeedPair('builtin_default:0001');
      // Yeni seed'de bu çift artık yok (ve legacy_id eşleşmesi de yok).
      final seed = buildSeed(const [SeedRow('builtin_default:h-x', 'Başka', 'Çift', legacyId: 'builtin_default:0099')]);
      final repo = WordRepository.fromDatabases(seedDb: seed, userDb: user);
      final r = repo.runMaintenance();
      expect((r.remapped, r.pruned), equals((0, 1)));
      expect(count(user, 'seed_word_overrides'), equals(0));
    });
  });

  group('Sahipsiz override\'lar', () {
    void insertOrphan(Database user) => user.execute(
          "INSERT INTO seed_word_overrides (seed_pair_id, seed_pack_id, action, updated_at) "
          "VALUES ('s:silinmis','builtin_default','hide',1)",
        );

    test('Sayımları ve snapshot.hiddenCount değerini ŞİŞİRMEZ (regresyon)', () {
      final t = smallRepo();
      t.repo.hideSeedPair('s:kahve');
      insertOrphan(t.user);
      expect(t.repo.countRemovedBuiltinPairs(), equals(1));
      final snap = t.repo.loadSnapshot();
      expect(snap.hiddenCount, equals(1));
      expect(snap.builtinTotal, equals(3));
    });

    test('pruneOrphanOverrides sadece sahipsizleri siler', () {
      final t = smallRepo();
      t.repo.hideSeedPair('s:kahve');
      insertOrphan(t.user);
      expect(t.repo.pruneOrphanOverrides(), equals(1));
      expect(count(t.user, 'seed_word_overrides'), equals(1));
      expect(t.repo.countRemovedBuiltinPairs(), equals(1));
    });

    test('Seed boş/okunamıyorsa kullanıcı verisini ASLA silmez', () {
      final t = smallRepo();
      t.repo.hideSeedPair('s:kahve');
      final emptySeed = buildSeed(const []);
      final repo = WordRepository.fromDatabases(seedDb: emptySeed, userDb: t.user);
      expect(repo.pruneOrphanOverrides(), equals(0));
      expect(count(t.user, 'seed_word_overrides'), equals(1));
    });
  });

  group('Ayarlar', () {
    test('set/get ve üzerine yazma', () {
      final t = smallRepo();
      expect(t.repo.getSetting('x'), isNull);
      t.repo.setSetting('x', '1');
      t.repo.setSetting('x', '2');
      expect(t.repo.getSetting('x'), equals('2'));
    });
  });
}
