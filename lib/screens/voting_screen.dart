import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/voting_flow.dart';
import '../models/player.dart';
import '../state/game_provider.dart';
import '../widgets/rules_drawer.dart';

/// Oylama ekranı. Akış: 1) Kim oy veriyor? -> 2) Kimi eliyor? -> 3) ONAYLA.
///
/// Oy geri alınamaz (son oyla tur sonuçlanır), bu yüzden hedefe dokunmak oyu
/// hemen vermez; seçim vurgulanır ve "OYU ONAYLA" ile teslim edilir.
/// Durum kuralları [VotingFlow] içindedir (birim testli).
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
  final VotingFlow _flow = VotingFlow();
  bool _submitting = false;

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

  /// Geri tuşu sırası: çekmece -> bekleyen hedef -> seçmen -> (üst katman çıkışı).
  bool _handleBackPress() {
    if (!mounted) return false;
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return true;
    }
    if (_flow.back()) {
      setState(() {});
      return true;
    }
    return false;
  }

  void _toast(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  void _onVoterTap(
    Player player,
    Set<String> activeIds,
    Set<String> votedIds,
  ) {
    final error = _flow.selectVoter(
      player.id,
      activeIds: activeIds,
      votedIds: votedIds,
    );
    if (error == null) {
      HapticFeedback.selectionClick();
      setState(() {});
    } else if (error == VoteSelectionError.alreadyVoted) {
      _toast('${player.name} zaten oy kullandı.');
    } else {
      _toast('Bu oyuncu oylamada değil.');
    }
  }

  void _onTargetTap(Player player, Set<String> allowedTargetIds) {
    final error = _flow.selectTarget(
      player.id,
      allowedTargetIds: allowedTargetIds,
    );
    if (error == null) {
      HapticFeedback.selectionClick();
      setState(() {});
    } else if (error == VoteSelectionError.self) {
      _toast('Kendine oy veremezsin.');
    } else if (error == VoteSelectionError.notAllowed) {
      _toast('Yeniden oylamada sadece eşit oy alanlara oy verilebilir.');
    }
  }

  void _confirm(GameProvider provider) {
    if (_submitting) return;
    final submission = _flow.confirm();
    if (submission == null) return;
    _submitting = true;
    HapticFeedback.mediumImpact();
    try {
      provider.submitVote(submission.voterId, submission.targetId);
    } catch (_) {
      _toast('Oy kaydedilemedi. Lütfen tekrar dene.');
    }
    if (mounted) setState(() => _submitting = false);
  }

  String _nameOf(List<Player> players, String? id) {
    if (id == null) return '';
    for (final p in players) {
      if (p.id == id) return p.name;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final theme = Theme.of(context);
    final round = provider.currentRound;

    if (round == null) {
      return const Scaffold(body: Center(child: Text('Aktif tur bulunamadı.')));
    }

    final activeIds = round.activeOrder.toSet();
    final votedIds = round.votes.keys.toSet();
    final players =
        provider.players.where((p) => activeIds.contains(p.id)).toList();
    final total = activeIds.length;
    final done = votedIds.length;
    final allVoted = total > 0 && done == total;

    // Eşit oy sonrası yeniden oylama: sadece eşit kalan adaylara oy verilebilir.
    final tieCandidateIds = round.voteCandidates;
    final isRevote = tieCandidateIds.isNotEmpty;
    final targets = isRevote
        ? players.where((p) => tieCandidateIds.contains(p.id)).toList()
        : players;
    final allowedTargetIds = targets.map((p) => p.id).toSet();

    // Dışarıdan değişen durum (yeniden oylama vb.) geçersiz seçimi temizler.
    _flow.sanitize(
      activeIds: activeIds,
      votedIds: votedIds,
      allowedTargetIds: allowedTargetIds,
    );

    final pickingVoter = _flow.isPickingVoter;
    final voterName = _nameOf(players, _flow.voterId);
    final targetName = _nameOf(players, _flow.pendingTargetId);
    final remaining = total - done;
    final list = pickingVoter ? players : targets;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF1A1A24),
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: const Text(
          'OYLAMA',
          style: TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        // İkinci aşamadaysak geri dönme butonu göster
        leading: pickingVoter
            ? null
            : IconButton(
                tooltip: 'Geri',
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => setState(() => _flow.back()),
              ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            children: [
              Text(
                allVoted
                    ? 'OYLAMA TAMAMLANDI'
                    : (pickingVoter ? 'KİM OY VERİYOR?' : 'KİMİ ELİYORSUN?'),
                style: TextStyle(
                  fontFamily: 'Fredoka',
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                  fontSize: 24,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                allVoted
                    ? 'Sonuçları görmek için devam et'
                    : (pickingVoter
                        ? 'Listeden kendi ismini seç'
                        : (_flow.hasPendingTarget
                            ? 'Seçimini onayla ya da başka birine dokun'
                            : 'Elemek istediğin kişiye dokun')),
                style: const TextStyle(color: Colors.white70, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),

              // İlerleme: kaç kişi oy kullandı
              _ProgressHeader(done: done, total: total, remaining: remaining),
              const SizedBox(height: 12),

              // Kimin oy verdiği (yanlış kişi adına oy verilmesin)
              if (!pickingVoter) ...[
                _VoterChip(name: voterName),
                const SizedBox(height: 12),
              ],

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
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        (list.length > 6 || constraints.maxWidth > 560) ? 3 : 2;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 8),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: columns == 2 ? 1.15 : 1.0,
                      ),
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final player = list[index];

                        if (pickingVoter) {
                          // 1. AŞAMA: SEÇMEN SEÇİMİ
                          final hasVoted = votedIds.contains(player.id);
                          return _VoteCard(
                            name: player.name,
                            icon: hasVoted
                                ? Icons.check_circle_rounded
                                : Icons.how_to_vote_rounded,
                            color: hasVoted
                                ? Colors.greenAccent
                                : theme.colorScheme.primary,
                            state: hasVoted
                                ? _CardState.disabled
                                : _CardState.normal,
                            caption: hasVoted ? 'Oy verdi' : null,
                            semanticsLabel: hasVoted
                                ? '${player.name}, oy verdi'
                                : '${player.name}, oy vermek için dokun',
                            onTap: () =>
                                _onVoterTap(player, activeIds, votedIds),
                          );
                        }

                        // 2. AŞAMA: HEDEF SEÇİMİ (oy ONAYLA ile verilir)
                        final isSelf = player.id == _flow.voterId;
                        final isPending = player.id == _flow.pendingTargetId;
                        return _VoteCard(
                          name: player.name,
                          icon: isSelf
                              ? Icons.block_rounded
                              : (isPending
                                  ? Icons.check_circle_rounded
                                  : Icons.person_remove_rounded),
                          color: isSelf ? Colors.white24 : Colors.pinkAccent,
                          state: isSelf
                              ? _CardState.disabled
                              : (isPending
                                  ? _CardState.selected
                                  : _CardState.normal),
                          caption: isSelf ? 'Kendin' : null,
                          semanticsLabel: isSelf
                              ? '${player.name}, kendine oy veremezsin'
                              : (isPending
                                  ? '${player.name}, seçildi'
                                  : '${player.name}, elemek için dokun'),
                          onTap: () => _onTargetTap(player, allowedTargetIds),
                        );
                      },
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),

              // Alt alan: onay çubuğu / ipucu / sonuç butonu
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
                      try {
                        provider.resolveVotingResult();
                      } catch (_) {
                        _toast('Sonuç hesaplanamadı. Lütfen tekrar dene.');
                      }
                    },
                    child: const Text(
                      'SONUÇLARI GÖR',
                      style: TextStyle(
                        fontFamily: 'Fredoka',
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                )
              else if (_flow.hasPendingTarget)
                _ConfirmBar(
                  voterName: voterName,
                  targetName: targetName,
                  enabled: !_submitting,
                  onCancel: () => setState(_flow.cancelTarget),
                  onConfirm: () => _confirm(provider),
                )
              else
                const SizedBox(height: 56),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// "3 / 6 oy kullanıldı" + ilerleme çubuğu.
class _ProgressHeader extends StatelessWidget {
  final int done;
  final int total;
  final int remaining;

  const _ProgressHeader({
    required this.done,
    required this.total,
    required this.remaining,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = total == 0 ? 0.0 : done / total;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            backgroundColor: Colors.white12,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          remaining > 0
              ? '$done / $total oy kullanıldı • $remaining kişi kaldı'
              : '$done / $total oy kullanıldı',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }
}

/// İkinci adımda "kim oy veriyor" hatırlatması.
class _VoterChip extends StatelessWidget {
  final String name;
  const _VoterChip({required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.how_to_vote_rounded, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            'Oy veren: $name',
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hedef seçildikten sonra çıkan onay çubuğu.
class _ConfirmBar extends StatelessWidget {
  final String voterName;
  final String targetName;
  final bool enabled;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  const _ConfirmBar({
    required this.voterName,
    required this.targetName,
    required this.enabled,
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.pinkAccent.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$voterName  ➜  $targetName',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: enabled ? onCancel : null,
                  child: const Text('VAZGEÇ'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.pinkAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: enabled ? onConfirm : null,
                  child: const Text(
                    'OYU ONAYLA',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _CardState { normal, selected, disabled }

/// Ortak kart bileşeni. Devre dışı kartlar da dokunulabilir: neden devre dışı
/// olduğunu söyleyen kısa bir uyarı gösterilir (sessiz tepkisizlik yok).
class _VoteCard extends StatelessWidget {
  final String name;
  final IconData icon;
  final Color color;
  final _CardState state;
  final String? caption;
  final String semanticsLabel;
  final VoidCallback onTap;

  const _VoteCard({
    required this.name,
    required this.icon,
    required this.color,
    required this.state,
    required this.semanticsLabel,
    required this.onTap,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabled = state == _CardState.disabled;
    final selected = state == _CardState.selected;
    final borderColor = disabled
        ? Colors.white12
        : (selected ? color : color.withValues(alpha: 0.5));

    return Semantics(
      button: true,
      enabled: !disabled,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        color: selected ? color.withValues(alpha: 0.16) : theme.colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: borderColor,
            width: selected ? 3 : (disabled ? 1 : 2),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            // İçerik kart boyutuna sığacak şekilde ölçeklenir: 7+ oyuncuda
            // (3 sütun) ya da büyük sistem yazı tipinde taşma olmaz.
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: disabled ? Colors.white24 : color, size: 38),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Fredoka',
                          fontWeight: FontWeight.w700,
                          color: disabled ? Colors.white38 : Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (caption != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        caption!,
                        style: const TextStyle(fontSize: 11, color: Colors.white38),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
