// TEK kelime kütüphanesi:
// SQLite modunda (WordLibrary.fromSnapshot) doğrudan seed.db + user.db birleşimini tutar.
// Yedek delta modunda dahili liste - silinen dahili çiftler + kullanıcı çiftleri olarak çalışır.

import 'word_pair.dart';

const int maxWordLength = 40;

class DuplicateEntry {
  final WordPair keep;
  final WordPair remove;
  final String reason;

  const DuplicateEntry({
    required this.keep,
    required this.remove,
    required this.reason,
  });
}

class WordLibrary {
  final bool _isSnapshot;
  late final List<WordPair> _builtin;
  final Set<String> _removedBuiltinKeys;
  final List<WordPair> _userPairs;

  final List<WordPair> _snapshotPairs;
  int _snapshotBuiltinTotal;
  int _snapshotRemovedBuiltinCount;
  int _snapshotUserPairCount;

  List<WordPair>? _cache;

  WordLibrary({
    required List<List<String>> builtinSource,
    Set<String>? removedBuiltinKeys,
    List<WordPair>? userPairs,
  })  : _isSnapshot = false,
        _removedBuiltinKeys = removedBuiltinKeys ?? <String>{},
        _userPairs = userPairs ?? <WordPair>[],
        _snapshotPairs = <WordPair>[],
        _snapshotBuiltinTotal = 0,
        _snapshotRemovedBuiltinCount = 0,
        _snapshotUserPairCount = 0 {
    final seen = <String>{};
    final built = <WordPair>[];
    for (final row in builtinSource) {
      if (row.length < 2) continue;
      try {
        final key = pairKey(row[0], row[1]);
        if (!seen.add(key)) continue;
        built.add(createWordPair(row[0], row[1], id: 'b:$key', isBuiltin: true));
      } on ArgumentError {
        continue;
      }
    }
    _builtin = built;
  }

  /// `WordRepository` üzerinden yüklenen birleşik listeden kütüphane kurar.
  WordLibrary.fromSnapshot({
    required List<WordPair> pairs,
    required int builtinTotal,
    required int removedBuiltinCount,
    required int userPairCount,
  })  : _isSnapshot = true,
        _removedBuiltinKeys = <String>{},
        _userPairs = <WordPair>[],
        _snapshotPairs = List<WordPair>.from(pairs),
        _snapshotBuiltinTotal = builtinTotal,
        _snapshotRemovedBuiltinCount = removedBuiltinCount,
        _snapshotUserPairCount = userPairCount {
    _builtin = const <WordPair>[];
  }

