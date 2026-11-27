import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final stats = provider.stats;
    final theme = Theme.of(context);

    final playerList = stats.playerStats.values.toList()
      ..sort((a, b) => b.totalScore.compareTo(a.totalScore));

    return Scaffold(
      appBar: AppBar(
        title: const Text('İstatistikler'),
        actions: [
          if (stats.totalRoundsPlayed > 0)
            IconButton(
              tooltip: 'İstatistikleri Sıfırla',
              icon: Icon(Icons.delete_sweep_outlined, color: theme.colorScheme.secondary),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: theme.colorScheme.surface,
                    title: const Text('İstatistikler Sıfırlansın mı?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Vazgeç'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.secondary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Sıfırla'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await provider.resetStats();
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Özet Kartları
              Row(
                children: [
                  _statBox(context, 'Toplam Oyun', '${stats.totalGamesPlayed}', theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  _statBox(context, 'Toplam Tur', '${stats.totalRoundsPlayed}', theme.colorScheme.tertiary),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _statBox(context, 'Masum Galibiyeti', '${stats.innocentWins}', theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  _statBox(
                    context,
                    'Casus Galibiyeti',
                    '${stats.spyWins + stats.whiteSoloWins}',
                    theme.colorScheme.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Oyuncu Sıralaması (Tüm Zamanlar)',
                style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: playerList.isEmpty
                    ? Center(
                        child: Text(
                          'Henüz istatistik kaydı oluşmadı.',
                          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white54),
                        ),
                      )
                    : ListView.separated(
                        itemCount: playerList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final p = playerList[index];
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: index == 0
                                      ? theme.colorScheme.tertiary
                                      : theme.colorScheme.primary.withValues(alpha: 0.2),
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      color: index == 0 ? const Color(0xFF1A1A24) : Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.name, style: theme.textTheme.titleLarge),
                                      Text(
                                        '${p.gamesPlayed} Oyun • ${p.gameWins} Birincilik • ${p.roundsPlayed} Tur',
                                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${p.totalScore} P',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: theme.colorScheme.tertiary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statBox(BuildContext context, String label, String value, Color color) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(value, style: theme.textTheme.headlineMedium?.copyWith(color: color)),
            const SizedBox(height: 4),
            Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}