import '../models/word_pair.dart';
import 'spy_distribution.dart';

WordPair pickNextWordPair(List<WordPair> pool, Set<String> usedPairIds) {
  if (pool.isEmpty) {
    throw StateError(
      'Kelime havuzu boş. Kelime kütüphanesine en az bir çift ekleyin.',
    );
  }

  var available = pool.where((p) => !usedPairIds.contains(p.id)).toList();
  if (available.isEmpty) {
    available = pool; // döngüsel havuz
  }

  final shuffled = shuffleList(available);
  return shuffled.first;
}