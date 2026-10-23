import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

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
      backgroundColor: const Color(0xFF1A1A24),
      drawer: const RulesDrawer(),
      appBar: AppBar(
        title: Text(
          'TARTIŞMA',
          style: GoogleFonts.bungee(),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(
            children: [
              Text(
                "SERBEST TARTIŞMA",
                style: GoogleFonts.bungee(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Kelimeni unuttuysan kartına tıkla.\nHerkes hazır olduğunda oylamaya geçin.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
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
                    
                    return _SecretPlayerCard(
                      playerName: player.name,
                      word: word,
                    );
                  },
                ),
              ),
              
              const SizedBox(height: 16),
              // Oylamaya Geç Butonu
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error, // Dikkat çekici buton
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => provider.proceedToVoting(),
                  child: Text(
                    'OYLAMAYA GEÇ',
                    style: GoogleFonts.bungee(fontSize: 16),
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

class _SecretPlayerCard extends StatelessWidget {
  final String playerName;
  final String word;

  const _SecretPlayerCard({
    required this.playerName,
    required this.word,
  });

  void _showIdentityConfirmation(BuildContext context) {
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
          style: GoogleFonts.bungee(color: Theme.of(context).colorScheme.primary, fontSize: 16),
          textAlign: TextAlign.center,
        ),
        content: Text(
          "Sen gerçekten $playerName misin?\n\nKimsenin ekrana bakmadığından emin ol.",
          style: const TextStyle(color: Colors.white, fontSize: 15),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("HAYIR", style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.pop(context); 
              _showHoldToReveal(context);
            },
            child: const Text("EVET, BENİM", style: TextStyle(fontWeight: FontWeight.bold)),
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
          side: const BorderSide(color: Colors.pinkAccent, width: 2),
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
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4) ,
            width: 1.5
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.fingerprint_rounded, 
                  color: Theme.of(context).colorScheme.primary, 
                  size: 36
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  playerName,
                  style: GoogleFonts.bungee(color: Colors.white, fontSize: 14),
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
        const Text(
          "Gizli Kelimen:",
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: _isRevealed ? Colors.pinkAccent.withValues(alpha: 0.1) : Colors.black26,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isRevealed ? Colors.pinkAccent : Colors.white12,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              _isRevealed ? widget.word : "???",
              style: GoogleFonts.bungee(
                color: _isRevealed ? Colors.white : Colors.white24,
                fontSize: 22,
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
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.visibility, color: Colors.black),
                SizedBox(width: 8),
                Text(
                  "BASILI TUT",
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}