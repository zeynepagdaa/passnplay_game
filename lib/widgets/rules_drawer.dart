import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/final_score_screen.dart';
import '../screens/stats_screen.dart';
import '../state/game_provider.dart';
import 'custom_word_tab.dart';
import 'feedback_dialog.dart';

class RulesDrawer extends StatelessWidget {
  const RulesDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<GameProvider>();
    final isInGame = provider.engine != null;
    final drawerWidth = (MediaQuery.sizeOf(context).width * 0.88).clamp(0.0, 380.0);

    return Drawer(
      width: drawerWidth,
      backgroundColor: theme.scaffoldBackgroundColor,
      child: DefaultTabController(
        length: 3,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Üst Başlık
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.casino_rounded,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Casus Kim?',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),

              // Kurallar, Yardım ve Kütüphane Sekmeleri
              TabBar(
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: Colors.white54,
                indicatorColor: theme.colorScheme.primary,
                dividerColor: Colors.white12,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(
                    icon: Icon(Icons.menu_book_rounded, size: 20),
                    text: 'Kurallar',
                  ),
                  Tab(
                    icon: Icon(Icons.help_outline_rounded, size: 20),
                    text: 'Yardım',
                  ),
                  Tab(
                    icon: Icon(Icons.library_books_rounded, size: 20),
                    text: 'Kütüphane',
                  ),
                ],
              ),

              // Sekme İçerikleri
              Expanded(
                child: TabBarView(
                  children: [
                    _buildRulesTab(theme),
                    _buildHelpTab(theme),
                    const CustomWordsTab(),
                  ],
                ),
              ),

              const Divider(color: Colors.white12, height: 1),

              // Alt Menü Aksiyonları
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        Icons.bar_chart_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      title: Text('İstatistikler', style: theme.textTheme.bodyLarge),
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const StatsScreen()),
                        );
                      },
                    ),
                    ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        Icons.feedback_outlined,
                        color: theme.colorScheme.tertiary,
                      ),
                      title: Text('Geri Bildirim Gönder', style: theme.textTheme.bodyLarge),
                      onTap: () {
                        Navigator.of(context).pop();
                        showDialog(
                          context: context,
                          builder: (_) => const FeedbackDialog(),
                        );
                      },
                    ),
                    if (isInGame)
                      ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: Icon(
                          Icons.stop_circle_outlined,
                          color: theme.colorScheme.secondary,
                        ),
                        title: Text(
                          'Oyunu Sonlandır',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.secondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          provider.recordFinalGameStats();
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const FinalScoreScreen(),
                            ),
                            (route) => false,
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRulesTab(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildInfoCard(
          theme: theme,
          title: 'Amaç',
          accentColor: theme.colorScheme.primary,
          body:
              'Masumlar aynı kelimeyi alır ve aralarındaki casusları bulmaya çalışır. Casuslar ise kimliklerini gizleyip sona kalmaya çalışır.',
        ),
        const SizedBox(height: 12),
        _buildInfoCard(
          theme: theme,
          title: 'Roller',
          accentColor: theme.colorScheme.secondary,
          body:
              '• Masum: Ortak kelimeyi görür.\n'
              '• Siyah Casus: Masumların kelimesine çok yakın, farklı bir kelime görür.\n'
              '• Beyaz Casus: Hiç kelime görmez; elenirse masumların kelimesini tahmin ederek turu tek başına kazanabilir. Yanlış tahmin ederse yakalanmış bir casus sayılır.',
        ),
        const SizedBox(height: 12),
        _buildInfoCard(
          theme: theme,
          title: 'Tur Akışı',
          accentColor: theme.colorScheme.tertiary,
          body:
              '1. Telefon elden ele gezdirilerek herkes kendi kartını gizlice görür.\n'
              '2. Oyuncular sırayla kelimelerini açık etmeden tek bir ipucu verir.\n'
              '3. Tartışma sonunda oylama ile şüphelenilen kişi elenir.\n'
              '4. Her 10 turda bir genel skor değerlendirilir; isterseniz puanlar korunarak devam edebilirsiniz.',
        ),
      ],
    );
  }

  Widget _buildHelpTab(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'SİMGE REHBERİ',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white54,
            letterSpacing: 1.2,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _buildHelpItem(
          theme: theme,
          icon: Icons.bookmark_add_outlined,
          iconColor: theme.colorScheme.tertiary,
          title: 'Grubu Kaydet',
          description:
              'Kurulum ekranındaki sağ üst simge. Eklediğin oyuncuları (en az 3 kişi) bir isim vererek hafızaya kaydeder.',
        ),
        _buildHelpItem(
          theme: theme,
          icon: Icons.groups_rounded,
          iconColor: theme.colorScheme.primary,
          title: 'Kayıtlı Gruplar',
          description:
              'Kurulum ekranındaki grup simgesi. Daha önce kaydettiğin arkadaş gruplarını tek dokunuşla yükler veya siler.',
        ),
        _buildHelpItem(
          theme: theme,
          icon: Icons.skip_next_rounded,
          iconColor: theme.colorScheme.tertiary,
          title: 'Kartı Atla',
          description:
              'Kart dağıtım ekranındaki sağ üst simge. Kelime beğenilmezse veya biri ekranı yanlışlıkla görürse turu yeni kelimelerle baştan dağıtır.',
        ),
        _buildHelpItem(
          theme: theme,
          icon: Icons.library_books_rounded,
          iconColor: theme.colorScheme.primary,
          title: 'Kütüphane',
          description:
              'Yan menüdeki Kütüphane sekmesinden kendi kelime çiftlerini ekleyip düzenleyebilir, tur sonunda şikayet edilip çıkarılan kelimeleri geri alabilirsin.',
        ),
        _buildHelpItem(
          theme: theme,
          icon: Icons.person_add_alt_1_rounded,
          iconColor: theme.colorScheme.primary,
          title: 'Tur Arası Oyuncu Ekle / Çıkar',
          description:
              'Tur sonu skor tablosundan devam eden oyuna yeni oyuncu ekleyebilir, bir oyuncunun adına dokunarak oyundan çıkarabilirsin.',
        ),
        _buildHelpItem(
          theme: theme,
          icon: Icons.menu_rounded,
          iconColor: Colors.white70,
          title: 'Yan Menü',
          description:
              'Sol üstteki menü simgesi. Oyun kurallarına, simge rehberine, kütüphaneye, istatistiklere ve oyunu sonlandırma seçeneğine ulaşmanı sağlar.',
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required ThemeData theme,
    required String title,
    required Color accentColor,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              color: accentColor,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white70,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpItem({
    required ThemeData theme,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}