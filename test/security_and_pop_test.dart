import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:casus_oyunu/screens/game_flow_screen.dart';
import 'package:casus_oyunu/screens/voting_screen.dart';
import 'package:casus_oyunu/services/screen_security.dart';
import 'package:casus_oyunu/state/game_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const securityChannel = MethodChannel('com.casusoyunu/screen_security');
  late List<bool> securityCalls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    securityCalls = [];
    ScreenSecurity.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(securityChannel, (MethodCall call) async {
      if (call.method == 'setSecure') {
        final args = call.arguments as Map<dynamic, dynamic>;
        securityCalls.add(args['enabled'] as bool);
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(securityChannel, null);
    ScreenSecurity.resetForTest();
  });

  Future<GameProvider> createActiveRoundProvider() async {
    final provider = GameProvider();
    await provider.ready;
    provider.addPlayer('Ali');
    provider.addPlayer('Veli');
    provider.addPlayer('Ayşe');
    expect(provider.startGame(), isNull);
    provider.startNewRound();
    return provider;
  }

  testWidgets(
    'Açık kart uygulama arka plana alındığında otomatik gizlenir',
    (tester) async {
      final provider = await createActiveRoundProvider();
      final awaitingId = provider.engine!.getPlayerAwaitingCardView();
      final awaitingPlayer =
          provider.players.firstWhere((p) => p.id == awaitingId);

      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: const MaterialApp(home: GameFlowScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SIRADAKİ OYUNCU'), findsOneWidget);
      expect(find.text('ANLADIM, GİZLE'), findsNothing);

      // 1) inactive (bildirim paneli / uygulama geçişi): kart hemen gizlenmeli.
      await tester.tap(find.text('BEN ${awaitingPlayer.name}, HAZIRIM'));
      await tester.pumpAndSettle();
      expect(find.text('ANLADIM, GİZLE'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();

      expect(find.text('ANLADIM, GİZLE'), findsNothing);
      expect(find.text('SIRADAKİ OYUNCU'), findsOneWidget);

      // 2) paused -> resumed: paused anında frame üretimi durduğu için
      // yeniden çizim resumed ile tetiklenir ve kart gizlenmiş olarak açılır.
      await tester.tap(find.text('BEN ${awaitingPlayer.name}, HAZIRIM'));
      await tester.pumpAndSettle();
      expect(find.text('ANLADIM, GİZLE'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('ANLADIM, GİZLE'), findsNothing);
      expect(find.text('SIRADAKİ OYUNCU'), findsOneWidget);
    },
  );
  testWidgets(
    'FLAG_SECURE yalnızca DealingScreen açıkken etkinleştirilir ve kapanınca kaldırılır',
    (tester) async {
      final provider = await createActiveRoundProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: const MaterialApp(home: GameFlowScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(securityCalls, equals([true]));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(securityCalls, equals([true, false]));
    },
  );

  testWidgets(
    'Aktif oyunda geri tuşuna basıldığında çıkış onay diyaloğu açılır',
    (tester) async {
      final provider = await createActiveRoundProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: const MaterialApp(home: GameFlowScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final navigatorState = tester.state<NavigatorState>(find.byType(Navigator));
      navigatorState.maybePop();
      await tester.pumpAndSettle();

      expect(find.text('Oyundan Çıkılsın mı?'), findsOneWidget);

      await tester.tap(find.text('Devam Et'));
      await tester.pumpAndSettle();
      expect(find.text('Oyundan Çıkılsın mı?'), findsNothing);
      expect(provider.engine, isNotNull);
    },
  );

  testWidgets(
    'VotingScreen hedef seçimindeyken geri tuşu önce seçmen listesine döner',
    (tester) async {
      final provider = await createActiveRoundProvider();
      var exitTriggered = false;

      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: MaterialApp(
            home: _VotingPopHost(
              onExitTriggered: () => exitTriggered = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KİM OY VERİYOR?'), findsOneWidget);

      await tester.tap(find.text('Ali'));
      await tester.pumpAndSettle();
      expect(find.text('KİMİ ELİYORSUN?'), findsOneWidget);

      final navigatorState = tester.state<NavigatorState>(find.byType(Navigator));

      // İlk geri: çıkış yerine seçmen listesine döner.
      navigatorState.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('KİM OY VERİYOR?'), findsOneWidget);
      expect(exitTriggered, isFalse);

      // İkinci geri: seçmen listesindeyken üst çıkış işleyicisi tetiklenir.
      navigatorState.maybePop();
      await tester.pumpAndSettle();
      expect(exitTriggered, isTrue);
    },
  );
}

class _VotingPopHost extends StatefulWidget {
  final VoidCallback onExitTriggered;
  const _VotingPopHost({required this.onExitTriggered});

  @override
  State<_VotingPopHost> createState() => _VotingPopHostState();
}

class _VotingPopHostState extends State<_VotingPopHost> {
  bool Function()? _activeBackHandler;

  void _register(bool Function() handler) => _activeBackHandler = handler;

  void _unregister(bool Function() handler) {
    if (_activeBackHandler == handler) _activeBackHandler = null;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_activeBackHandler?.call() ?? false) return;
        widget.onExitTriggered();
      },
      child: VotingScreen(
        onRegisterBackHandler: _register,
        onUnregisterBackHandler: _unregister,
      ),
    );
  }
}