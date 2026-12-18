// "Kelimeyi şikayet et" kaydı.

import 'word_pair.dart';

const List<String> kReportReasons = [
  'Uygunsuz / rahatsız edici',
  'Kelimeler birbirine yakın değil',
  'Çok kolay ya da çok zor',
  'Yazım hatası',
  'Diğer',
];

class WordReport {
  final String pairKey;
  final String? pairId; // Eski kayıtlarda null olabilir
  final String mainWord;
  final String spyWord;
  final String tag;
  final bool? isBuiltin; // Eski kayıtlarda null olabilir
  final String reason;
  final String note;
  final int createdAtMs;
  final bool removedFromLibrary;

  const WordReport({
    required this.pairKey,
    this.pairId,
    required this.mainWord,
    required this.spyWord,
    this.tag = defaultWordTag,
    this.isBuiltin,
    required this.reason,
    this.note = '',
    required this.createdAtMs,
    this.removedFromLibrary = false,
  });

  WordReport copyWith({
    bool? removedFromLibrary,
  }) =>
      WordReport(
        pairKey: pairKey,
        pairId: pairId,
        mainWord: mainWord,
        spyWord: spyWord,
        tag: tag,
        isBuiltin: isBuiltin,
        reason: reason,
        note: note,
        createdAtMs: createdAtMs,
        removedFromLibrary: removedFromLibrary ?? this.removedFromLibrary,
      );

  Map<String, dynamic> toJson() => {
        'key': pairKey,
        if (pairId != null) 'pairId': pairId,
        'main': mainWord,
        'spy': spyWord,
        'tag': tag,
        if (isBuiltin != null) 'builtin': isBuiltin,
        'reason': reason,
        'note': note,
        'at': createdAtMs,
        'removed': removedFromLibrary,
      };

  factory WordReport.fromJson(Map<String, dynamic> json) => WordReport(
        pairKey: json['key'] as String,
        pairId: json['pairId'] as String?,
        mainWord: json['main'] as String,
        spyWord: json['spy'] as String,
        tag: normalizeTag((json['tag'] as String?) ?? defaultWordTag),
        isBuiltin: json['builtin'] as bool?,
        reason: json['reason'] as String,
        note: (json['note'] as String?) ?? '',
        createdAtMs: (json['at'] as num).toInt(),
        removedFromLibrary: (json['removed'] as bool?) ?? false,
      );

  String toMailBody() {
    final b = StringBuffer()
      ..writeln('Kelime çifti: $mainWord → $spyWord')
      ..writeln('Etiket: $tag')
      ..writeln('Sebep: $reason');
    if (note.trim().isNotEmpty) b.writeln('Not: ${note.trim()}');
    b.writeln('Kütüphaneden kaldırıldı: ${removedFromLibrary ? "evet" : "hayır"}');
    return b.toString();
  }
}