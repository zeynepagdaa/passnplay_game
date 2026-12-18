import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/player.dart';
import '../models/word_pair.dart';
import '../state/game_provider.dart';
import '../widgets/report_word_dialog.dart';
import '../widgets/word_tag_chip.dart';
import 'home_screen.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key});

  void _showAddPlayerDialog(BuildContext context, GameProvider provider) {
    final controller = TextEditingController();
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'YENİ OYUNCU',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
          textAlign: TextAlign.center,
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: theme.textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Oyuncu Adı',
            hintStyle: theme.textTheme.bodyMedium?.copyWith(color: Colors.white38),
            filled: true,
            fillColor: theme.scaffoldBackgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İPTAL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: const Color(0xFF1A1A24),
            ),
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                provider.addPlayerMidGame(controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            child: const Text('EKLE'),
          ),
        ],
      ),
    );
  }

  void _showRemovePlayerConfirmation(
    BuildContext context,
    GameProvider provider,
    Player player,
  ) {
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: theme.colorScheme.secondary, width: 2),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'OYUNCUYU ÇIKAR?',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.secondary,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          '${player.name} oyundan çıkarılsın mı?\n(Mevcut skoru silinecektir)',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('VAZGEÇ', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.secondary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              try {
                provider.removePlayerMidGame(player.id);
                Navigator.pop(ctx);
              } catch (_) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Oyunda en az 3 kişi kalmalıdır!'),
                    backgroundColor: theme.colorScheme.secondary,
                  ),
                );
              }
            },
            child: const Text('ÇIKAR'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final rankedPlayers = provider.playersByScoreDesc();
    final theme = Theme.of(context);
    final round = provider.currentRound;
    final isRoundPairRemoved = round != null &&
        provider.wordReports.any(
          (r) =>
              r.removedFromLibrary &&
              (r.pairId != null
                  ? r.pairId == round.wordPair.id
                  : r.pairKey == round.wordPair.key),
        );

    final currentRoundNum = round?.roundNumber ?? 1;
    final nextRoundNum = currentRoundNum + 1;
    final nextButtonLabel = nextRoundNum <= roundsPerBlock
        ? 'SONRAKİ TUR ($nextRoundNum/$roundsPerBlock)'
        : '$nextRoundNum. TURU BAŞLAT';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('TUR SONUCU', style: theme.textTheme.headlineMedium),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (round != null) ...[
                _RoundWordsCard(
                  pair: round.wordPair,
                  isRemoved: isRoundPairRemoved,
                ),
                const SizedBox(height: 16),
              ],

              Text(
                'SKOR TABLOSU',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Oyuncuyu çıkarmak için adına dokunun',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white38,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),

              // Skor Tablosu ve Oyuncu Ekleme Listesi
              Expanded(
                child: ListView.builder(
                  itemCount: rankedPlayers.length + 1,
                  itemBuilder: (context, index) {
                    if (index == rankedPlayers.length) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _showAddPlayerDialog(context, provider),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: theme.colorScheme.primary.withValues(alpha: 0.4),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.person_add_alt_1_rounded,
                                  color: theme.colorScheme.primary,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'OYUNCU EKLE',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final player = rankedPlayers[index];
                    final isLeader = index == 0 && player.score > 0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showRemovePlayerConfirmation(
                          context,
                          provider,
                          player,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isLeader
                                  ? theme.colorScheme.tertiary.withValues(alpha: 0.6)
                                  : Colors.white12,
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: isLeader
                                    ? theme.colorScheme.tertiary
                                    : theme.colorScheme.primary.withValues(alpha: 0.2),
                                child: Text(
                                  player.name.isNotEmpty
                                      ? player.name[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    color: isLeader
                                        ? const Color(0xFF1A1A24)
                                        : theme.colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  player.name,
                                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 17),
                                ),
                              ),
                              Text(
                                '${player.score} P',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: isLeader
                                      ? theme.colorScheme.tertiary
                                      : theme.colorScheme.secondary,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.remove_circle_outline_rounded,
                                color: Colors.white24,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),

              // Alt Aksiyon Butonları (10. Tur Kontrol Noktası veya Normal Sonraki Tur)
              if (provider.isTenRoundCheckpoint) ...[
                Text(
                  '$currentRoundNum Tur Tamamlandı!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.secondary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () {
                          provider.recordRoundStats();
                          provider.recordFinalGameStats();
                          provider.resetGame();
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const HomeScreen()),
                            (route) => false,
                          );
                        },
                        child: const Text('OYUNU BİTİR'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: const Color(0xFF1A1A24),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () {
                          provider.recordRoundStats();
                          final err = provider.continueNextRound();
                          if (err != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(err),
                                backgroundColor: theme.colorScheme.secondary,
                              ),
                            );
                          }
                        },
                        child: const Text('DEVAM ET'),
                      ),
                    ),
                  ],
                ),
              ] else
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: const Color(0xFF1A1A24),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () {
                    provider.recordRoundStats();
                    final err = provider.continueNextRound();
                    if (err != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(err),
                          backgroundColor: theme.colorScheme.secondary,
                        ),
                      );
                    }
                  },
                  child: Text(nextButtonLabel),
                ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tur sonunda açığa çıkan Ana Kelime ve Siyah Kelime çiftini gösterir ve
/// şikayet diyaloğuna erişim sağlar.
class _RoundWordsCard extends StatelessWidget {
  final WordPair pair;
  final bool isRemoved;

  const _RoundWordsCard({
    required this.pair,
    required this.isRemoved,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Turun Kelimeleri',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                        color: Colors.white54,
                      ),
                    ),
                    WordTagChip(tag: pair.tag),
                  ],
                ),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: pair.mainWord,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const TextSpan(
                        text: '  →  ',
                        style: TextStyle(color: Colors.white38),
                      ),
                      TextSpan(
                        text: pair.spyWord,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isRemoved ? 'Paketten çıkarıldı' : 'Kelimeyi şikayet et',
            icon: Icon(
              isRemoved ? Icons.flag_rounded : Icons.flag_outlined,
              color: isRemoved ? Colors.white38 : theme.colorScheme.secondary,
            ),
            onPressed: isRemoved ? null : () => showReportWordDialog(context, pair),
          ),
        ],
      ),
    );
  }
}