import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';
import '../widgets/rules_drawer.dart';
import '../models/card_assignment.dart';

class DiscussionScreen extends StatelessWidget {
  const DiscussionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();
    final players = provider.players;

    return Scaffold(
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: Text(
          'TARTIŞMA',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: Icon(
                Icons.help_outline,
                color: Theme.of(context).colorScheme.primary, // #00E5FF
                size: 28,
              ),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(
            children: [
              Text(
                "SERBEST TARTIŞMA",
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                "Kelimeni unuttuysan kartına tıkla.\nHerkes ipucu verdiğinde oylamaya geçebilirsiniz.",
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 24),

              // Kart Izgarası
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: players.length,
                  itemBuilder: (context, index) {
                    final player = players[index];
                    final currentRound = provider.currentRound;
                    final assignment = currentRound?.assignments.firstWhere(
                      (a) => a.playerId == player.id,
                      orElse: () => throw StateError('Oyuncunun ataması bulunamadı'),
                    );

                    final word = assignment?.cardType == CardType.black
                        ? currentRound?.wordPair.spyWord ?? "Bilinmiyor"
                        : assignment?.cardType == CardType.white
                            ? "Sen Beyaz Casussun!"
                            : currentRound?.wordPair.mainWord ?? "Bilinmiyor";

                    // Sadece elenmemiş (aktif) oyuncuların kartları tıklanabilir/görünür olsun
                    final isActive = currentRound?.activeOrder.contains(player.id) ?? true;

                    if (!isActive) {
                      return Opacity(
                        opacity: 0.3,
                        child: _SecretPlayerCard(
                          playerName: player.name,
                          word: "ELENDİ",
                          isActive: false,
                        ),
                      );
                    }

                    return _SecretPlayerCard(
                      playerName: player.name,
                      word: word,
                      isActive: true,
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // 1 Tur Daha Konuş & Oylamaya Geç Butonları
              if (provider.isDiscussionRoundComplete) ...[
                Text(
                  "Herkes ipucunu verdi!",
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Theme.of(context).colorScheme.tertiary, // Vurgu Sarı
                      ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.surface,
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
                        ),
                        onPressed: () => provider.restartDiscussionTurn(),
                        child: const Text(
                          "1 TUR DAHA KONUŞ",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.secondary, // Kırmızımsı Pembe
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
                        ),
                        onPressed: () => provider.proceedToVoting(),
                        child: const Text(
                          "OYLAMAYA GEÇ",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                // Sıra Devam Ederken (Sadece Sıradakine Geç veya Oylamaya Direk Geçilebilir)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "İpucu Sırası:",
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        // Motorun `getPlayerAwaitingClue` ile o anki oyuncu ID'sini alıp ismini buluyoruz
                        provider.players.firstWhere(
                              (p) => p.id == provider.engine?.getPlayerAwaitingClue(),
                              orElse: () => provider.players.first,
                            ).name,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: Theme.of(context).colorScheme.tertiary,
                            ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => provider.advanceDiscussionTurn(),
                          child: const Text("SIRADAKİNE GEÇ"),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecretPlayerCard extends StatelessWidget {
  final String playerName;
  final String word;
  final bool isActive;

  const _SecretPlayerCard({
    required this.playerName,
    required this.word,
    required this.isActive,
  });

  void _showIdentityConfirmation(BuildContext context) {
    if (!isActive) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          "KİMLİK ONAYI",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          "Sen gerçekten $playerName misin?\n\nKimsenin ekrana bakmadığından emin ol.",
          style: Theme.of(context).textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "HAYIR",
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showHoldToReveal(context);
            },
            child: const Text("EVET, BENİM"),
          ),
        ],
      ),
    );
  }

  void _showHoldToReveal(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.secondary, width: 2), // #FF3366
          borderRadius: BorderRadius.circular(20),
        ),
        content: _HoldToRevealWidget(word: word),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showIdentityConfirmation(context),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)
                : Colors.white12,
            width: 1.5,
          ),
          boxShadow: isActive ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ] : null,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isActive
                      ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
                      : Colors.white12,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.fingerprint_rounded,
                  color: isActive ? Theme.of(context).colorScheme.primary : Colors.white24,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  playerName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HoldToRevealWidget extends StatefulWidget {
  final String word;
  const _HoldToRevealWidget({required this.word});

  @override
  State<_HoldToRevealWidget> createState() => _HoldToRevealWidgetState();
}

class _HoldToRevealWidgetState extends State<_HoldToRevealWidget> {
  bool _isRevealed = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Gizli Kelimen:",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: _isRevealed
                ? Theme.of(context).colorScheme.secondary.withValues(alpha: 0.1) // #FF3366 arka plan
                : Colors.black26,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isRevealed ? Theme.of(context).colorScheme.secondary : Colors.white12,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              _isRevealed ? widget.word : "???",
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: _isRevealed ? Colors.white : Colors.white24,
                  ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 24),
        GestureDetector(
          onTapDown: (_) => setState(() => _isRevealed = true),
          onTapUp: (_) => setState(() => _isRevealed = false),
          onTapCancel: () => setState(() => _isRevealed = false),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary, // #00E5FF
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.visibility, color: Color(0xFF1A1A24)),
                const SizedBox(width: 8),
                Text(
                  "BASILI TUT",
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF1A1A24),
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}