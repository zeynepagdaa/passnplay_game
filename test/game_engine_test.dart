// test/game_engine_test.dart
// Çalıştırma:  flutter test
//
// Kapsam: casus dağılımı (%30 sınırı, eşit karma dağılım), tur sırası,
// kelime seçimi, Türkçe normalizasyon ve GameEngine state machine
// (beyaz kart kuralı, çoklu casus, eşit oyda yeniden oylama, puanlama).

import 'package:flutter_test/flutter_test.dart';

import 'package:casus_oyunu/engine/game_engine.dart';
import 'package:casus_oyunu/engine/spy_distribution.dart';
import 'package:casus_oyunu/engine/turn_order.dart';
import 'package:casus_oyunu/engine/word_selection.dart';
import 'package:casus_oyunu/models/card_assignment.dart';
import 'package:casus_oyunu/models/game_state.dart';
import 'package:casus_oyunu/models/player.dart';
import 'package:casus_oyunu/models/word_pack.dart';

// ---------------------------------------------------------------------
// Yardımcılar
// ---------------------------------------------------------------------

class Env {
  final GameEngine engine;
  final List<Player> players;
  Env(this.engine, this.players);

  RoundState get round => engine.getCurrentRound();

  List<String> idsOf(CardType type) => round.assignments
      .where((a) => a.cardType == type)
      .map((a) => a.playerId)
      .toList();

  int scoreOf(String id) => players.firstWhere((p) => p.id == id).score;
}

List<WordPair> _pool([int n = 30]) =>
    List.generate(n, (i) => createWordPair('Ana$i', 'Yan$i', 'test'));

Env newGame({
  int n = 5,
  int spyCount = 1,
  SpyMode mode = SpyMode.blackOnly,
  List<WordPair>? pool,
}) {
  final players = List.generate(n, (i) => createPlayer('P$i'));
  final engine = GameEngine(
    players,
    GameSettings(
      playerCount: n,
      spyMode: mode,
      spyCount: spyCount,
      selectedPackIds: const ['test'],
    ),
    pool ?? _pool(),
  );
  return Env(engine, players);
}

void dealAll(Env env) {
  while (env.round.phase == RoundPhase.dealing) {
    env.engine.confirmCardViewed(env.engine.getPlayerAwaitingCardView());
  }
}

/// Yeni tur başlatır, kartları dağıtır ve oylama fazına geçer.
void toVoting(Env env) {
  env.engine.startNewRound();
  dealAll(env);
  env.engine.proceedToVoting();
}

/// Hedef hariç aktif herkes [targetId]'ye oy verir; hedef de başka birine verir.
void everyoneVotes(Env env, String targetId) {
  final active = List<String>.from(env.round.activeOrder);
  for (final voter in active.where((id) => id != targetId)) {
    env.engine.submitVote(voter, targetId);
  }
  final other = active.firstWhere((id) => id != targetId);
  env.engine.submitVote(targetId, other);
}

/// Belirli bir oy dağılımını uygular: {oy veren: hedef}
void castVotes(Env env, Map<String, String> votes) {
  votes.forEach((voter, target) => env.engine.submitVote(voter, target));
}

