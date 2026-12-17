import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';
import '../widgets/rules_drawer.dart';

class VotingScreen extends StatefulWidget {
  final ValueChanged<bool Function()>? onRegisterBackHandler;
  final ValueChanged<bool Function()>? onUnregisterBackHandler;

  const VotingScreen({
    super.key,
    this.onRegisterBackHandler,
    this.onUnregisterBackHandler,
  });

  @override
  State<VotingScreen> createState() => _VotingScreenState();
}

class _VotingScreenState extends State<VotingScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String? _selectedVoterId;

  @override
  void initState() {
    super.initState();
    widget.onRegisterBackHandler?.call(_handleBackPress);
  }

  @override
  void dispose() {
    widget.onUnregisterBackHandler?.call(_handleBackPress);
    super.dispose();
  }

  bool _handleBackPress() {
    if (!mounted) return false;
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return true;
    }
    if (_selectedVoterId != null) {
      setState(() => _selectedVoterId = null);
      return true;
    }
    return false;
  }

  void _castVote(BuildContext context, GameProvider provider, String targetId) {
    if (_selectedVoterId == null) return;

    provider.submitVote(_selectedVoterId!, targetId);

    setState(() {
      _selectedVoterId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final theme = Theme.of(context);
    final round = provider.currentRound;

    if (round == null) {
      return const Scaffold(body: Center(child: Text('Aktif tur bulunamadı.')));
    }

    final activePlayerIds = round.activeOrder;
    final players =
        provider.players.where((p) => activePlayerIds.contains(p.id)).toList();
    final votes = round.votes;
    final allVoted = votes.length == activePlayerIds.length;

    // Eşit oy sonrası yeniden oylama: sadece eşit kalan adaylara oy verilebilir.
    final tieCandidateIds = round.voteCandidates;
    final isRevote = tieCandidateIds.isNotEmpty;
    final targets = isRevote
        ? players.where((p) => tieCandidateIds.contains(p.id)).toList()
        : players;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF1A1A24),
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: const Text(
          'OYLAMA',
          style: TextStyle(fontFamily: 'Bungee'),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        // İkinci aşamadaysak geri dönme butonu göster
        leading: _selectedVoterId != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => setState(() => _selectedVoterId = null),
              )
            : null,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(
            children: [
              Text(
                allVoted
                    ? 'OYLAMA TAMAMLANDI'
                    : (_selectedVoterId == null
                        ? 'KİM OY VERİYOR?'
                        : 'KİMİ ELİYORSUN?'),
                style: TextStyle(
                  fontFamily: 'Bungee',
                  color: theme.colorScheme.primary,
                  fontSize: 22,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                allVoted
                    ? 'Sonuçları görmek için devam et'
                    : (_selectedVoterId == null
                        ? 'Listeden kendi ismini seç'
                        : 'Kendine oy veremezsin'),
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 24),

              if (isRevote) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: theme.colorScheme.tertiary.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    'EŞİT OY! Yeniden oylama: ${targets.map((p) => p.name).join(', ')}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.colorScheme.tertiary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Seçmen / Hedef Izgarası
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.0,
                  ),
                  itemCount:
                      _selectedVoterId == null ? players.length : targets.length,
                  itemBuilder: (context, index) {
                    final player =
                        (_selectedVoterId == null ? players : targets)[index];

                    if (_selectedVoterId == null) {
                      // STAGE 1: SEÇMEN SEÇİMİ
                      final hasVoted = votes.containsKey(player.id);
                      return _VoteCard(
                        name: player.name,
                        icon: hasVoted
                            ? Icons.check_circle_rounded
                            : Icons.how_to_vote_rounded,
                        color: hasVoted
                            ? Colors.greenAccent
                            : theme.colorScheme.primary,
                        isDisabled: hasVoted, // Zaten oy verdiyse tıklanamaz
                        onTap: () =>
                            setState(() => _selectedVoterId = player.id),
                      );
                    } else {
                      // STAGE 2: KİME OY VERİLDİĞİ (HEDEF SEÇİMİ)
                      final isSelf = player.id == _selectedVoterId;
                      return _VoteCard(
                        name: player.name,
                        icon: isSelf
                            ? Icons.block_rounded
                            : Icons.person_remove_rounded,
                        color: isSelf ? Colors.white24 : Colors.pinkAccent,
                        isDisabled: isSelf, // Kendine oy veremez
                        onTap: () => _castVote(context, provider, player.id),
                      );
                    }
                  },
                ),
              ),

              const SizedBox(height: 16),

              // SONUÇLARI GÖR Butonu (Sadece herkes oy verdiğinde çıkar)
              if (allVoted)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () {
                      provider.resolveVotingResult();
                    },
                    child: const Text(
                      'SONUÇLARI GÖR',
                      style: TextStyle(
                        fontFamily: 'Bungee',
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

// Ortak Kart Bileşeni
class _VoteCard extends StatelessWidget {
  final String name;
  final IconData icon;
  final Color color;
  final bool isDisabled;
  final VoidCallback onTap;

  const _VoteCard({
    required this.name,
    required this.icon,
    required this.color,
    required this.isDisabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isDisabled ? null : onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDisabled ? Colors.white12 : color.withValues(alpha: 0.5),
            width: isDisabled ? 1 : 2,
          ),
          boxShadow: isDisabled
              ? []
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isDisabled ? Colors.white24 : color, size: 42),
              const SizedBox(height: 12),
              Text(
                name,
                style: TextStyle(
                  fontFamily: 'Bungee',
                  color: isDisabled ? Colors.white24 : Colors.white,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}