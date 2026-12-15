import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:casus_oyunu/models/game_state.dart';
import 'package:casus_oyunu/state/game_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<GameProvider> createStartedProvider() async {
    final provider = GameProvider();
    await provider.ready;
    provider.addPlayer('Ali');
    provider.addPlayer('Veli');
    provider.addPlayer('Ayşe');
    provider.addPlayer('Fatma');
    expect(provider.startGame(), isNull);
    provider.startNewRound();
    await provider.flushSaves();
    return provider;
  }

  group('Aktif oyun kalıcılığı ve devam akışı (2. Aşama)', () {
    test('Yarım kalan oyun diske yazılır ve yeni oturumda birebir geri yüklenir', () async {
      final p1 = await createStartedProvider();
      final firstPlayer = p1.engine!.getPlayerAwaitingCardView();
      p1.confirmCardViewed(firstPlayer);
      await p1.flushSaves();

      // Uygulama yeniden başlatılmış gibi yeni GameProvider örneği
      final p2 = GameProvider();
      await p2.ready;

      expect(p2.hasSavedGame, isTrue);
      expect(p2.savedGameRound, equals(1));
      expect(p2.savedGamePlayerNames, equals(['Ali', 'Veli', 'Ayşe', 'Fatma']));

      final resumed = await p2.resumeSavedGame();
      expect(resumed, isTrue);
      expect(p2.hasSavedGame, isFalse);
      expect(p2.currentRound?.roundNumber, equals(1));
      expect(p2.currentRound?.phase, equals(RoundPhase.dealing));
      expect(p2.currentRound?.currentTurnIndex, equals(1));
      expect(
        p2.currentRound?.assignments.where((a) => a.hasViewed).length,
        equals(1),
      );
    });

    test('Yeni Oyun (discardSavedGame) seçildiğinde kayıt temizlenir', () async {
      final p1 = await createStartedProvider();
      await p1.flushSaves();

      final p2 = GameProvider();
      await p2.ready;
      expect(p2.hasSavedGame, isTrue);

      await p2.discardSavedGame();
      expect(p2.hasSavedGame, isFalse);

      final p3 = GameProvider();
      await p3.ready;
      expect(p3.hasSavedGame, isFalse);
    });

    test('Oyun bitirilip resetGame() çağrıldığında kayıt silinir', () async {
      final p1 = await createStartedProvider();
      p1.resetGame();
      await p1.flushSaves();

      final p2 = GameProvider();
      await p2.ready;
      expect(p2.hasSavedGame, isFalse);
    });

    test('Uygulama arka plana (paused) alındığında anlık görüntü kaydedilir', () async {
      final p1 = await createStartedProvider();
      p1.didChangeAppLifecycleState(AppLifecycleState.paused);
      await p1.flushSaves();

      final p2 = GameProvider();
      await p2.ready;
      expect(p2.hasSavedGame, isTrue);
    });

    test('Bozuk veya farklı sürüm kayıt çökme yerine otomatik temizlenir', () async {
      SharedPreferences.setMockInitialValues({
        'active_game_v1': '{"v": 999, "corrupted": true}',
      });

      final p = GameProvider();
      await p.ready;

      expect(p.hasSavedGame, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('active_game_v1'), isNull);
    });
  });

  group('Kütüphane göçü ve kelime şikayeti', () {
    test('Eski özel paketler (custom_word_packs_v1) tek kütüphaneye taşınır', () async {
      SharedPreferences.setMockInitialValues({
        'custom_word_packs_v1': jsonEncode([
          {
            'id': 'legacy_1',
            'name': 'Eski Paket',
            'pairs': [
              {'mainWord': 'ÖzelAnaTest', 'spyWord': 'ÖzelSiyahTest'},
            ],
          }
        ]),
      });

      final p = GameProvider();
      await p.ready;

      expect(
        p.libraryPairs.any((pair) => pair.mainWord == 'ÖzelAnaTest'),
        isTrue,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('custom_word_packs_v1'), isNull);
    });

    test('Kelime şikayet edildiğinde kaydedilir ve istenirse kütüphaneden kaldırılır', () async {
      final p = GameProvider();
      await p.ready;

      final target = p.libraryPairs.first;
      p.reportWord(
        pair: target,
        reason: 'Yazım hatası',
        note: 'Birim test bildirimi',
        removeFromLibrary: true,
      );
      await p.flushSaves();

      expect(p.wordReports.length, equals(1));
      expect(p.wordReports.first.pairKey, equals(target.key));
      expect(p.libraryPairs.any((pair) => pair.id == target.id), isFalse);
    });
  });
}