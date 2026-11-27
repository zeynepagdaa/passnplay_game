import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';
import 'setup_screen.dart';

class FinalScoreScreen extends StatelessWidget {
  const FinalScoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final rankedPlayers = provider.playersByScoreDesc();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Oyun Sonu Skorları'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Toplam ${provider.playedRoundsCount} Tur Oynandı',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.tertiary),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.separated(
                  itemCount: rankedPlayers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final player = rankedPlayers[index];
                    final isFirst = index == 0 && player.score > 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: isFirst
                            ? Border.all(color: theme.colorScheme.tertiary, width: 2)
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isFirst ? Icons.emoji_events_rounded : Icons.person_rounded,
                            color: isFirst ? theme.colorScheme.tertiary : Colors.white60,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(player.name, style: theme.textTheme.titleLarge),
                          ),
                          Text(
                            '${player.score} Puan',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: isFirst
                                  ? theme.colorScheme.tertiary
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Ana Ekrana Dön Butonu
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.secondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                ),
                onPressed: () {
                  provider.resetGame();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const SetupScreen()),
                    (route) => false,
                  );
                },
                child: const Text('ANA EKRANA DÖN'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}