// Tek bir kelime çifti (Ana Kelime + Siyah Kelime), etiket ve Türkçe normalizasyon.

const String defaultWordTag = 'genel';
const String defaultSeedPackId = 'builtin_default';
const String defaultUserPackId = 'user_default';

class WordPair {
  final String id;
  final String mainWord; // Ana Kart kelimesi (masumlara verilir)
  final String spyWord; // Siyah Kart kelimesi (farklı ama çağrışımlı kelime)
  final String tag; // Genel etiket anahtarı ('yemek', 'yer', 'esya' vb.)

  /// true: uygulamayla gelen dahili çift, false: kullanıcının eklediği çift.
  final bool isBuiltin;

  const WordPair({
    required this.id,
    required this.mainWord,
    required this.spyWord,
    this.tag = defaultWordTag,
    this.isBuiltin = false,
  });

  /// Çiftin kararlı kimliği: normalize edilmiş "ana|siyah".
  String get key => pairKey(mainWord, spyWord);

  /// Etiket dahil kararlı kimlik: normalize edilmiş "ana|siyah|etiket".
  String get taggedKey =>
      '${normalizeTr(mainWord)}|${normalizeTr(spyWord)}|${normalizeTag(tag)}';

  WordPair copyWith({
    String? id,
    String? mainWord,
    String? spyWord,
    String? tag,
    bool? isBuiltin,
  }) =>
      WordPair(
        id: id ?? this.id,
        mainWord: mainWord ?? this.mainWord,
        spyWord: spyWord ?? this.spyWord,
        tag: tag ?? this.tag,
        isBuiltin: isBuiltin ?? this.isBuiltin,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'main': mainWord,
        'spy': spyWord,
        'tag': tag,
        'builtin': isBuiltin,
      };

  factory WordPair.fromJson(Map<String, dynamic> json) => WordPair(
        id: json['id'] as String,
        mainWord: (json['main'] ?? json['mainWord']) as String,
        spyWord: (json['spy'] ?? json['spyWord']) as String,
        tag: normalizeTag((json['tag'] as String?) ?? defaultWordTag),
        isBuiltin: (json['builtin'] as bool?) ?? false,
      );
}

/// Türkçe büyük/küçük harf dönüşümünde 'İ/i' ve 'I/ı' ayrımını korur.
String normalizeTr(String word) {
  var w = word.trim().replaceAll(RegExp(r'\s+'), ' ');
  w = w.replaceAll('I\u0307', 'i').replaceAll('İ', 'i').replaceAll('I', 'ı');
  return w.toLowerCase().replaceAll('\u0307', '');
}

/// Etiket anahtarını temizler; boş gelirse 'genel' döndürür.
String normalizeTag(String tag) {
  final cleaned = normalizeTr(tag);
  return cleaned.isEmpty ? defaultWordTag : cleaned;
}

/// Normalize edilmiş, sıralı ("ana|siyah") çift anahtarı.
String pairKey(String mainWord, String spyWord) =>
    '${normalizeTr(mainWord)}|${normalizeTr(spyWord)}';

int _pairCounter = 0;

String _generatePairId() {
  _pairCounter += 1;
  final rand =
      (DateTime.now().microsecondsSinceEpoch % 1000000).toRadixString(36);
  final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  return 'u_${ts}_${_pairCounter}_$rand';
}

/// Yeni bir WordPair oluşturur. mainWord ve spyWord aynı olamaz.
WordPair createWordPair(
  String mainWord,
  String spyWord, {
  String? id,
  String tag = defaultWordTag,
  bool isBuiltin = false,
}) {
  final main = mainWord.trim();
  final spy = spyWord.trim();
  if (main.isEmpty || spy.isEmpty) {
    throw ArgumentError('Ana kelime ve siyah kelime boş olamaz.');
  }
  if (normalizeTr(main) == normalizeTr(spy)) {
    throw ArgumentError(
      'Ana kelime ile siyah kelime aynı olamaz ("$main").',
    );
  }
  return WordPair(
    id: id ?? _generatePairId(),
    mainWord: main,
    spyWord: spy,
    tag: normalizeTag(tag),
    isBuiltin: isBuiltin,
  );
}