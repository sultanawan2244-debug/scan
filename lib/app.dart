import 'package:flutter/material.dart';
import 'theme/app_colors.dart';
import 'screens/home_page.dart';

class CameScannerApp extends StatelessWidget {
  const CameScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Came-Scanner',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(false),
      darkTheme: _buildTheme(true),
      themeMode: ThemeMode.dark,
      home: const HomePage(),
    );
  }

  ThemeData _buildTheme(bool dark) {
    final base = dark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final Color bgDeep =
        dark ? const Color(0xFF0D1117) : const Color(0xFFF4F6FA);
    final Color bgCard =
        dark ? const Color(0xFF1C2130) : const Color(0xFFFFFFFF);
    final Color bgSurface =
        dark ? const Color(0xFF161B24) : const Color(0xFFE8ECF3);
    final Color textPrimary =
        dark ? const Color(0xFFE6E9F0) : const Color(0xFF1A1D28);
    final Color textSecondary =
        dark ? const Color(0xFF9AA0B8) : const Color(0xFF4A5068);
    final Color textMuted =
        dark ? const Color(0xFF6B7194) : const Color(0xFF7A7F98);
    final Color accent =
        dark ? const Color(0xFF5B8DF5) : const Color(0xFF4F7DF3);
    final Color border =
        dark ? const Color(0xFF2A3045) : const Color(0xFFD0D5E0);

    return base.copyWith(
      scaffoldBackgroundColor: bgDeep,
      cardColor: bgCard,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textPrimary,
      ),
      extensions: [
        AppColors(
            bgDeep, bgCard, bgSurface, textPrimary, textSecondary, textMuted,
            accent, border),
      ],
    );
  }
}
