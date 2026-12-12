
// "Casus Sayısı Sınırı & Karma Mod" kuralının tek doğru kaynağı.
//
// KURALLAR:
//  - Üst sınır: maxSpies = (playerCount * 0.30).floor(), en az 1.
//  - Kullanıcı 1..maxSpies arasında bir casus sayısı seçer (varsayılan 1).
//    Sınır dışı değerler sessizce bu aralığa çekilir (clamp).
//  - Tek casus (1):
//      blackOnly -> Siyah, whiteOnly -> Beyaz, mixed/random -> rastgele.
//  - Birden fazla casus:
//      blackOnly -> hepsi Siyah, whiteOnly -> hepsi Beyaz,
//      mixed/random -> olabildiğince EŞİT bölünür (fark en fazla 1).
//      Tek sayıda casusta fazla kalan kart rastgele bir türe gider.
//
// n=6 için (6*0.30).floor() = 1 olduğundan çoklu casus ancak n>=7'de mümkündür.

import 'dart:math';
import '../models/card_assignment.dart';

const int minPlayers = 3;
const double defaultMaxSpyRatio = 0.3;
const int minSpyCount = 1;

enum SpyModePreference { blackOnly, whiteOnly, mixed, random }

class SpyDistribution {
  final int blackCount;
  final int whiteCount;
  int get total => blackCount + whiteCount;
  const SpyDistribution({required this.blackCount, required this.whiteCount});
}

final Random _rng = Random();

/// Verilen oyuncu sayısı için izin verilen MAKSİMUM toplam casus sayısı.
int getMaxSpyCount(int playerCount, {double maxSpyRatio = defaultMaxSpyRatio}) {
  if (playerCount < minPlayers) {
    throw ArgumentError(
        'Oyun en az $minPlayers oyuncu gerektirir (verilen: $playerCount).');
  }
  final rawCap = (playerCount * maxSpyRatio).floor();
  return max(minSpyCount, rawCap);
}

/// İstenen casus sayısını [1, maxSpies] aralığına çeker.
int clampSpyCount(
  int requested,
  int playerCount, {
  double maxSpyRatio = defaultMaxSpyRatio,
}) {
  final maxSpies = getMaxSpyCount(playerCount, maxSpyRatio: maxSpyRatio);
  return requested.clamp(minSpyCount, maxSpies);
}

/// Bir turluk casus dağılımını (kaç Siyah, kaç Beyaz) hesaplar.
/// Toplam casus sayısı ASLA getMaxSpyCount'u aşmaz ve en az 1'dir.
SpyDistribution calculateSpyDistribution(
  int playerCount, {
  int spyCount = minSpyCount,
  SpyModePreference preference = SpyModePreference.random,
  double maxSpyRatio = defaultMaxSpyRatio,
}) {
  final total = clampSpyCount(spyCount, playerCount, maxSpyRatio: maxSpyRatio);

  // --- Tek casus ---
  if (total == 1) {
    final type = _resolveSingleSpyType(preference);
    return type == CardType.black
        ? const SpyDistribution(blackCount: 1, whiteCount: 0)
        : const SpyDistribution(blackCount: 0, whiteCount: 1);
  }

  // --- Birden fazla casus ---
  switch (preference) {
    case SpyModePreference.blackOnly:
      return SpyDistribution(blackCount: total, whiteCount: 0);
    case SpyModePreference.whiteOnly:
      return SpyDistribution(blackCount: 0, whiteCount: total);
    case SpyModePreference.mixed:
    case SpyModePreference.random:
      return _balancedSplit(total);
  }
}

/// [total] >= 2 casusu Siyah/Beyaz arasında olabildiğince eşit böler.
/// Tek sayıda fazla kalan kart rastgele bir türe verilir.
SpyDistribution _balancedSplit(int total) {
  final half = total ~/ 2;
  final extra = total - half * 2; // 0 ya da 1
  final blackGetsExtra = _rng.nextBool();
  final black = half + (blackGetsExtra ? extra : 0);
  final white = total - black;
  return SpyDistribution(blackCount: black, whiteCount: white);
}

CardType _resolveSingleSpyType(SpyModePreference preference) {
  if (preference == SpyModePreference.blackOnly) return CardType.black;
  if (preference == SpyModePreference.whiteOnly) return CardType.white;
  return _rng.nextBool() ? CardType.black : CardType.white;
}

class SpyPlayerSelection {
  final List<String> blackCardPlayerIds;
  final List<String> whiteCardPlayerIds;
  const SpyPlayerSelection({
    required this.blackCardPlayerIds,
    required this.whiteCardPlayerIds,
  });
}

/// Oyuncu id listesinden, verilen dağılıma göre rastgele Siyah/Beyaz kart
/// sahiplerini seçer. Geri kalan herkes MAIN (masum) kart alır.
SpyPlayerSelection pickSpyPlayers(List<String> playerIds, SpyDistribution distribution) {
  final shuffled = shuffleList(playerIds);
  final blackCardPlayerIds = shuffled.sublist(0, distribution.blackCount);
  final whiteCardPlayerIds = shuffled.sublist(
    distribution.blackCount,
    distribution.blackCount + distribution.whiteCount,
  );
  return SpyPlayerSelection(
    blackCardPlayerIds: blackCardPlayerIds,
    whiteCardPlayerIds: whiteCardPlayerIds,
  );
}

/// Fisher-Yates shuffle — mutasyonsuz (yeni liste döner).
List<T> shuffleList<T>(List<T> input) {
  final arr = List<T>.from(input);
  for (var i = arr.length - 1; i > 0; i--) {
    final j = _rng.nextInt(i + 1);
    final tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
  }
  return arr;
}