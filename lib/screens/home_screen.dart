import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';
import '../widgets/rules_drawer.dart';
import '../widgets/feedback_dialog.dart';
import 'setup_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final theme = Theme.of(context);
    final savedGroups = provider.savedGroups;

    return Scaffold(
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: const Text('Casus Oyunu'),
        actions: [
          IconButton(
            tooltip: 'Geri Bildirim',
            icon: Icon(Icons.feedback_outlined, color: theme.colorScheme.tertiary),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const FeedbackDialog(),
            ),
          ),
          Builder(
            builder: (context) => IconButton(
              tooltip: 'Kurallar',
              icon: Icon(Icons.help_outline, color: theme.colorScheme.primary, size: 28),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Yeni Grup Oluştur
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: const Color(0xFF1A1A24),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.group_add_rounded, size: 26),
                label: const Text('YENİ GRUP OLUŞTUR'),
                onPressed: () {
                  provider.clearPlayers();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SetupScreen()),
                  );
                },
              ),
              const SizedBox(height: 12),

              // İstatistikler Butonu
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.colorScheme.surface,
                  side: BorderSide(color: theme.colorScheme.tertiary.withValues(alpha: 0.6)),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: Icon(Icons.bar_chart_rounded, color: theme.colorScheme.tertiary, size: 24),
                label: Text(
                  'İSTATİSTİKLER',
                  style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.tertiary),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StatsScreen()),
                ),
              ),
              const SizedBox(height: 24),

              // Kayıtlı Gruplar Başlığı
              Text(
                'Kayıtlı Gruplarla Yeniden Oyna',
                style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 12),

              Expanded(
                child: savedGroups.isEmpty
                    ? Center(
                        child: Text(
                          'Henüz kayıtlı grup yok.\nKurulumda veya oyun sonunda grubunu kaydedebilirsin.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white54),
                        ),
                      )
                    : ListView.separated(
                        itemCount: savedGroups.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final group = savedGroups[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: theme.colorScheme.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              title: Text(group.name, style: theme.textTheme.titleLarge),
                              subtitle: Text(
                                '${group.playerNames.length} Oyuncu: ${group.playerNames.join(', ')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.play_arrow_rounded,
                                        color: theme.colorScheme.primary, size: 30),
                                    onPressed: () {
                                      provider.loadSavedGroup(group);
                                      Navigator.of(context).push(
                                        MaterialPageRoute(builder: (_) => const SetupScreen()),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline,
                                        color: theme.colorScheme.secondary),
                                    onPressed: () => provider.deleteSavedGroup(group.id),
                                  ),
                                ],
                              ),
                              onTap: () {
                                provider.loadSavedGroup(group);
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => const SetupScreen()),
                                );
                              },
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
}