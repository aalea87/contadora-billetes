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

final fajoTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: green).copyWith(
    primary: green,
    onPrimary: ivory,
    surface: ivory,
    onSurface: green,
    secondaryContainer: green,
    onSecondaryContainer: ivory,
    error: const Color(0xFF9C2F25),
  ),
  scaffoldBackgroundColor: ivory,
  appBarTheme: const AppBarTheme(
    backgroundColor: ivory,
    foregroundColor: green,
    scrolledUnderElevation: 0,
    titleTextStyle: TextStyle(
      color: green,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    ),
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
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
      side: const BorderSide(color: green),
      textStyle: _bold,
    ),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: SegmentedButton.styleFrom(
      shape: _shape,
      side: const BorderSide(color: Color(0x330F3D30)),
    ),
  ),
  dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: green,
    foregroundColor: ivory,
  ),
);