  /// Kaydedilmiş delta JSON'ından kütüphane kurar. Bozuk kayıtları atlar.
  factory WordLibrary.fromJson(
    Map<String, dynamic> json, {
    required List<List<String>> builtinSource,
  }) {
    final removed = <String>{};
    final rawRemoved = json['removed'];
    if (rawRemoved is List) {
      for (final k in rawRemoved) {
        if (k is String) removed.add(k);
      }
    }
    final added = <WordPair>[];
    final rawAdded = json['added'];
    if (rawAdded is List) {
      for (final item in rawAdded) {
        try {
          added.add(WordPair.fromJson(item as Map<String, dynamic>));
        } catch (_) {
          continue;
        }
      }
    }
    return WordLibrary(
      builtinSource: builtinSource,
      removedBuiltinKeys: removed,
      userPairs: added,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'removed': _removedBuiltinKeys.toList(),
        'added': _userPairs.map((p) => p.toJson()).toList(),
      };

  // --- Okuma ---
  List<WordPair> get pairs {
    if (_isSnapshot) {
      return _cache ??= List.unmodifiable(_snapshotPairs);
    }
    return _cache ??= List.unmodifiable([
      ..._builtin.where((p) => !_removedBuiltinKeys.contains(p.key)),
      ..._userPairs,
    ]);
  }

  int get length => pairs.length;
  int get builtinTotal => _isSnapshot ? _snapshotBuiltinTotal : _builtin.length;
  int get removedBuiltinCount =>
      _isSnapshot ? _snapshotRemovedBuiltinCount : _removedBuiltinKeys.length;
  int get userPairCount =>
      _isSnapshot ? _snapshotUserPairCount : _userPairs.length;
  bool get isModified => removedBuiltinCount > 0 || userPairCount > 0;

  void _invalidate() => _cache = null;

  WordPair? findById(String id) {
    for (final p in pairs) {
      if (p.id == id) return p;
    }
    return null;
  }

  // --- Doğrulama ve etiket duyarlı çakışma kontrolü ---
  static String _unordered(String a, String b) =>
      (a.compareTo(b) <= 0) ? '$a|$b' : '$b|$a';

  WordPair? findConflict(
    String mainWord,
    String spyWord, {
    String tag = defaultWordTag,
    String? ignoreId,
  }) {
    final m = normalizeTr(mainWord);
    final s = normalizeTr(spyWord);
    final t = normalizeTag(tag);
    final un = _unordered(m, s);

    for (final p in pairs) {
      if (p.id == ignoreId) continue;
      if (normalizeTag(p.tag) != t) continue;
      final pm = normalizeTr(p.mainWord);
      final ps = normalizeTr(p.spyWord);
      if (pm == m || _unordered(pm, ps) == un) return p;
    }
    return null;
  }

  String? validate(
    String mainWord,
    String spyWord, {
    String tag = defaultWordTag,
    String? ignoreId,
  }) {
    final main = mainWord.trim();
    final spy = spyWord.trim();
    final effectiveTag = normalizeTag(tag);

    if (main.isEmpty || spy.isEmpty) return 'Her iki kelimeyi de yazın.';
    if (main.length > maxWordLength || spy.length > maxWordLength) {
      return 'Kelimeler en fazla $maxWordLength karakter olabilir.';
    }
    if (normalizeTr(main) == normalizeTr(spy)) {
      return 'Ana kelime ile siyah kelime aynı olamaz.';
    }
    final conflict = findConflict(
      main,
      spy,
      tag: effectiveTag,
      ignoreId: ignoreId,
    );
    if (conflict != null) {
      if (conflict.isBuiltin) {
        return 'Bu kelime veya çift standart pakette zaten var.';
      }
      return 'Bu etikette zaten var: "${conflict.mainWord} → ${conflict.spyWord}".';
    }
    return null;
  }
  // --- Değiştirme (bellek içi / yedek mod) ---
  String? addPair(
    String mainWord,
    String spyWord, {
    String tag = defaultWordTag,
  }) {
    final effectiveTag = normalizeTag(tag);
    final error = validate(mainWord, spyWord, tag: effectiveTag);
    if (error != null) return error;

    final created = createWordPair(mainWord, spyWord, tag: effectiveTag);
    if (_isSnapshot) {
      _snapshotPairs.add(created);
      _snapshotUserPairCount++;
    } else {
      _userPairs.add(created);
    }
    _invalidate();
    return null;
  }

  String? replacePair(
    String id,
    String mainWord,
    String spyWord, {
    String? tag,
  }) {
    final existing = findById(id);
    if (existing == null) return 'Çift bulunamadı.';
    final effectiveTag = normalizeTag(tag ?? existing.tag);
    final error = validate(mainWord, spyWord, tag: effectiveTag, ignoreId: id);
    if (error != null) return error;

    if (_isSnapshot) {
      final i = _snapshotPairs.indexWhere((p) => p.id == id);
      _snapshotPairs[i] = existing.copyWith(
        mainWord: mainWord.trim(),
        spyWord: spyWord.trim(),
        tag: effectiveTag,
      );
      _invalidate();
      return null;
    }

    final replacement = createWordPair(mainWord, spyWord, tag: effectiveTag);
    if (existing.isBuiltin) {
      _removedBuiltinKeys.add(existing.key);
      _userPairs.add(replacement);
    } else {
      final i = _userPairs.indexWhere((p) => p.id == id);
      _userPairs[i] = replacement;
    }
    _invalidate();
    return null;
  }

  WordPair? removePair(String id) {
    final existing = findById(id);
    if (existing == null) return null;

    if (_isSnapshot) {
      _snapshotPairs.removeWhere((p) => p.id == id);
      if (existing.isBuiltin) {
        _snapshotRemovedBuiltinCount++;
      } else if (_snapshotUserPairCount > 0) {
        _snapshotUserPairCount--;
      }
      _invalidate();
      return existing;
    }

    if (existing.isBuiltin) {
      _removedBuiltinKeys.add(existing.key);
    } else {
      _userPairs.removeWhere((p) => p.id == id);
    }
    _invalidate();
    return existing;
  }

  void restorePair(WordPair pair) {
    if (_isSnapshot) {
      if (findById(pair.id) != null) return;
      _snapshotPairs.add(pair);
      if (pair.isBuiltin && _snapshotRemovedBuiltinCount > 0) {
        _snapshotRemovedBuiltinCount--;
      } else if (!pair.isBuiltin) {
        _snapshotUserPairCount++;
      }
      _invalidate();
      return;
    }

    if (pair.isBuiltin) {
      _removedBuiltinKeys.remove(pair.key);
    } else if (!_userPairs.any((p) => p.id == pair.id)) {
      _userPairs.add(pair);
    }
    _invalidate();
  }

  // --- Etiket duyarlı tekrar temizliği ---
  List<DuplicateEntry> findDuplicates() {
    final seenMain = <String, WordPair>{};
    final seenPair = <String, WordPair>{};
    final result = <DuplicateEntry>[];
    for (final p in pairs) {
      final m = normalizeTr(p.mainWord);
      final t = normalizeTag(p.tag);
      final mainKey = '$t|$m';
      final pairKeyStr = '$t|${_unordered(m, normalizeTr(p.spyWord))}';

      final sameMain = seenMain[mainKey];
      final samePair = seenPair[pairKeyStr];
      if (sameMain != null) {
        result.add(DuplicateEntry(
          keep: sameMain,
          remove: p,
          reason: 'Aynı ana kelime',
        ));
      } else if (samePair != null) {
        result.add(DuplicateEntry(
          keep: samePair,
          remove: p,
          reason: 'Aynı çift (ters)',
        ));
      } else {
        seenMain[mainKey] = p;
        seenPair[pairKeyStr] = p;
      }
    }
    return result;
  }

  int removeDuplicates() {
    final dups = findDuplicates();
    for (final d in dups) {
      removePair(d.remove.id);
    }
    return dups.length;
  }

  // --- Toplu işlemler ---
  void resetToDefault() {
    _removedBuiltinKeys.clear();
    _userPairs.clear();
    _invalidate();
  }


  void restoreHiddenBuiltins() {
    _removedBuiltinKeys.clear();
    _invalidate();
    }

  bool restoreHiddenBuiltinByKey(String key) {
    final removed = _removedBuiltinKeys.remove(key);
    if (removed) _invalidate();
    return removed;
  }


  int importPairs(Iterable<List<String>> rows) {
    var added = 0;
    for (final row in rows) {
      if (row.length < 2) continue;
      final tag = row.length >= 3 ? row[2] : defaultWordTag;
      if (addPair(row[0], row[1], tag: tag) == null) added++;
    }
    return added;
  }
}