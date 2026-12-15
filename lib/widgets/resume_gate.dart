import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/game_flow_screen.dart';
import '../state/game_provider.dart';

class ResumeGate extends StatefulWidget {
  final Widget child;
  const ResumeGate({super.key, required this.child});

  @override
  State<ResumeGate> createState() => _ResumeGateState();
}

class _ResumeGateState extends State<ResumeGate> {
  bool _promptShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkSavedGame());
  }

  Future<void> _checkSavedGame() async {
    if (!mounted) return;
    final provider = context.read<GameProvider>();
    await provider.ready;
    if (!mounted || _promptShown || !provider.hasSavedGame) return;

    _promptShown = true;
    await _showResumeDialog(provider);
  }

  Future<void> _showResumeDialog(GameProvider provider) async {
    final theme = Theme.of(context);
    final navigator = Navigator.of(context);
    final round = provider.savedGameRound;
    final names = provider.savedGamePlayerNames.join(', ');

    final shouldResume = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Yarım Kalan Oyun Var',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.tertiary,
          ),
        ),
        content: Text(
          '${round > 0 ? "$round. tur • " : ""}Oyuncular: $names\n\nKaldığınız yerden devam etmek ister misiniz?',
          style: theme.textTheme.bodyLarge,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Yeni Oyun', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: const Color(0xFF1A1A24),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Devam Et'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (shouldResume == true) {
      final restored = await provider.resumeSavedGame();
      if (restored && mounted) {
        navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => const GameFlowScreen()),
        );
      }
    } else {
      await provider.discardSavedGame();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}