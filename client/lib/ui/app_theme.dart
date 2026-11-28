import 'package:flutter/material.dart';

/// Couleurs de la maquette (css/style.css).
abstract final class NohColors {
  static const nav = Color(0xFF0F1F3D);
  static const blue = Color(0xFF2563EB);
  static const ok = Color(0xFF16A34A);
  static const ko = Color(0xFFDC2626);
  static const warn = Color(0xFFEA580C);
  static const bg = Color(0xFFF4F6FA);
  static const line = Color(0xFFE2E8F0);
  static const muted = Color(0xFF64748B);
  static const iconBg = Color(0xFFE0E7FF);
}

ThemeData nohTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: NohColors.blue),
    scaffoldBackgroundColor: NohColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Color(0xFF0F172A),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: NohColors.line),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xFFE0E7FF),
    ),
  );
}