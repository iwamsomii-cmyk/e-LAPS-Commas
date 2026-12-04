import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF0B5D3B);
  static const Color accent = Color(0xFFC9A227);

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          secondary: accent,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
      );
}
