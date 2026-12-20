import 'package:material_ui/material_ui.dart';

/// Seed color: Material 3 derives a whole palette from it
/// (primary colors, backgrounds, text) with ColorScheme.fromSeed.
const Color _seedColor = Colors.indigo;

/// Theme used when the phone is in light mode.
final ThemeData lightTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seedColor,
    brightness: Brightness.light,
  ),
);

/// Theme used when the phone is in dark mode.
final ThemeData darkTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seedColor,
    brightness: Brightness.dark,
  ),
);
