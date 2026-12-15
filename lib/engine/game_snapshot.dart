// game_snapshot.dart
// -----------------------------------------------------------------------
// Aktif oyunun diske yazılacak anlık görüntüsü (tek bir JSON belgesi).
//
// Kurallar:
//  - UI'ya özgü durum (ör. "kart açık mı") KAYDEDİLMEZ. Geri yüklenince
//    oyun, kart dağıtımında her zaman devir ("telefonu X'e verin") ekranından
//    başlar; yani başkasının kartı yanlışlıkla görünmez.
//  - Sürüm uyuşmazlığı ya da bozuk veri çökme yerine null döner; çağıran
//    kaydı silip temiz başlar.
//  - İçerik gizli rolleri düz metin barındırır: log'a yazmayın.

import 'dart:convert';

const int snapshotSchemaVersion = 1;

class GameSnapshot {
  final int version;
  final int savedAtMs;

  /// GameEngine.toJson() çıktısı.
  final Map<String, dynamic> engine;

  /// Sağlayıcı düzeyi durum.
  final String spyMode;
  final bool isDiscussionRoundComplete;
  final bool statsRecorded;

  const GameSnapshot({
    this.version = snapshotSchemaVersion,
    required this.savedAtMs,
    required this.engine,
    required this.spyMode,
    required this.isDiscussionRoundComplete,
    required this.statsRecorded,
  });

  String encode() => jsonEncode({
        'v': version,
        'savedAt': savedAtMs,
        'engine': engine,
        'spyMode': spyMode,
        'discussionDone': isDiscussionRoundComplete,
        'statsRecorded': statsRecorded,
      });

  /// Ham metni çözer. Geçersiz, bozuk ya da farklı sürümse null döner.
  static GameSnapshot? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['v'] != snapshotSchemaVersion) return null;
      final engine = map['engine'];
      if (engine is! Map<String, dynamic> ||
          engine['players'] is! List ||
          engine['rounds'] is! List) {
        return null;
      }
      return GameSnapshot(
        savedAtMs: (map['savedAt'] as num).toInt(),
        engine: engine,
        spyMode: map['spyMode'] as String,
        isDiscussionRoundComplete: (map['discussionDone'] as bool?) ?? false,
        statsRecorded: (map['statsRecorded'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  // --- "Yarım kalan oyun" diyaloğu için özet ---
  List<String> get playerNames => (engine['players'] as List<dynamic>)
      .map((p) => (p as Map<String, dynamic>)['name'] as String)
      .toList();

  int get roundNumber {
    final rounds = engine['rounds'] as List<dynamic>;
    if (rounds.isEmpty) return 0;
    return ((rounds.last as Map<String, dynamic>)['roundNumber'] as num).toInt();
  }
}