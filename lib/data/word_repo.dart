import 'package:sqlite3/sqlite3.dart';

import '../models/word_pair.dart';
import 'seed_database.dart';
import 'user_database.dart';

class WordPackInfo {
  final String id;
  final String name;
  final String? description;
  final bool isBuiltin;
  final bool isDefault;
  final int sortOrder;

  const WordPackInfo({
    required this.id,
    required this.name,
    this.description,
    required this.isBuiltin,
    this.isDefault = false,
    this.sortOrder = 0,
  });
}

/// Kütüphanenin tek geçişte, TUTARLI okunmuş hâli.
///
/// Sayılar çiftlerle aynı okumadan türetilir; seed güncellendiğinde sahipsiz
/// kalmış (artık seed'de olmayan) override kayıtları `hiddenCount`u şişirmez.
class LibrarySnapshot {
  final List<WordPair> pairs;

  /// Seed paketindeki toplam dahili çift (gizlenenler dahil).
  final int builtinTotal;

  /// Gerçekten gizlenmiş dahili çift sayısı (seed'de var olanlar).
  final int hiddenCount;

  /// Kullanıcının eklediği çift sayısı.
  final int userCount;

  const LibrarySnapshot({
    required this.pairs,
    required this.builtinTotal,
    required this.hiddenCount,
    required this.userCount,
  });
}

/// Salt okunur `seed.db` ile yazılabilir `user.db` veritabanlarını birleştirir.
class WordRepository {
  final Database _seedDb;
  final Database _userDb;
  final bool _ownsSeedDb;
  final bool _seedHasSortOrder;
  final bool _seedHasLegacyId;
  int _txDepth = 0;

  WordRepository._(this._seedDb, this._userDb, {required bool ownsSeedDb})
      : _ownsSeedDb = ownsSeedDb,
        _seedHasSortOrder = _hasColumn(_seedDb, 'word_pairs', 'sort_order'),
        _seedHasLegacyId = _hasColumn(_seedDb, 'word_pairs', 'legacy_id');

  /// Birim testlerinde bellek içi (`sqlite3.openInMemory()`) bağlantılarla kullanım için.
  factory WordRepository.fromDatabases({
    required Database seedDb,
    required Database userDb,
  }) =>
      WordRepository._(seedDb, userDb, ownsSeedDb: false);

  /// Uygulama çalışma zamanında `seed.db` (salt okunur) ve `user.db` açar,
  /// ardından seed bakımını (kimlik göçü + sahipsiz kayıt temizliği) çalıştırır.
  static Future<WordRepository> open() async {
    final seedFile = await SeedDatabase.ensureInstalled();
    final seedDb = sqlite3.open(seedFile.path, mode: OpenMode.readOnly);
    try {
      final userDb = await UserDatabase.open();
      final repo = WordRepository._(seedDb, userDb, ownsSeedDb: true);
      try {
        repo.runMaintenance();
      } catch (_) {
        // Bakım başarısız olsa da kütüphane kullanılabilir kalmalı.
      }
      return repo;
    } catch (_) {
      seedDb.close();
      rethrow;
    }
  }

  /// Yalnızca bu repository'nin açtığı salt okunur `seed.db` bağlantısını kapatır.
  /// Paylaşılan `user.db` yaşam döngüsü `UserDatabase.close()` ile yönetilir.
  void close() {
    if (_ownsSeedDb) {
      _seedDb.close();
    }
  }

