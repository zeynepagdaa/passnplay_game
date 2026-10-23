import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../state/game_provider.dart';

class RulesDrawer extends StatelessWidget {
  const RulesDrawer({super.key});

  void _showFeedbackDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF232332),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'GERİ BİLDİRİM',
          style: GoogleFonts.bungee(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 16,
          ),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Görüş, öneri veya karşılaştığın hataları iletebilirsin:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 4,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Mesajını buraya yaz...',
                hintStyle: const TextStyle(color: Colors.white30),
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İPTAL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Geri bildiriminiz alındı, teşekkürler!'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text('GÖNDER', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showEndGameConfirmation(BuildContext context, GameProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF232332),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.redAccent, width: 2),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'OYUNU BİTİR?',
          style: GoogleFonts.bungee(color: Colors.redAccent, fontSize: 16),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mevcut tur iptal edilecek. Güncel Skorlar:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: provider.players.map((p) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(p.name, style: const TextStyle(color: Colors.white)),
                        Text('${p.score} Puan',
                            style: GoogleFonts.bungee(color: Colors.cyanAccent, fontSize: 12)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('DEVAM ET', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(ctx); // Dialog'u kapat
              Navigator.pop(context); // Drawer'ı kapat
              provider.engine?.endGame();
              provider.resetGame(); // Provider'da ana ekrana döndüren sıfırlama metodunuz
            },
            child: const Text('SONLANDIR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GameProvider>();

    return Drawer(
      backgroundColor: const Color(0xFF1A1A24),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Row(
                children: [
                  Icon(Icons.videogame_asset_rounded, color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(width: 12),
                  Text('MENÜ', style: GoogleFonts.bungee(color: Colors.white, fontSize: 18)),
                ],
              ),
            ),
            const Divider(color: Colors.white12),
            
            // Oyun Kuralları
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, color: Colors.cyanAccent),
              title: const Text('Oyun Kuralları', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _showRulesDialog(context);
              },
            ),

            // Geri Bildirim
            ListTile(
              leading: const Icon(Icons.feedback_rounded, color: Colors.pinkAccent),
              title: const Text('Geri Bildirim', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _showFeedbackDialog(context);
              },
            ),

            const Spacer(),
            const Divider(color: Colors.white12),

            // Ana Ekrana Dön / Oyunu Bitir
            ListTile(
              leading: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent),
              title: const Text(
                'Oyunu Sonlandır',
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
              onTap: () => _showEndGameConfirmation(context, provider),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showRulesDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF232332),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'KURALLAR',
          style: GoogleFonts.bungee(color: Theme.of(context).colorScheme.primary, fontSize: 16),
          textAlign: TextAlign.center,
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('• Masumlar aynı ana kelimeye sahiptir.', style: TextStyle(color: Colors.white70, fontSize: 13)),
              SizedBox(height: 6),
              Text('• Siyah Casus farklı bir kelime görür.', style: TextStyle(color: Colors.white70, fontSize: 13)),
              SizedBox(height: 6),
              Text('• Beyaz Casus hiç kelime görmez, ana kelimeyi tahmin etmeye çalışır.', style: TextStyle(color: Colors.white70, fontSize: 13)),
              SizedBox(height: 6),
              Text('• Kimse kelimesini doğrudan söyleyemez, sadece çağrışım yapan ipuçları verilir.', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ANLADIM', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}