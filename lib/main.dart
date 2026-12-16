import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/setup_screen.dart';
import 'state/game_provider.dart';
import 'widgets/resume_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Unhandled error: $error\n$stack');
    return true;
  };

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
    const bgColor = Color(0xFF1A1A24);
    const surfaceColor = Color(0xFF252536);
    const actionCyan = Color(0xFF00E5FF);
    const alertPink = Color(0xFFFF3366);
    const accentYellow = Color(0xFFFFD600);

    return MaterialApp(
      title: 'Casus Kim?',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Outfit',
        scaffoldBackgroundColor: bgColor,
        primaryColor: actionCyan,
        colorScheme: const ColorScheme.dark(
          primary: actionCyan,     // Onay / Aksiyon
          secondary: alertPink,    // Oylama / Casus / İptal
          error: alertPink,        // Hata ve uyarılar
          tertiary: accentYellow,  // Vurgu ve Sayaçlar
          surface: surfaceColor,   // Kart / Drawer zemini
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        textTheme: const TextTheme(
          displayMedium: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 36,
            fontWeight: FontWeight.bold,
          ),
          headlineLarge: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.bold,
          ),
          headlineMedium: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: TextStyle(
            fontFamily: 'Outfit',
            color: Colors.white,
            fontSize: 18,
          ),
          bodyMedium: TextStyle(
            fontFamily: 'Outfit',
            color: Colors.white70,
            fontSize: 16,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: actionCyan,
            foregroundColor: bgColor,
            textStyle: const TextStyle(
              fontFamily: 'Fredoka',
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
      home: const ResumeGate(
        child: SetupScreen(),
      ),
    );
  }
}