  static bool _hasColumn(Database db, String table, String column) {
    try {
      return db
          .select('PRAGMA table_info($table)')
          .any((row) => row['name'] == column);
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------
  // İşlem (transaction) yardımcısı
  // ---------------------------------------------------------------

  /// [body]'yi tek bir atomik işlemde çalıştırır: hata olursa HİÇBİR değişiklik
  /// kalmaz. İç içe çağrılabilir (SAVEPOINT).
  T transaction<T>(T Function() body) {
    final name = 'sp_$_txDepth';
    _userDb.execute('SAVEPOINT $name');
    _txDepth++;
    try {
      final result = body();
      _userDb.execute('RELEASE $name');
      return result;
    } catch (_) {
      _userDb.execute('ROLLBACK TO $name');
      _userDb.execute('RELEASE $name');
      rethrow;
    } finally {
      _txDepth--;
    }
  }

  // ---------------------------------------------------------------
  // Okuma
  // ---------------------------------------------------------------

  List<WordPackInfo> loadPacks() {
    final result = <WordPackInfo>[];

    final seedRows = _seedDb.select('''
      SELECT id, name, description, is_default, sort_order, is_active
      FROM word_packs
      ORDER BY sort_order, name
    ''');
    for (final row in seedRows) {
      if (!_asBool(row['is_active'])) continue;
      result.add(
        WordPackInfo(
          id: row['id'] as String,
          name: row['name'] as String,
          description: row['description'] as String?,
          isBuiltin: true,
          isDefault: _asBool(row['is_default']),
          sortOrder: (row['sort_order'] as int?) ?? 0,
        ),
      );
    }

    final userRows = _userDb.select('''
      SELECT id, name, description
      FROM user_word_packs
      ORDER BY created_at, name
    ''');
    for (final row in userRows) {
      result.add(
        WordPackInfo(
          id: row['id'] as String,
          name: row['name'] as String,
          description: row['description'] as String?,
          isBuiltin: false,
          sortOrder: 1000,
        ),
      );
    }

    return result;
  }

  /// Dahili paket çiftlerini `seed_word_overrides` ile birleştirip kullanıcı
  /// çiftlerini ekler; sayıları aynı okumadan türetir.
  LibrarySnapshot loadSnapshot({
    String seedPackId = defaultSeedPackId,
    String userPackId = defaultUserPackId,
  }) {
    final pairs = <WordPair>[];

    final overrideRows = _userDb.select(
      '''
      SELECT seed_pair_id, action, main_word, spy_word, tag
      FROM seed_word_overrides
      WHERE seed_pack_id = ?
      ''',
      [seedPackId],
    );
    final overrides = <String, Row>{
      for (final row in overrideRows) row['seed_pair_id'] as String: row,
    };

    // Görünme sırası seed'deki sort_order'dır (kimlik artık içerikten türer,
    // sırayı belirlemez). Eski seed'lerde sütun yoksa kimliğe göre sıralanır.
    final order = _seedHasSortOrder ? 'sort_order, id' : 'id';
    final seedRows = _seedDb.select(
      '''
      SELECT id, main_word, spy_word, tag
      FROM word_pairs
      WHERE pack_id = ?
      ORDER BY $order
      ''',
      [seedPackId],
    );

    var hidden = 0;
    for (final row in seedRows) {
      final id = row['id'] as String;
      final override = overrides[id];
      if (override != null) {
        final action = override['action'] as String;
        if (action == 'hide') {
          hidden++;
          continue;
        }
        pairs.add(
          WordPair(
            id: id,
            mainWord: override['main_word'] as String,
            spyWord: override['spy_word'] as String,
            tag: normalizeTag(override['tag'] as String),
            isBuiltin: true,
          ),
        );
        continue;
      }
      pairs.add(
        WordPair(
          id: id,
          mainWord: row['main_word'] as String,
          spyWord: row['spy_word'] as String,
          tag: normalizeTag((row['tag'] as String?) ?? defaultWordTag),
          isBuiltin: true,
        ),
      );
    }

    final userRows = _userDb.select(
      '''
      SELECT id, main_word, spy_word, tag
      FROM user_word_pairs
      WHERE pack_id = ?
      ORDER BY created_at, id
      ''',
      [userPackId],
    );
    for (final row in userRows) {
      pairs.add(
        WordPair(
          id: row['id'] as String,
          mainWord: row['main_word'] as String,
          spyWord: row['spy_word'] as String,
          tag: normalizeTag((row['tag'] as String?) ?? defaultWordTag),
          isBuiltin: false,
        ),
      );
    }

    return LibrarySnapshot(
      pairs: pairs,
      builtinTotal: seedRows.length,
      hiddenCount: hidden,
      userCount: userRows.length,
    );
  }

  /// Geriye dönük uyumluluk: sadece çiftler.
  List<WordPair> loadMergedPairs({
    String seedPackId = defaultSeedPackId,
    String userPackId = defaultUserPackId,
  }) =>
      loadSnapshot(seedPackId: seedPackId, userPackId: userPackId).pairs;

  int countUserPairs({String userPackId = defaultUserPackId}) {
    final rows = _userDb.select(
      'SELECT COUNT(*) AS cnt FROM user_word_pairs WHERE pack_id = ?',
      [userPackId],
    );
    return rows.first['cnt'] as int;
  }

  /// Gerçekten gizlenmiş dahili çift sayısı. Seed'de artık bulunmayan
  /// (sahipsiz) kayıtlar sayılmaz.
  int countRemovedBuiltinPairs({String seedPackId = defaultSeedPackId}) {
    final hidden = _userDb.select(
      '''
      SELECT seed_pair_id
      FROM seed_word_overrides
      WHERE seed_pack_id = ? AND action = 'hide'
      ''',
      [seedPackId],
    );
    if (hidden.isEmpty) return 0;
    final seedIds = _seedIdSet(seedPackId);
    return hidden.where((r) => seedIds.contains(r['seed_pair_id'])).length;
  }

  // ---------------------------------------------------------------
  // Kullanıcı çiftleri
  // ---------------------------------------------------------------

  void addUserPair(
    WordPair pair, {
    String userPackId = defaultUserPackId,
    String userPackName = 'Özel Kelimeler',
  }) {
    final validated = _validate(pair.mainWord, pair.spyWord, pair.tag);
    final now = DateTime.now().millisecondsSinceEpoch;
    // Paket + çift tek işlemde: ikinci ifade düşerse paket de geri alınır.
    transaction(() {
      _ensureUserPack(userPackId, name: userPackName);
      _userDb.execute(
        '''
        INSERT INTO user_word_pairs (
          id, pack_id, main_word, spy_word, main_norm, tag, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          pair.id,
          userPackId,
          validated.main,
          validated.spy,
          validated.mainNorm,
          validated.tag,
          now,
          now,
        ],
      );
    });
  }

  void updateUserPair(WordPair pair) {
    final validated = _validate(pair.mainWord, pair.spyWord, pair.tag);
    final now = DateTime.now().millisecondsSinceEpoch;
    _userDb.execute(
      '''
      UPDATE user_word_pairs
      SET main_word = ?, spy_word = ?, main_norm = ?, tag = ?, updated_at = ?
      WHERE id = ?
      ''',
      [
        validated.main,
        validated.spy,
        validated.mainNorm,
        validated.tag,
        now,
        pair.id,
      ],
    );
  }

  void deleteUserPair(String pairId) {
    _userDb.execute('DELETE FROM user_word_pairs WHERE id = ?', [pairId]);
  }

  /// Birden çok kullanıcı çiftini TEK işlemde siler (ya hepsi ya hiçbiri).
  void deleteUserPairs(Iterable<String> pairIds) {
    transaction(() {
      for (final id in pairIds) {
        deleteUserPair(id);
      }
    });
  }

  // ---------------------------------------------------------------
  // Dahili (seed) çiftler üzerindeki kullanıcı değişiklikleri
  // ---------------------------------------------------------------

  void editSeedPair(
    WordPair pair, {
    String seedPackId = defaultSeedPackId,
  }) {
    if (!seedPairExistsById(pair.id, seedPackId: seedPackId)) {
      throw ArgumentError('Dahili çift bulunamadı.');
    }
    final validated = _validate(pair.mainWord, pair.spyWord, pair.tag);
    if (_matchesOriginalSeed(pair.id, validated.main, validated.spy, validated.tag)) {
      _deleteSeedOverride(pair.id);
      return;
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    _userDb.execute(
      '''
      INSERT INTO seed_word_overrides (
        seed_pair_id, seed_pack_id, action, main_word, spy_word, main_norm, tag, updated_at
      ) VALUES (?, ?, 'edit', ?, ?, ?, ?, ?)
      ON CONFLICT(seed_pair_id) DO UPDATE SET
        seed_pack_id = excluded.seed_pack_id,
        action       = 'edit',
        main_word    = excluded.main_word,
        spy_word     = excluded.spy_word,
        main_norm    = excluded.main_norm,
        tag          = excluded.tag,
        updated_at   = excluded.updated_at
      ''',
      [
        pair.id,
        seedPackId,
        validated.main,
        validated.spy,
        validated.mainNorm,
        validated.tag,
        now,
      ],
    );
  }

  /// Dahili çifti gizler. Seed'de olmayan bir kimlik için sahipsiz kayıt
  /// OLUŞTURMAZ; uygulandıysa true döner.
  bool hideSeedPair(
    String seedPairId, {
    String seedPackId = defaultSeedPackId,
  }) {
    if (!seedPairExistsById(seedPairId, seedPackId: seedPackId)) return false;
    final now = DateTime.now().millisecondsSinceEpoch;
    _userDb.execute(
      '''
      INSERT INTO seed_word_overrides (
        seed_pair_id, seed_pack_id, action, main_word, spy_word, main_norm, tag, updated_at
      ) VALUES (?, ?, 'hide', NULL, NULL, NULL, NULL, ?)
      ON CONFLICT(seed_pair_id) DO UPDATE SET
        seed_pack_id = excluded.seed_pack_id,
        action       = 'hide',
        main_word    = NULL,
        spy_word     = NULL,
        main_norm    = NULL,
        tag          = NULL,
        updated_at   = excluded.updated_at
      ''',
      [seedPairId, seedPackId, now],
    );
    return true;
  }

  /// Birden çok dahili çifti TEK işlemde gizler (ya hepsi ya hiçbiri).
  /// Gizlenen çift sayısını döndürür.
  int hideSeedPairs(
    Iterable<String> seedPairIds, {
    String seedPackId = defaultSeedPackId,
  }) {
    return transaction(() {
      var count = 0;
      for (final id in seedPairIds) {
        if (hideSeedPair(id, seedPackId: seedPackId)) count++;
      }
      return count;
    });
  }

  /// Snackbar "GERİ AL" için: orijinal dahili kayda eşitse override'ı siler,
  /// silinmeden önce düzenlenmişse düzenlenmiş hâlini geri yazar.
  void restoreSeedPair(
    WordPair pair, {
    String seedPackId = defaultSeedPackId,
  }) {
    editSeedPair(pair, seedPackId: seedPackId);
  }

  void resetLibrary({
    String seedPackId = defaultSeedPackId,
    String userPackId = defaultUserPackId,
  }) {
    transaction(() {
      _userDb.execute(
        'DELETE FROM seed_word_overrides WHERE seed_pack_id = ?',
        [seedPackId],
      );
      _userDb.execute(
        'DELETE FROM user_word_pairs WHERE pack_id = ?',
        [userPackId],
      );
    });
  }

  void restoreHiddenSeedPairs({String seedPackId = defaultSeedPackId}) {
    _userDb.execute(
      '''
      DELETE FROM seed_word_overrides
      WHERE seed_pack_id = ? AND action = 'hide'
      ''',
      [seedPackId],
    );
  }

  /// Gizlenmiş bir standart çiftin `seed_pair_id` değerini ana/siyah kelimeyle bulur.
  String? findHiddenSeedPairId(
    String mainWord,
    String spyWord, {
    String seedPackId = defaultSeedPackId,
  }) {
    final mainNorm = normalizeTr(mainWord);
    final spyNorm = normalizeTr(spyWord);
    final candidates = _seedDb.select(
      '''
      SELECT id, spy_word
      FROM word_pairs
      WHERE pack_id = ? AND main_norm = ?
      ''',
      [seedPackId, mainNorm],
    );
    for (final row in candidates) {
      if (normalizeTr(row['spy_word'] as String) != spyNorm) continue;
      final id = row['id'] as String;
      final override = _userDb.select(
        '''
        SELECT 1
        FROM seed_word_overrides
        WHERE seed_pair_id = ? AND seed_pack_id = ? AND action = 'hide'
        LIMIT 1
        ''',
        [id, seedPackId],
      );
      if (override.isNotEmpty) return id;
    }
    return null;
  }

  /// Çiftin standart `seed.db` içinde tanımlı olup olmadığını kontrol eder.
  bool hasSeedPair(
    String mainWord,
    String spyWord, {
    String seedPackId = defaultSeedPackId,
  }) {
    final mainNorm = normalizeTr(mainWord);
    final spyNorm = normalizeTr(spyWord);
    final candidates = _seedDb.select(
      'SELECT spy_word FROM word_pairs WHERE pack_id = ? AND main_norm = ?',
      [seedPackId, mainNorm],
    );
    return candidates.any(
      (row) => normalizeTr(row['spy_word'] as String) == spyNorm,
    );
  }

  bool seedPairExistsById(
    String seedPairId, {
    String seedPackId = defaultSeedPackId,
  }) {
    final rows = _seedDb.select(
      'SELECT 1 FROM word_pairs WHERE id = ? AND pack_id = ? LIMIT 1',
      [seedPairId, seedPackId],
    );
    return rows.isNotEmpty;
  }

  /// Tek bir gizlenmiş standart çifti geri yükler.
  void restoreHiddenSeedPair(
    String seedPairId, {
    String seedPackId = defaultSeedPackId,
  }) {
    _userDb.execute(
      '''
      DELETE FROM seed_word_overrides
      WHERE seed_pair_id = ? AND seed_pack_id = ? AND action = 'hide'
      ''',
      [seedPairId, seedPackId],
    );
  }

  // ---------------------------------------------------------------
  // Seed bakımı: kimlik göçü ve sahipsiz kayıt temizliği
  // ---------------------------------------------------------------

  /// Seed güncellemesi sonrası bakım. Açılışta bir kez çalıştırılır; tekrar
  /// çalıştırmak zararsızdır (idempotent).
  ({int remapped, int pruned}) runMaintenance({
    String seedPackId = defaultSeedPackId,
  }) {
    final remapped = remapLegacySeedIds(seedPackId: seedPackId);
    final pruned = pruneOrphanOverrides(seedPackId: seedPackId);
    return (remapped: remapped, pruned: pruned);
  }

  /// Eski sıra numaralı kimlikleri (`builtin_default:0042`) seed'in
  /// `legacy_id` sütunu üzerinden yeni, içerikten türeyen kimliklere çevirir.
  /// Böylece sürüm yükseltmesi kullanıcının gizle/düzenle kayıtlarını korur.
  int remapLegacySeedIds({String seedPackId = defaultSeedPackId}) {
    if (!_seedHasLegacyId) return 0;
    return transaction(() {
      final ids = _userDb
          .select(
            'SELECT seed_pair_id FROM seed_word_overrides WHERE seed_pack_id = ?',
            [seedPackId],
          )
          .map((r) => r['seed_pair_id'] as String)
          .toList();
      if (ids.isEmpty) return 0;

      final seedIds = _seedIdSet(seedPackId);
      var changed = 0;
      for (final oldId in ids) {
        if (seedIds.contains(oldId)) continue;
        final match = _seedDb.select(
          'SELECT id FROM word_pairs WHERE pack_id = ? AND legacy_id = ? LIMIT 1',
          [seedPackId, oldId],
        );
        if (match.isEmpty) continue;
        final newId = match.first['id'] as String;
        final clash = _userDb.select(
          'SELECT 1 FROM seed_word_overrides WHERE seed_pair_id = ?',
          [newId],
        );
        if (clash.isEmpty) {
          _userDb.execute(
            'UPDATE seed_word_overrides SET seed_pair_id = ? WHERE seed_pair_id = ?',
            [newId, oldId],
          );
        } else {
          _deleteSeedOverride(oldId);
        }
        changed++;
      }
      return changed;
    });
  }

  /// Seed'de artık var olmayan çiftlere ait override kayıtlarını siler.
  /// Seed okunamıyor ya da boşsa HİÇBİR ŞEY silmez (kullanıcı verisini korur).
  int pruneOrphanOverrides({String seedPackId = defaultSeedPackId}) {
    final seedIds = _seedIdSet(seedPackId);
    if (seedIds.isEmpty) return 0;
    return transaction(() {
      final rows = _userDb.select(
        'SELECT seed_pair_id FROM seed_word_overrides WHERE seed_pack_id = ?',
        [seedPackId],
      );
      var deleted = 0;
      for (final row in rows) {
        final id = row['seed_pair_id'] as String;
        if (!seedIds.contains(id)) {
          _deleteSeedOverride(id);
          deleted++;
        }
      }
      return deleted;
    });
  }

  // ---------------------------------------------------------------
  // Ayarlar
  // ---------------------------------------------------------------

  String? getSetting(String key) {
    final rows = _userDb.select(
      'SELECT value FROM app_settings WHERE key = ?',
      [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  void setSetting(String key, String value) {
    _userDb.execute(
      '''
      INSERT INTO app_settings (key, value) VALUES (?, ?)
      ON CONFLICT(key) DO UPDATE SET value = excluded.value
      ''',
      [key, value],
    );
  }

  // ---------------------------------------------------------------
  // İç yardımcılar
  // ---------------------------------------------------------------

  Set<String> _seedIdSet(String seedPackId) {
    return _seedDb
        .select('SELECT id FROM word_pairs WHERE pack_id = ?', [seedPackId])
        .map((r) => r['id'] as String)
        .toSet();
  }

  void _ensureUserPack(String packId, {required String name}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _userDb.execute(
      '''
      INSERT OR IGNORE INTO user_word_packs (id, name, description, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?)
      ''',
      [packId, name, 'Kullanıcının eklediği özel kelime çiftleri', now, now],
    );
  }

  void _deleteSeedOverride(String seedPairId) {
    _userDb.execute(
      'DELETE FROM seed_word_overrides WHERE seed_pair_id = ?',
      [seedPairId],
    );
  }

  bool _matchesOriginalSeed(
    String pairId,
    String main,
    String spy,
    String tag,
  ) {
    final rows = _seedDb.select(
      'SELECT main_word, spy_word, tag FROM word_pairs WHERE id = ?',
      [pairId],
    );
    if (rows.isEmpty) return false;
    final row = rows.first;
    return row['main_word'] as String == main &&
        row['spy_word'] as String == spy &&
        normalizeTag((row['tag'] as String?) ?? defaultWordTag) == tag;
  }

  ({String main, String spy, String mainNorm, String tag}) _validate(
    String rawMain,
    String rawSpy,
    String rawTag,
  ) {
    final main = rawMain.trim();
    final spy = rawSpy.trim();
    if (main.isEmpty || spy.isEmpty) {
      throw ArgumentError('Ana kelime ve siyah kelime boş olamaz.');
    }
    final mainNorm = normalizeTr(main);
    if (mainNorm == normalizeTr(spy)) {
      throw ArgumentError('Ana kelime ile siyah kelime aynı olamaz ("$main").');
    }
    return (
      main: main,
      spy: spy,
      mainNorm: mainNorm,
      tag: normalizeTag(rawTag),
    );
  }

  bool _asBool(Object? value) => value == true || value == 1;
}
