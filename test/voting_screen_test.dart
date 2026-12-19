// test/voting_screen_test.dart
// Oylama ekranı widget testleri: onay adımı, vazgeç, geri tuşu sırası,
// uyarılar, ilerleme göstergesi, yeniden oylama ve son oyla tur sonucu.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:casus_oyunu/models/game_state.dart';
import 'package:casus_oyunu/screens/voting_screen.dart';
import 'package:casus_oyunu/state/game_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// 4 oyuncu, oylama fazında bir tur hazırlar.
  Future<GameProvider> votingProvider() async {
    final p = GameProvider();
    await p.ready;
    for (final name in ['Ali', 'Veli', 'Ayşe', 'Fatma']) {
      p.addPlayer(name);
    }
    expect(p.startGame(), isNull);
    p.startNewRound();
    while (p.currentRound!.phase == RoundPhase.dealing) {
      p.confirmCardViewed(p.engine!.getPlayerAwaitingCardView());
    }
    p.proceedToVoting();
    expect(p.currentRound!.phase, equals(RoundPhase.voting));
    return p;
  }

  String idOf(GameProvider p, String name) =>
      p.players.firstWhere((x) => x.name == name).id;

  Future<void> pumpVoting(
    WidgetTester tester,
    GameProvider p, {
    ValueChanged<bool Function()>? onRegisterBackHandler,
  }) async {
    // Tüm kartlar ekrana sığsın (tıklanabilir olsun).
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: p,
        child: MaterialApp(
          home: VotingScreen(onRegisterBackHandler: onRegisterBackHandler),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Hedefe dokunmak oyu VERMEZ; OYU ONAYLA ile verilir', (tester) async {
    final p = await votingProvider();
    await pumpVoting(tester, p);

    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    expect(find.text('KİMİ ELİYORSUN?'), findsOneWidget);
    expect(find.text('Oy veren: Ali'), findsOneWidget);

    await tester.tap(find.text('Veli'));
    await tester.pumpAndSettle();

    // Seçildi ama henüz oy verilmedi.
    expect(p.currentRound!.votes, isEmpty);
    expect(find.text('OYU ONAYLA'), findsOneWidget);
    expect(find.text('Ali  ➜  Veli'), findsOneWidget);

    await tester.tap(find.text('OYU ONAYLA'));
    await tester.pumpAndSettle();

    expect(p.currentRound!.votes[idOf(p, 'Ali')], equals(idOf(p, 'Veli')));
    expect(find.text('KİM OY VERİYOR?'), findsOneWidget);
  });

  testWidgets('VAZGEÇ bekleyen seçimi temizler, oy verilmez', (tester) async {
    final p = await votingProvider();
    await pumpVoting(tester, p);

    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veli'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VAZGEÇ'));
    await tester.pumpAndSettle();

    expect(find.text('OYU ONAYLA'), findsNothing);
    expect(p.currentRound!.votes, isEmpty);
    expect(find.text('KİMİ ELİYORSUN?'), findsOneWidget); // seçmen hâlâ Ali
  });

  testWidgets('Başka hedefe dokunmak seçimi değiştirir', (tester) async {
    final p = await votingProvider();
    await pumpVoting(tester, p);

    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veli'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayşe'));
    await tester.pumpAndSettle();

    expect(find.text('Ali  ➜  Ayşe'), findsOneWidget);
    expect(find.text('Ali  ➜  Veli'), findsNothing);
  });

  testWidgets('Geri tuşu sırası: bekleyen hedef -> seçmen -> üst katman', (tester) async {
    final p = await votingProvider();
    bool Function()? handler;
    await pumpVoting(tester, p, onRegisterBackHandler: (h) => handler = h);

    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Veli'));
    await tester.pumpAndSettle();

    expect(handler!(), isTrue); // bekleyen hedef temizlendi
    await tester.pumpAndSettle();
    expect(find.text('OYU ONAYLA'), findsNothing);
    expect(find.text('KİMİ ELİYORSUN?'), findsOneWidget);

    expect(handler!(), isTrue); // seçmen temizlendi
    await tester.pumpAndSettle();
    expect(find.text('KİM OY VERİYOR?'), findsOneWidget);

    expect(handler!(), isFalse); // üst katman çıkışı işlesin
  });

  testWidgets('Oy kullanmış seçmene dokunmak neden olmadığını söyler', (tester) async {
    final p = await votingProvider();
    p.submitVote(idOf(p, 'Ali'), idOf(p, 'Veli'));
    await pumpVoting(tester, p);

    await tester.tap(find.text('Ali'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ali zaten oy kullandı.'), findsOneWidget);
    expect(find.text('KİM OY VERİYOR?'), findsOneWidget); // seçmen adımında kaldı
  });

  testWidgets('Kendine oy verilemez ve uyarı gösterilir', (tester) async {
    final p = await votingProvider();
    await pumpVoting(tester, p);

    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali')); // kendi kartı
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Kendine oy veremezsin.'), findsOneWidget);
    expect(find.text('OYU ONAYLA'), findsNothing);
  });

  testWidgets('İlerleme göstergesi oy sayısını yansıtır', (tester) async {
    final p = await votingProvider();
    await pumpVoting(tester, p);
    expect(find.text('0 / 4 oy kullanıldı • 4 kişi kaldı'), findsOneWidget);

    p.submitVote(idOf(p, 'Ali'), idOf(p, 'Veli'));
    await tester.pump();
    expect(find.text('1 / 4 oy kullanıldı • 3 kişi kaldı'), findsOneWidget);
  });

  testWidgets('Eşit oyda yeniden oylama: sadece adaylar hedef olarak listelenir', (tester) async {
    final p = await votingProvider();
    // Ali:2 (Veli, Ayşe), Veli:2 (Ali, Fatma) -> eşitlik
    p.submitVote(idOf(p, 'Ali'), idOf(p, 'Veli'));
    p.submitVote(idOf(p, 'Veli'), idOf(p, 'Ali'));
    p.submitVote(idOf(p, 'Ayşe'), idOf(p, 'Ali'));
    p.submitVote(idOf(p, 'Fatma'), idOf(p, 'Veli'));
    expect(p.currentRound!.phase, equals(RoundPhase.voting));
    expect(p.currentRound!.voteCandidates.length, equals(2));

    await pumpVoting(tester, p);
    expect(find.textContaining('EŞİT OY!'), findsOneWidget);

    await tester.tap(find.text('Ayşe')); // aday olmayan seçmen
    await tester.pumpAndSettle();

    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Veli'), findsOneWidget);
    expect(find.text('Fatma'), findsNothing); // aday değil -> listelenmez
  });

  testWidgets('Son oyun onayı turu sonuçlandırır (açığa çıkarma fazı)', (tester) async {
    final p = await votingProvider();
    p.submitVote(idOf(p, 'Ali'), idOf(p, 'Fatma'));
    p.submitVote(idOf(p, 'Veli'), idOf(p, 'Fatma'));
    p.submitVote(idOf(p, 'Ayşe'), idOf(p, 'Fatma'));
    await pumpVoting(tester, p);

    await tester.tap(find.text('Fatma')); // son seçmen
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OYU ONAYLA'));
    await tester.pumpAndSettle();

    expect(p.currentRound!.phase, equals(RoundPhase.reveal));
    expect(p.currentRound!.eliminatedPlayerId, equals(idOf(p, 'Fatma')));
  });
}
