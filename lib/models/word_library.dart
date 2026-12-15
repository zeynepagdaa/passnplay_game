// TEK kelime kütüphanesi:
// Etkin kütüphane = dahili liste - silinen dahili çiftler + kullanıcı çiftleri.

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
  late final List<WordPair> _builtin;
  final Set<String> _removedBuiltinKeys;
  final List<WordPair> _userPairs;
  List<WordPair>? _cache;

  WordLibrary({
    required List<List<String>> builtinSource,
    Set<String>? removedBuiltinKeys,
    List<WordPair>? userPairs,
  })  : _removedBuiltinKeys = removedBuiltinKeys ?? <String>{},
        _userPairs = userPairs ?? <WordPair>[] {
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
    return _cache ??= List.unmodifiable([
      ..._builtin.where((p) => !_removedBuiltinKeys.contains(p.key)),
      ..._userPairs,
    ]);
  }

  int get length => pairs.length;
  int get builtinTotal => _builtin.length;
  int get removedBuiltinCount => _removedBuiltinKeys.length;
  int get userPairCount => _userPairs.length;
  bool get isModified => _removedBuiltinKeys.isNotEmpty || _userPairs.isNotEmpty;

  void _invalidate() => _cache = null;

  // --- Doğrulama ve çakışma ---
  static String _unordered(String a, String b) =>
      (a.compareTo(b) <= 0) ? '$a|$b' : '$b|$a';

  WordPair? findConflict(String mainWord, String spyWord, {String? ignoreId}) {
    final m = normalizeTr(mainWord);
    final s = normalizeTr(spyWord);
    final un = _unordered(m, s);
    for (final p in pairs) {
      if (p.id == ignoreId) continue;
      final pm = normalizeTr(p.mainWord);
      final ps = normalizeTr(p.spyWord);
      if (pm == m || _unordered(pm, ps) == un) return p;
    }
    return null;
  }

  String? validate(String mainWord, String spyWord, {String? ignoreId}) {
    final main = mainWord.trim();
    final spy = spyWord.trim();
    if (main.isEmpty || spy.isEmpty) return 'Her iki kelimeyi de yazın.';
    if (main.length > maxWordLength || spy.length > maxWordLength) {
      return 'Kelimeler en fazla $maxWordLength karakter olabilir.';
    }
    if (normalizeTr(main) == normalizeTr(spy)) {
      return 'Ana kelime ile siyah kelime aynı olamaz.';
    }
    final conflict = findConflict(main, spy, ignoreId: ignoreId);
    if (conflict != null) {
      return 'Kütüphanede zaten var: "${conflict.mainWord} → ${conflict.spyWord}".';
    }
    return null;
  }

  // --- Değiştirme ---
  String? addPair(String mainWord, String spyWord) {
    final error = validate(mainWord, spyWord);
    if (error != null) return error;
    _userPairs.add(createWordPair(mainWord, spyWord));
    _invalidate();
    return null;
  }

  String? replacePair(String id, String mainWord, String spyWord) {
    final existing = _findById(id);
    if (existing == null) return 'Çift bulunamadı.';
    final error = validate(mainWord, spyWord, ignoreId: id);
    if (error != null) return error;

    final replacement = createWordPair(mainWord, spyWord);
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
    final existing = _findById(id);
    if (existing == null) return null;
    if (existing.isBuiltin) {
      _removedBuiltinKeys.add(existing.key);
    } else {
      _userPairs.removeWhere((p) => p.id == id);
    }
    _invalidate();
    return existing;
  }

  void restorePair(WordPair pair) {
    if (pair.isBuiltin) {
      _removedBuiltinKeys.remove(pair.key);
    } else if (!_userPairs.any((p) => p.id == pair.id)) {
      _userPairs.add(pair);
    }
    _invalidate();
  }

  WordPair? _findById(String id) {
    for (final p in pairs) {
      if (p.id == id) return p;
    }
    return null;
  }

  // --- Tekrar temizliği ---
  List<DuplicateEntry> findDuplicates() {
    final seenMain = <String, WordPair>{};
    final seenPair = <String, WordPair>{};
    final result = <DuplicateEntry>[];
    for (final p in pairs) {
      final m = normalizeTr(p.mainWord);
      final un = _unordered(m, normalizeTr(p.spyWord));
      final sameMain = seenMain[m];
      final samePair = seenPair[un];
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
        seenMain[m] = p;
        seenPair[un] = p;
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

  int importPairs(Iterable<List<String>> rows) {
    var added = 0;
    for (final row in rows) {
      if (row.length < 2) continue;
      if (addPair(row[0], row[1]) == null) added++;
    }
    return added;
  }
}