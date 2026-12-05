import 'package:flutter/material.dart';

const plum = Color(0xFF54205F);
const rose = Color(0xFFF7EFF7);
const ink = Color(0xFF29232D);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: plum,
    primary: plum,
    surface: Colors.white,
    secondary: const Color(0xFFB9779A),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFFCFAFC),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFFCFAFC),
      foregroundColor: ink,
      centerTitle: false,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: rose,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: plum, width: 1.5),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shadowColor: plum.withValues(alpha: .08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: plum,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(color: ink, fontWeight: FontWeight.w800),
      titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w800),
      titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(color: ink),
    ),
  );
}
