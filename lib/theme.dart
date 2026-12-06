import 'package:flutter/material.dart';

// Brand colors, see docs/brand/GUIA.md.
const green = Color(0xFF0F3D30);
const ivory = Color(0xFFF6F2E9);
const gold = Color(0xFFC8A04E); // decoration only: low contrast on ivory
const sand = Color(0xFFEEEADE);

final _radius = BorderRadius.circular(14);
final _shape = RoundedRectangleBorder(borderRadius: _radius);
const _buttonSize = Size(64, 48);
const _bold = TextStyle(fontWeight: FontWeight.w700);

ThemeData fajoTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  // Dark is the brand's negative: ivory ink on a deep green.
  final ink = dark ? ivory : green;
  final paper = dark ? const Color(0xFF0A1713) : ivory;
  final card = dark ? const Color(0xFF16271F) : Colors.white;
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: brightness)
        .copyWith(
          primary: ink,
          onPrimary: dark ? green : ivory,
          surface: paper,
          onSurface: ink,
          surfaceContainerHighest: dark ? const Color(0xFF25392F) : sand,
          secondaryContainer: ink,
          onSecondaryContainer: dark ? green : ivory,
          error: dark ? const Color(0xFFFFB4A9) : const Color(0xFF9C2F25),
        ),
    scaffoldBackgroundColor: paper,
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: _buttonSize,
        shape: _shape,
        textStyle: _bold,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: _buttonSize,
        shape: _shape,
        side: BorderSide(color: ink),
        textStyle: _bold,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: _shape,
        side: BorderSide(color: ink.withValues(alpha: 0.2)),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: card),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ink,
      foregroundColor: dark ? green : ivory,
    ),
  );
}