void main() {
  // -------------------------------------------------------------------
  group('Casus sayısı sınırı (%30) ve dağılım', () {
    test('getMaxSpyCount = max(1, floor(n*0.30)); n<3 hata', () {
      for (var n = 3; n <= 40; n++) {
        final expected = (n * 0.3).floor() < 1 ? 1 : (n * 0.3).floor();
        expect(getMaxSpyCount(n), equals(expected), reason: 'n=$n');
      }
      expect(() => getMaxSpyCount(2), throwsArgumentError);
    });

    test('Bilinen sınırlar: 3-9 oyuncu için 1,1,1,1,2,2,2 ve 10 için 3', () {
      expect(getMaxSpyCount(3), equals(1));
      expect(getMaxSpyCount(6), equals(1)); // floor(1.8)
      expect(getMaxSpyCount(7), equals(2)); // floor(2.1)
      expect(getMaxSpyCount(10), equals(3));
      expect(getMaxSpyCount(20), equals(6));
    });

    test('Her n, spyCount ve mod için toplam = seçilen sayı ve sınırı aşmaz', () {
      for (var n = 3; n <= 30; n++) {
        final maxSpies = getMaxSpyCount(n);
        for (var k = 1; k <= maxSpies; k++) {
          for (final pref in SpyModePreference.values) {
            for (var trial = 0; trial < 20; trial++) {
              final d = calculateSpyDistribution(n, spyCount: k, preference: pref);
              expect(d.total, equals(k), reason: 'n=$n k=$k $pref');
              expect(d.total, lessThanOrEqualTo(maxSpies));
              expect(d.blackCount >= 0 && d.whiteCount >= 0, isTrue);
            }
          }
        }
      }
    });

    test('Sınır dışı istek aralığa çekilir: 0 -> 1, çok büyük -> üst sınır', () {
      expect(calculateSpyDistribution(10, spyCount: 0).total, equals(1));
      expect(calculateSpyDistribution(10, spyCount: -5).total, equals(1));
      expect(calculateSpyDistribution(10, spyCount: 99).total, equals(3));
      expect(calculateSpyDistribution(4, spyCount: 3).total, equals(1));
    });

    test('Tek casus: blackOnly hep Siyah, whiteOnly hep Beyaz', () {
      for (var i = 0; i < 50; i++) {
        final b = calculateSpyDistribution(8,
            spyCount: 1, preference: SpyModePreference.blackOnly);
        final w = calculateSpyDistribution(8,
            spyCount: 1, preference: SpyModePreference.whiteOnly);
        expect(b.blackCount, equals(1));
        expect(b.whiteCount, equals(0));
        expect(w.blackCount, equals(0));
        expect(w.whiteCount, equals(1));
      }
    });

    test('Tek casus + karma mod: rastgele (iki tür de görülür)', () {
      var sawBlack = false, sawWhite = false;
      for (var i = 0; i < 300; i++) {
        final d = calculateSpyDistribution(8,
            spyCount: 1, preference: SpyModePreference.mixed);
        if (d.blackCount == 1) sawBlack = true;
        if (d.whiteCount == 1) sawWhite = true;
      }
      expect(sawBlack, isTrue);
      expect(sawWhite, isTrue);
    });

    test('Çoklu casus + karma mod: olabildiğince eşit (fark <= 1, ikisi de >= 1)', () {
      for (var n = 7; n <= 30; n++) {
        for (var k = 2; k <= getMaxSpyCount(n); k++) {
          for (var i = 0; i < 40; i++) {
            final d = calculateSpyDistribution(n,
                spyCount: k, preference: SpyModePreference.mixed);
            expect((d.blackCount - d.whiteCount).abs(), lessThanOrEqualTo(1),
                reason: 'n=$n k=$k -> ${d.blackCount}/${d.whiteCount}');
            expect(d.blackCount, greaterThanOrEqualTo(1));
            expect(d.whiteCount, greaterThanOrEqualTo(1));
          }
        }
      }
    });

    test('Çoklu casus, çift sayı -> tam eşit (4 casus = 2 Siyah + 2 Beyaz)', () {
      for (var i = 0; i < 50; i++) {
        final d = calculateSpyDistribution(14,
            spyCount: 4, preference: SpyModePreference.mixed);
        expect(d.blackCount, equals(2));
        expect(d.whiteCount, equals(2));
      }
    });

    test('Çoklu casus, tek sayı -> fazla kart iki türe de gidebilir (2/1 ve 1/2)', () {
      final seen = <String>{};
      for (var i = 0; i < 300; i++) {
        final d = calculateSpyDistribution(10,
            spyCount: 3, preference: SpyModePreference.mixed);
        seen.add('${d.blackCount}/${d.whiteCount}');
      }
      expect(seen, unorderedEquals(['2/1', '1/2']));
    });

    test('Çoklu casus: blackOnly hepsi Siyah, whiteOnly hepsi Beyaz', () {
      final b = calculateSpyDistribution(10,
          spyCount: 3, preference: SpyModePreference.blackOnly);
      final w = calculateSpyDistribution(10,
          spyCount: 3, preference: SpyModePreference.whiteOnly);
      expect(b.blackCount, equals(3));
      expect(b.whiteCount, equals(0));
      expect(w.blackCount, equals(0));
      expect(w.whiteCount, equals(3));
    });

    test('Motor, seçilen casus sayısına ve karma dağılıma uyar', () {
      final env = newGame(n: 10, spyCount: 3, mode: SpyMode.mixed);
      env.engine.startNewRound();
      final black = env.idsOf(CardType.black).length;
      final white = env.idsOf(CardType.white).length;
      expect(black + white, equals(3));
      expect((black - white).abs(), lessThanOrEqualTo(1));
      expect(env.idsOf(CardType.main).length, equals(7));
    });
  });

  // -------------------------------------------------------------------
  group('Tur sırası', () {
    test('Tur 1: herkes tam bir kez yer alır', () {
      final ps = List.generate(6, (i) => createPlayer('P$i'));
      final order = getTurnOrder(1, ps);
      expect(order.length, equals(6));
      expect(order, unorderedEquals(ps.map((p) => p.id).toList()));
    });

    test('Tur >= 2: en düşük puandan başlar', () {
      final ps = List.generate(5, (i) => createPlayer('P$i'));
      final scores = [5, 1, 3, 0, 2];
      for (var i = 0; i < 5; i++) {
        ps[i].score = scores[i];
      }
      final order = getTurnOrder(2, ps);
      expect(order, equals([ps[3].id, ps[1].id, ps[4].id, ps[2].id, ps[0].id]));
    });

    test('Eşit puanda önceki turun sırası korunur', () {
      final ps = List.generate(4, (i) => createPlayer('P$i'));
      final prev = [ps[2].id, ps[0].id, ps[3].id, ps[1].id];
      final order = getTurnOrder(3, ps, previousTurnOrder: prev);
      expect(order, equals(prev)); // hepsi 0 puan
    });
  });

  // -------------------------------------------------------------------
  group('Kelime seçimi', () {
    test('Havuz tükenene kadar tekrar yok, sonra döngüsel devam eder', () {
      final pool = _pool(3);
      final used = <String>{};
      for (var i = 0; i < 3; i++) {
        used.add(pickNextWordPair(pool, used).id);
      }
      expect(used.length, equals(3));
      final again = pickNextWordPair(pool, used); // hata vermemeli
      expect(pool.map((p) => p.id), contains(again.id));
    });

    test('Boş havuz StateError fırlatır', () {
      expect(() => pickNextWordPair([], <String>{}), throwsStateError);
    });

    test('Birleşik havuz sadece seçili paketleri içerir', () {
      WordPack pack(String id, int n) => WordPack(
            id: id,
            name: id,
            isCustom: true,
            isEditable: true,
            createdAt: 0,
            updatedAt: 0,
            pairs: List.generate(n, (i) => createWordPair('A$id$i', 'B$id$i', id)),
          );
      final pool = buildUnifiedWordPool([pack('x', 2), pack('y', 3)], ['y']);
      expect(pool.length, equals(3));
    });

    test('Ana ve siyah kelime aynı olamaz', () {
      expect(() => createWordPair('Çay', 'çay', 'p'), throwsArgumentError);
    });
  });

  // -------------------------------------------------------------------
  group('Türkçe normalizasyon', () {
    test('İ/I ve büyük-küçük harf', () {
      expect(normalizeTr('IRMAK'), equals('ırmak'));
      expect(normalizeTr('İzmir'), equals('izmir'));
      expect(normalizeTr('  ISPARTA '), equals('ısparta'));
      expect(normalizeTr('ÇAY'), equals(normalizeTr('çay')));
    });

    test('Beyaz kart tahmini Türkçe büyük harfle de doğru sayılır', () {
      final env = newGame(
        n: 5,
        mode: SpyMode.whiteOnly,
        pool: [createWordPair('Işık', 'Lamba', 'test')],
      );
      toVoting(env);
      final white = env.idsOf(CardType.white).first;
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      env.engine.submitWhiteCardGuess(white, 'IŞIK');
      expect(env.round.winner, equals(RoundWinner.whiteCardSolo));
    });
  });

  // -------------------------------------------------------------------
  group('Faz kontrolleri', () {
    test('Yanlış fazdaki çağrılar StateError fırlatır', () {
      final env = newGame();
      env.engine.startNewRound(); // dealing
      final a = env.players[0].id, b = env.players[1].id;
      expect(() => env.engine.submitVote(a, b), throwsStateError);
      expect(() => env.engine.submitWhiteCardGuess(a, 'x'), throwsStateError);
      expect(() => env.engine.resolveReveal(), throwsStateError);
      expect(() => env.engine.advanceDiscussionTurn(), throwsStateError);
    });

    test('Sırası gelmeyen oyuncu kartını onaylayamaz', () {
      final env = newGame();
      env.engine.startNewRound();
      final awaiting = env.engine.getPlayerAwaitingCardView();
      final other = env.players.firstWhere((p) => p.id != awaiting).id;
      expect(() => env.engine.confirmCardViewed(other), throwsStateError);
    });

    test('Herkes kartını görünce tartışma fazına geçilir', () {
      final env = newGame();
      env.engine.startNewRound();
      dealAll(env);
      expect(env.round.phase, equals(RoundPhase.discussion));
    });

    test('KARTI ATLA (reroll): dağıtım fazında yeni kelime/rol, aynı sıra', () {
      final env = newGame(n: 5);
      final first = env.engine.startNewRound();
      final firstPairId = first.wordPair.id;
      final firstOrder = List<String>.from(first.turnOrder);
      final rerolled = env.engine.rerollCurrentRoundWords();
      expect(rerolled.phase, equals(RoundPhase.dealing));
      expect(rerolled.roundNumber, equals(1));
      expect(rerolled.wordPair.id == firstPairId, isFalse);
      expect(rerolled.turnOrder, equals(firstOrder));
      expect(env.round.assignments.every((a) => !a.hasViewed), isTrue);
    });

    test('KARTI ATLA dağıtım dışında kullanılamaz', () {
      final env = newGame();
      env.engine.startNewRound();
      dealAll(env);
      expect(() => env.engine.rerollCurrentRoundWords(), throwsStateError);
    });

    test('Kart tipi/kelime tutarlılığı: Ana ve Siyah dolu, Beyaz null', () {
      final env = newGame(n: 10, spyCount: 3, mode: SpyMode.mixed);
      env.engine.startNewRound();
      for (final a in env.round.assignments) {
        if (a.cardType == CardType.white) {
          expect(a.word, isNull);
        } else {
          expect(a.word, isNotNull);
        }
      }
    });
  });

  // -------------------------------------------------------------------
  group('Tek casus turları ve puanlama', () {
    test('Siyah kart yakalanır -> Masumlar kazanır (+1 her masum)', () {
      final env = newGame(n: 5, mode: SpyMode.blackOnly);
      toVoting(env);
      final black = env.idsOf(CardType.black).first;
      everyoneVotes(env, black);
      expect(env.round.phase, equals(RoundPhase.reveal));
      env.engine.resolveReveal();
      expect(env.round.phase, equals(RoundPhase.result));
      expect(env.round.winner, equals(RoundWinner.innocents));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(scoreInnocentWin));
      }
      expect(env.scoreOf(black), equals(0));
    });

    test('Masum elenir -> Casuslar kazanır (+2 casus)', () {
      final env = newGame(n: 5, mode: SpyMode.blackOnly);
      toVoting(env);
      final victim = env.idsOf(CardType.main).first;
      everyoneVotes(env, victim);
      env.engine.resolveReveal();
      expect(env.round.winner, equals(RoundWinner.spies));
      expect(env.scoreOf(env.idsOf(CardType.black).first), equals(scoreSpyWin));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(0));
      }
    });

    test('Beyaz kart yakalanır, YANLIŞ tahmin -> MASUMLAR kazanır', () {
      final env = newGame(n: 5, mode: SpyMode.whiteOnly);
      toVoting(env);
      final white = env.idsOf(CardType.white).first;
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      expect(env.round.phase, equals(RoundPhase.whiteGuess));
      env.engine.submitWhiteCardGuess(white, 'kesinlikle-yanlis');
      expect(env.round.phase, equals(RoundPhase.result));
      expect(env.round.winner, equals(RoundWinner.innocents));
      expect(env.round.whiteCardGuess!.isCorrect, isFalse);
      expect(env.scoreOf(white), equals(0));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(scoreInnocentWin));
      }
    });

    test('Beyaz kart yakalanır, DOĞRU tahmin -> tek başına kazanır (+3)', () {
      final env = newGame(n: 5, mode: SpyMode.whiteOnly);
      toVoting(env);
      final white = env.idsOf(CardType.white).first;
      final mainWord = env.round.wordPair.mainWord;
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      env.engine.submitWhiteCardGuess(white, '  ${mainWord.toUpperCase()} ');
      expect(env.round.winner, equals(RoundWinner.whiteCardSolo));
      expect(env.scoreOf(white), equals(scoreWhiteSoloWin));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(0));
      }
    });

    test('Sadece elenen beyaz kart tahmin edebilir', () {
      final env = newGame(n: 5, mode: SpyMode.whiteOnly);
      toVoting(env);
      final white = env.idsOf(CardType.white).first;
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      final someoneElse = env.idsOf(CardType.main).first;
      expect(() => env.engine.submitWhiteCardGuess(someoneElse, 'x'),
          throwsStateError);
    });

    test('İkinci turda puanı düşük oyuncu önce başlar', () {
      final env = newGame(n: 5, mode: SpyMode.blackOnly);
      toVoting(env);
      everyoneVotes(env, env.idsOf(CardType.black).first);
      env.engine.resolveReveal();
      env.engine.finishRound();
      final second = env.engine.startNewRound();
      final scores = second.turnOrder.map(env.scoreOf).toList();
      final sorted = List<int>.from(scores)..sort();
      expect(scores, equals(sorted));
      expect(second.roundNumber, equals(2));
    });
  });

  // -------------------------------------------------------------------
  group('Çoklu casus turları', () {
    test('Bir casus yakalanır, gizli casus kalır -> tur devam eder', () {
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.blackOnly);
      toVoting(env);
      final blacks = env.idsOf(CardType.black);
      expect(blacks.length, equals(2));
      everyoneVotes(env, blacks[0]);
      env.engine.resolveReveal();
      expect(env.round.phase, equals(RoundPhase.discussion));
      expect(env.round.winner, isNull);
      expect(env.round.activeOrder.length, equals(9));
      expect(env.round.activeOrder.contains(blacks[0]), isFalse);
      expect(env.round.eliminatedPlayerIds, equals([blacks[0]]));
      expect(env.round.votes.isEmpty, isTrue);
    });

    test('Tüm casuslar yakalanır -> Masumlar kazanır, yakalananlar puan almaz', () {
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.blackOnly);
      toVoting(env);
      final blacks = env.idsOf(CardType.black);
      everyoneVotes(env, blacks[0]);
      env.engine.resolveReveal();
      env.engine.proceedToVoting();
      everyoneVotes(env, blacks[1]);
      env.engine.resolveReveal();
      expect(env.round.winner, equals(RoundWinner.innocents));
      expect(env.round.phase, equals(RoundPhase.result));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(scoreInnocentWin));
      }
      for (final id in blacks) {
        expect(env.scoreOf(id), equals(0));
      }
    });

    test('Gizli casus varken masum elenirse CASUSLAR kazanır; yakalanan puan almaz', () {
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.blackOnly);
      toVoting(env);
      final blacks = env.idsOf(CardType.black);
      everyoneVotes(env, blacks[0]);
      env.engine.resolveReveal();
      env.engine.proceedToVoting();
      final victim = env.idsOf(CardType.main).first;
      everyoneVotes(env, victim);
      env.engine.resolveReveal();
      expect(env.round.winner, equals(RoundWinner.spies));
      expect(env.scoreOf(blacks[0]), equals(0)); // daha önce yakalandı
      expect(env.scoreOf(blacks[1]), equals(scoreSpyWin)); // gizli kaldı
    });

    test('Karma tur: Siyah yakalanır, sonra Beyaz yanlış tahmin -> Masumlar kazanır', () {
      // 1 Siyah + 1 Beyaz garantisi için n=10, spyCount=2, mixed (2 -> 1/1)
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.mixed);
      toVoting(env);
      final black = env.idsOf(CardType.black).single;
      final white = env.idsOf(CardType.white).single;

      everyoneVotes(env, black);
      env.engine.resolveReveal();
      expect(env.round.phase, equals(RoundPhase.discussion));

      env.engine.proceedToVoting();
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      expect(env.round.phase, equals(RoundPhase.whiteGuess));
      env.engine.submitWhiteCardGuess(white, 'yanlis');

      expect(env.round.winner, equals(RoundWinner.innocents));
      expect(env.scoreOf(white), equals(0));
      expect(env.scoreOf(black), equals(0));
      for (final id in env.idsOf(CardType.main)) {
        expect(env.scoreOf(id), equals(scoreInnocentWin));
      }
    });

    test('Karma tur: Beyaz yanlış tahmin eder ama Siyah gizli kalır -> tur devam eder', () {
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.mixed);
      toVoting(env);
      final white = env.idsOf(CardType.white).single;
      final black = env.idsOf(CardType.black).single;
      everyoneVotes(env, white);
      env.engine.resolveReveal();
      env.engine.submitWhiteCardGuess(white, 'yanlis');

      expect(env.round.phase, equals(RoundPhase.discussion));
      expect(env.round.winner, isNull);
      expect(env.round.activeOrder.contains(white), isFalse);
      expect(env.round.activeOrder.contains(black), isTrue);
      expect(env.round.eliminatedPlayerIds, equals([white]));
    });

    test('Beyaz kart doğru tahmin ederse çoklu casus turunda da tek başına kazanır', () {
      final env = newGame(n: 10, spyCount: 3, mode: SpyMode.whiteOnly);
      toVoting(env);
      final whites = env.idsOf(CardType.white);
      final mainWord = env.round.wordPair.mainWord;
      everyoneVotes(env, whites[0]);
      env.engine.resolveReveal();
      env.engine.submitWhiteCardGuess(whites[0], mainWord);
      expect(env.round.winner, equals(RoundWinner.whiteCardSolo));
      expect(env.scoreOf(whites[0]), equals(scoreWhiteSoloWin));
      expect(env.scoreOf(whites[1]), equals(0));
    });

    test('Yakalanmış oyuncu oy kullanamaz ve oylanamaz', () {
      final env = newGame(n: 10, spyCount: 2, mode: SpyMode.blackOnly);
      toVoting(env);
      final blacks = env.idsOf(CardType.black);
      everyoneVotes(env, blacks[0]);
      env.engine.resolveReveal();
      env.engine.proceedToVoting();
      final active = env.round.activeOrder.first;
      expect(() => env.engine.submitVote(blacks[0], active), throwsStateError);
      expect(() => env.engine.submitVote(active, blacks[0]), throwsStateError);
    });
  });

  // -------------------------------------------------------------------
  group('Oylama: eşitlikte yeniden oylama', () {
    // 6 oyuncu: p0 ve p1 arasında 3-3 eşitlik kurar.
    Map<String, String> tieVotes(List<Player> p) => {
          p[1].id: p[0].id,
          p[2].id: p[0].id,
          p[3].id: p[0].id,
          p[0].id: p[1].id,
          p[4].id: p[1].id,
          p[5].id: p[1].id,
        };

    test('Eşit oyda eleme olmaz, oylar sıfırlanır ve adaylar daralır', () {
      final env = newGame(n: 6);
      toVoting(env);
      final p = env.players;
      castVotes(env, tieVotes(p));

      expect(env.round.phase, equals(RoundPhase.voting));
      expect(env.round.eliminatedPlayerId, isNull);
      expect(env.round.votes.isEmpty, isTrue);
      expect(env.round.tieRevoteCount, equals(1));
      expect(env.round.voteCandidates, unorderedEquals([p[0].id, p[1].id]));
    });

    test('Yeniden oylamada eşit olmayan adaya oy verilemez', () {
      final env = newGame(n: 6);
      toVoting(env);
      final p = env.players;
      castVotes(env, tieVotes(p));
      expect(() => env.engine.submitVote(p[3].id, p[2].id), throwsStateError);
    });

    test('Yeniden oylamada kesin sonuç çıkarsa REVEAL fazına geçilir ve durum sıfırlanır', () {
      final env = newGame(n: 6);
      toVoting(env);
      final p = env.players;
      castVotes(env, tieVotes(p));

      castVotes(env, {
        p[2].id: p[0].id,
        p[3].id: p[0].id,
        p[4].id: p[0].id,
        p[5].id: p[0].id,
        p[0].id: p[1].id,
        p[1].id: p[0].id,
      });
      expect(env.round.phase, equals(RoundPhase.reveal));
      expect(env.round.eliminatedPlayerId, equals(p[0].id));
      expect(env.round.tieRevoteCount, equals(0));
      expect(env.round.voteCandidates.isEmpty, isTrue);
    });

    test('Üst üste eşitlik: $maxTieRevotes yeniden oylamadan sonra rastgele aday elenir', () {
      final env = newGame(n: 6);
      toVoting(env);
      final p = env.players;

      // 1. eşitlik (ilk oylama)
      castVotes(env, tieVotes(p));
      expect(env.round.tieRevoteCount, equals(1));

      // Aday havuzu {p0, p1} iken 3-3 eşitlik üretir.
      Map<String, String> revoteTie() => {
            p[2].id: p[0].id,
            p[3].id: p[0].id,
            p[1].id: p[0].id,
            p[4].id: p[1].id,
            p[5].id: p[1].id,
            p[0].id: p[1].id,
          };

      // 2. eşitlik
      castVotes(env, revoteTie());
      expect(env.round.phase, equals(RoundPhase.voting));
      expect(env.round.tieRevoteCount, equals(2));

      // 3. eşitlik -> kilitlenme koruması devreye girer
      castVotes(env, revoteTie());
      expect(env.round.phase, equals(RoundPhase.reveal));
      expect(env.round.eliminatedPlayerId, isNotNull);
      expect([p[0].id, p[1].id], contains(env.round.eliminatedPlayerId));
    });

    test('Kendine oy verilemez', () {
      final env = newGame(n: 5);
      toVoting(env);
      final id = env.players[0].id;
      expect(() => env.engine.submitVote(id, id), throwsStateError);
    });

    test('resolveVotingResult: oy yoksa hata, eşitlik varsa yeniden oylama', () {
      final env = newGame(n: 6);
      toVoting(env);
      final p = env.players;
      expect(() => env.engine.resolveVotingResult(), throwsStateError);

      env.engine.submitVote(p[1].id, p[0].id);
      env.engine.submitVote(p[2].id, p[3].id);
      env.engine.resolveVotingResult(); // 1-1 eşitlik
      expect(env.round.phase, equals(RoundPhase.voting));
      expect(env.round.tieRevoteCount, equals(1));
      expect(env.round.voteCandidates, unorderedEquals([p[0].id, p[3].id]));
    });
  });

  // -------------------------------------------------------------------
  group('Oyuncu yönetimi', () {
    test('Oyundan en az 3 oyuncu kalmalı', () {
      final env = newGame(n: 3);
      expect(() => env.engine.removePlayerMidGame(env.players[0].id),
          throwsStateError);
    });

    test('Casus sayısı oyuncu azalınca yeni üst sınıra çekilir', () {
      final env = newGame(n: 10, spyCount: 3, mode: SpyMode.blackOnly);
      env.engine.startNewRound();
      expect(env.idsOf(CardType.black).length, equals(3));
      // 10 -> 6 oyuncu: üst sınır 1
      for (var i = 0; i < 4; i++) {
        env.engine.removePlayerMidGame(env.players[i].id);
      }
      env.engine.startNewRound();
      expect(env.idsOf(CardType.black).length, equals(1));
    });
  });
}
