import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';
import 'home_screen.dart';

class FinalScoreScreen extends StatelessWidget {
  const FinalScoreScreen({super.key});

  Future<void> _showSaveGroupDialog(BuildContext context, GameProvider provider) async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).colorScheme.surface,
        title: const Text('Grubu Kaydet'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Örn: Yurt Tayfası'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () {
              final err = provider.saveCurrentGroup(controller.text);
              if (err == null) Navigator.pop(ctx, true);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Grup kaydedildi! Ana ekrandan tekrar oynayabilirsiniz.'),
          backgroundColor: Theme.of(context).colorScheme.primary,
        ),
      );
    }
  }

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

              // Grubu Kaydet Butonu
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.colorScheme.surface,
                  side: BorderSide(color: theme.colorScheme.primary),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(Icons.bookmark_add_outlined, color: theme.colorScheme.primary),
                label: const Text('BU GRUBU KAYDET', style: TextStyle(color: Colors.white)),
                onPressed: () => _showSaveGroupDialog(context, provider),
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
                    MaterialPageRoute(builder: (_) => const HomeScreen()),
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