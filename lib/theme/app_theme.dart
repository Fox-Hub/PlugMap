import 'package:flutter/material.dart';

class PlugMapColors {
  static const ink = Color(0xFF152028);
  static const slate = Color(0xFF4A5B66);
  static const mist = Color(0xFFE8EEF2);
  static const paper = Color(0xFFF7FAFC);
  static const teal = Color(0xFF0F766E);
  static const tealSoft = Color(0xFFCCFBF1);
  static const copper = Color(0xFFB45309);
  /// 通常の接続線（カードより主張を抑えた薄いティール）
  static const line = Color(0xFF7EB8B2);
  /// 選択・ハイライト時の接続線
  static const lineBright = Color(0xFF2DD4BF);
  static const spare = Color(0xFF64748B);
}

class PlugMapTextStyles {
  static const sheetTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: PlugMapColors.ink,
  );

  static const sheetEntityTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: PlugMapColors.ink,
  );
}

ThemeData buildPlugMapTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: PlugMapColors.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: PlugMapColors.teal,
      brightness: Brightness.light,
      primary: PlugMapColors.teal,
      surface: PlugMapColors.paper,
      onSurface: PlugMapColors.ink,
    ),
  );

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: PlugMapColors.ink,
      displayColor: PlugMapColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: PlugMapColors.ink,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: PlugMapColors.ink,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: PlugMapColors.teal,
      foregroundColor: Colors.white,
      elevation: 2,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PlugMapColors.mist,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: PlugMapColors.teal, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: base.colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: base.colorScheme.error, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: PlugMapColors.slate,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PlugMapColors.ink,
        side: const BorderSide(color: PlugMapColors.mist),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: PlugMapColors.mist,
      selectedColor: PlugMapColors.tealSoft,
      labelStyle: const TextStyle(
        color: PlugMapColors.ink,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
