// "Kelimeyi şikayet et" kaydı.

const List<String> kReportReasons = [
  'Uygunsuz / rahatsız edici',
  'Kelimeler birbirine yakın değil',
  'Çok kolay ya da çok zor',
  'Yazım hatası',
  'Diğer',
];

class WordReport {
  final String pairKey;
  final String mainWord;
  final String spyWord;
  final String reason;
  final String note;
  final int createdAtMs;
  final bool removedFromLibrary;

  const WordReport({
    required this.pairKey,
    required this.mainWord,
    required this.spyWord,
    required this.reason,
    this.note = '',
    required this.createdAtMs,
    this.removedFromLibrary = false,
  });

  Map<String, dynamic> toJson() => {
        'key': pairKey,
        'main': mainWord,
        'spy': spyWord,
        'reason': reason,
        'note': note,
        'at': createdAtMs,
        'removed': removedFromLibrary,
      };

  factory WordReport.fromJson(Map<String, dynamic> json) => WordReport(
        pairKey: json['key'] as String,
        mainWord: json['main'] as String,
        spyWord: json['spy'] as String,
        reason: json['reason'] as String,
        note: (json['note'] as String?) ?? '',
        createdAtMs: (json['at'] as num).toInt(),
        removedFromLibrary: (json['removed'] as bool?) ?? false,
      );

  String toMailBody() {
    final b = StringBuffer()
      ..writeln('Kelime çifti: $mainWord → $spyWord')
      ..writeln('Sebep: $reason');
    if (note.trim().isNotEmpty) b.writeln('Not: ${note.trim()}');
    b.writeln('Kütüphaneden kaldırıldı: ${removedFromLibrary ? "evet" : "hayır"}');
    return b.toString();
  }
}