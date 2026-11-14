import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:provider/provider.dart';

import 'state/game_provider.dart'; 
import 'screens/setup_screen.dart';



void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GameProvider()),
      ],
      child: const PassNPlayApp(),
    ),
  );
}

class PassNPlayApp extends StatelessWidget {
  const PassNPlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Casus Oyunu',
      theme: ThemeData(
        // Arcade Showdown Renkleri
        scaffoldBackgroundColor: const Color(0xFF1A1A24),
        primaryColor: const Color(0xFF00E5FF),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),    // Onay / Aksiyon
          secondary: Color(0xFFFF3366),  // Oylama / Casus / İptal
          tertiary: Color(0xFFFFD600),   // Vurgu / Sayaç / İsim
          surface: Color(0xFF252536),    // Kart / Drawer zemini
        ),
        
        // Fontlar (Fredoka & Outfit)
        textTheme: TextTheme(
          displayMedium: GoogleFonts.fredoka(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 36),
          headlineLarge: GoogleFonts.fredoka(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 32),
          headlineMedium: GoogleFonts.fredoka(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 24),
          titleLarge: GoogleFonts.fredoka(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 20),
          bodyLarge: GoogleFonts.outfit(color: Colors.white, fontSize: 18),
          bodyMedium: GoogleFonts.outfit(color: Colors.white70, fontSize: 16),
        ),

        // Buton Teması
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00E5FF),
            foregroundColor: const Color(0xFF1A1A24),
            textStyle: GoogleFonts.fredoka(fontSize: 22, fontWeight: FontWeight.w600),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      home: const SetupScreen(), // Başlangıç ekranın
    );
  }
}