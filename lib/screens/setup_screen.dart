import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/game_state.dart';
import '../state/game_provider.dart';
import '../widgets/rules_drawer.dart';
import 'game_flow_screen.dart';
import 'word_pack_manager_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _nameController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _addPlayer(GameProvider provider) {
    final error = provider.addPlayer(_nameController.text);
    setState(() => _error = error);
    if (error == null) _nameController.clear();
  }

  Future<void> _showSaveGroupDialog(BuildContext context, GameProvider provider) async {
    if (provider.players.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Grubu kaydetmek için en az 3 oyuncu eklemelisiniz.'),
          backgroundColor: Theme.of(context).colorScheme.secondary,
        ),
      );
      return;
    }

    final controller = TextEditingController();
    String? dialogError;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(ctx).colorScheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Grubu Kaydet',
            style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                  color: Theme.of(ctx).colorScheme.tertiary,
                ),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: Theme.of(ctx).textTheme.bodyLarge,
            decoration: InputDecoration(
              hintText: 'Örn: Yurt Tayfası',
              errorText: dialogError,
              filled: true,
              fillColor: Theme.of(ctx).scaffoldBackgroundColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.tertiary,
                foregroundColor: const Color(0xFF1A1A24),
              ),
              onPressed: () {
                final err = provider.saveCurrentGroup(controller.text);
                if (err != null) {
                  setDialogState(() => dialogError = err);
                } else {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Grup kaydedildi!'),
          backgroundColor: Theme.of(context).colorScheme.primary,
        ),
      );
    }
  }

  void _showSavedGroupsSheet(BuildContext context, GameProvider provider) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer<GameProvider>(
          builder: (ctx, p, _) {
            final groups = p.savedGroups;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Kayıtlı Gruplar',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (groups.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Henüz kayıtlı grup yok.\nOyuncuları ekleyip sağ üstteki kaydet simgesine basabilirsin.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white54),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: groups.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, index) {
                            final group = groups[index];
                            return Container(
                              decoration: BoxDecoration(
                                color: theme.scaffoldBackgroundColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ListTile(
                                title: Text(group.name, style: theme.textTheme.titleLarge),
                                subtitle: Text(
                                  '${group.playerNames.length} Oyuncu: ${group.playerNames.join(', ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: theme.colorScheme.secondary,
                                  ),
                                  onPressed: () => p.deleteSavedGroup(group.id),
                                ),
                                onTap: () {
                                  p.loadSavedGroup(group);
                                  Navigator.pop(ctx);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final playerCount = provider.players.length;
    final hasEnoughPlayers = playerCount >= 3;
    final theme = Theme.of(context);

    return Scaffold(
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: Text(
          'Casus Kim?',
          style: theme.textTheme.headlineMedium,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Grubu Kaydet',
            icon: Icon(
              Icons.bookmark_add_outlined,
              color: hasEnoughPlayers ? theme.colorScheme.tertiary : Colors.white38,
              size: 26,
            ),
            onPressed: () => _showSaveGroupDialog(context, provider),
          ),
          IconButton(
            tooltip: 'Kayıtlı Gruplar',
            icon: Badge(
              isLabelVisible: provider.savedGroups.isNotEmpty,
              backgroundColor: theme.colorScheme.secondary,
              label: Text(
                '${provider.savedGroups.length}',
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
              child: Icon(
                Icons.groups_rounded,
                color: theme.colorScheme.primary,
                size: 26,
              ),
            ),
            onPressed: () => _showSavedGroupsSheet(context, provider),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Üst Başlık & Oyuncu Sayısı Rozeti
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Oyun Kurulumu', style: theme.textTheme.headlineMedium),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      '$playerCount Oyuncu',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Oyuncu Ekleme Input Kartı
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameController,
                        style: theme.textTheme.bodyLarge,
                        decoration: InputDecoration(
                          hintText: 'Oyuncu adı yazın...',
                          hintStyle: theme.textTheme.bodyMedium,
                          errorText: _error,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        onSubmitted: (_) => _addPlayer(provider),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: const Color(0xFF1A1A24),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        elevation: 0,
                      ),
                      onPressed: () => _addPlayer(provider),
                      child: Text(
                        'Ekle',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF1A1A24),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Oyuncu Listesi
              Expanded(
                child: playerCount == 0
                    ? Center(
                        child: Text(
                          'Henüz oyuncu eklenmedi.\nBaşlamak için isim yazıp ekleyin.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white54,
                            height: 1.5,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: playerCount,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final player = provider.players[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                              leading: CircleAvatar(
                                backgroundColor: theme.colorScheme.tertiary,
                                child: Text(
                                  '${index + 1}',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: const Color(0xFF1A1A24),
                                  ),
                                ),
                              ),
                              title: Text(player.name, style: theme.textTheme.titleLarge),
                              trailing: IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: theme.colorScheme.secondary,
                                ),
                                onPressed: () => provider.removePlayer(player.id),
                              ),
                            ),
                          );
                        },
                      ),
              ),

              if (!hasEnoughPlayers)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Oyun için en az 3 oyuncu gerekir.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 8),

              // Kelime Paketleri Butonu
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: theme.colorScheme.surface,
                  side: BorderSide(
                    color: theme.colorScheme.primary.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: Icon(
                  Icons.library_books_rounded,
                  color: theme.colorScheme.primary,
                  size: 24,
                ),
                label: Text(
                  'Kelime Paketleri (${provider.selectedPackIds.length} seçili)',
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WordPackManagerScreen()),
                ),
              ),
              const SizedBox(height: 14),

              // Casus Modu Seçimi
              SegmentedButton<SpyMode>(
                segments: [
                  ButtonSegment(
                    value: SpyMode.blackOnly,
                    label: Text('Siyah', style: theme.textTheme.bodyLarge),
                  ),
                  ButtonSegment(
                    value: SpyMode.whiteOnly,
                    label: Text('Beyaz', style: theme.textTheme.bodyLarge),
                  ),
                  ButtonSegment(
                    value: SpyMode.mixed,
                    label: Text('Karışık', style: theme.textTheme.bodyLarge),
                  ),
                ],
                selected: {provider.selectedSpyMode},
                onSelectionChanged: (Set<SpyMode> newSelection) {
                  provider.setSpyMode(newSelection.first);
                },
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                    if (states.contains(WidgetState.selected)) {
                      return theme.colorScheme.secondary;
                    }
                    return theme.colorScheme.surface;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return Colors.white70;
                  }),
                ),
              ),
              const SizedBox(height: 14),

              // Casus Sayısı (1 .. oyuncu sayısının %30'u)
              _SpyCountSelector(
                count: provider.selectedSpyCount,
                max: provider.maxSelectableSpyCount,
                mode: provider.selectedSpyMode,
                enabled: hasEnoughPlayers,
                onChanged: provider.setSpyCount,
              ),
              const SizedBox(height: 14),

              // Oyunu Başlat Butonu
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasEnoughPlayers
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surface,
                  foregroundColor: const Color(0xFF1A1A24),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  elevation: 0,
                ),
                onPressed: hasEnoughPlayers
                    ? () {
                        final error = provider.startGame();
                        if (error != null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                error,
                                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                              ),
                              backgroundColor: theme.colorScheme.secondary,
                            ),
                          );
                          return;
                        }
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => const GameFlowScreen()),
                        );
                      }
                    : null,
                child: Text(
                  'OYUNU BAŞLAT',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: hasEnoughPlayers ? const Color(0xFF1A1A24) : Colors.white38,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Casus sayısı seçici: 1 ile (oyuncu sayısının %30'u, en az 1) arasında.
class _SpyCountSelector extends StatelessWidget {
  final int count;
  final int max;
  final SpyMode mode;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const _SpyCountSelector({
    required this.count,
    required this.max,
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  String _hint() {
    if (!enabled) return 'Casus sayısını seçmek için en az 3 oyuncu ekleyin.';
    if (max == 1) return 'Bu oyuncu sayısında en fazla 1 casus olabilir (%30 kuralı).';
    if (mode == SpyMode.mixed && count == 1) {
      return 'Tek casus: Siyah ya da Beyaz kart rastgele seçilir.';
    }
    if (mode == SpyMode.mixed) {
      return 'Siyah ve Beyaz kartlar olabildiğince eşit dağıtılır.';
    }
    return "En fazla $max casus (oyuncu sayısının %30'u).";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canDecrease = enabled && count > 1;
    final canIncrease = enabled && count < max;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Casus sayısı', style: theme.textTheme.bodyLarge),
              ),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline_rounded),
                color: theme.colorScheme.secondary,
                onPressed: canDecrease ? () => onChanged(count - 1) : null,
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                color: theme.colorScheme.primary,
                onPressed: canIncrease ? () => onChanged(count + 1) : null,
              ),
            ],
          ),
          Text(_hint(), style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}
