import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game_state.dart';
import '../state/game_provider.dart';
import 'dealing_screen.dart';
import 'discussion_screen.dart';
import 'result_screen.dart';
import 'reveal_screen.dart';
import 'setup_screen.dart';
import 'voting_screen.dart';
import 'white_guess_screen.dart';

class GameFlowScreen extends StatefulWidget {
  const GameFlowScreen({super.key});

  @override
  State<GameFlowScreen> createState() => _GameFlowScreenState();
}

class _GameFlowScreenState extends State<GameFlowScreen> {
  bool _redirectingToSetup = false;
  bool Function()? _activeBackHandler;

  void _registerBackHandler(bool Function() handler) {
    _activeBackHandler = handler;
  }

  void _unregisterBackHandler(bool Function() handler) {
    if (_activeBackHandler == handler) {
      _activeBackHandler = null;
    }
  }

  Future<void> _confirmExitGame(
    BuildContext context,
    GameProvider provider,
  ) async {
    final theme = Theme.of(context);
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Oyundan Çıkılsın mı?',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.secondary,
          ),
        ),
        content: Text(
          'Aktif oyun sonlandırılacak ve mevcut tur ilerlemesi silinecek. Kurulum ekranına dönmek istiyor musunuz?',
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Devam Et',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.secondary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Oyunu Bitir'),
          ),
        ],
      ),
    );

    if (shouldExit == true && mounted) {
      provider.resetGame();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();

    // Oyun sonlandırılıp motor sıfırlandıysa "OYUN HAZIR!" yerine SetupScreen'e dön
    if (provider.engine == null) {
      if (!_redirectingToSetup) {
        _redirectingToSetup = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const SetupScreen()),
            (route) => false,
          );
        });
      }
      return const Scaffold(
        backgroundColor: Color(0xFF1A1A24),
        body: SizedBox.shrink(),
      );
    }

    final round = provider.currentRound;
    final Widget currentScreen;

    if (round == null) {
      currentScreen = const _InitialRoundStartView();
    } else {
      currentScreen = switch (round.phase) {
        RoundPhase.dealing => DealingScreen(
            key: const ValueKey('dealing'),
            onRegisterBackHandler: _registerBackHandler,
            onUnregisterBackHandler: _unregisterBackHandler,
          ),
        RoundPhase.discussion =>
          const DiscussionScreen(key: ValueKey('discussion')),
        RoundPhase.voting => VotingScreen(
            key: const ValueKey('voting'),
            onRegisterBackHandler: _registerBackHandler,
            onUnregisterBackHandler: _unregisterBackHandler,
          ),
        RoundPhase.reveal => const RevealScreen(key: ValueKey('reveal')),
        RoundPhase.whiteGuess =>
          const WhiteGuessScreen(key: ValueKey('whiteGuess')),
        RoundPhase.result => const ResultScreen(key: ValueKey('result')),
      };
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_activeBackHandler?.call() ?? false) return;
        _confirmExitGame(context, provider);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1A1A24),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
          child: currentScreen,
        ),
      ),
    );
  }
}

class _InitialRoundStartView extends StatelessWidget {
  const _InitialRoundStartView();

  @override
  Widget build(BuildContext context) {
    final provider = context.read<GameProvider>();
    final theme = Theme.of(context);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.4),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  offset: const Offset(0, 8),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.casino_rounded,
                      size: 42,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'OYUN HAZIR!',
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Kelimeler ve roller belirlenmeye hazır.\nİlk turu başlatmak için dokunun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () => provider.startNewRound(),
                    child: const Text(
                      'İLK TURU BAŞLAT',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}