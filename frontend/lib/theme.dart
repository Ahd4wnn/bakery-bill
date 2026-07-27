import 'package:flutter/material.dart';

/// Explicit dark scheme (not `ColorScheme.fromSeed`) so every Material3 color
/// role -- surfaces, containers, outlines -- gets a deliberate warm-espresso
/// value instead of an auto-derived one. Brand amber stays the primary; a
/// copper secondary and sage tertiary give the UI some tonal range beyond a
/// single hue.
const _scheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFE8A87C),
  onPrimary: Color(0xFF2B1A0D),
  primaryContainer: Color(0xFF4A3320),
  onPrimaryContainer: Color(0xFFF6D9B8),
  secondary: Color(0xFFC97B4A),
  onSecondary: Color(0xFF2B1206),
  secondaryContainer: Color(0xFF3D2414),
  onSecondaryContainer: Color(0xFFF0C9A8),
  tertiary: Color(0xFF8FA678),
  onTertiary: Color(0xFF17210E),
  tertiaryContainer: Color(0xFF2C3820),
  onTertiaryContainer: Color(0xFFDCE8CB),
  error: Color(0xFFD9534F),
  onError: Color(0xFF3A0C0A),
  errorContainer: Color(0xFF4E1512),
  onErrorContainer: Color(0xFFF3C6C3),
  surface: Color(0xFF1E1712),
  onSurface: Color(0xFFF2E9DE),
  surfaceContainerLowest: Color(0xFF120E0B),
  surfaceContainerLow: Color(0xFF1A1512),
  surfaceContainer: Color(0xFF211A15),
  surfaceContainerHigh: Color(0xFF2A221B),
  surfaceContainerHighest: Color(0xFF332A22),
  onSurfaceVariant: Color(0xFFB8AA9C),
  outline: Color(0xFF6E6156),
  outlineVariant: Color(0xFF443A31),
  inverseSurface: Color(0xFFF2E9DE),
  onInverseSurface: Color(0xFF221B15),
  inversePrimary: Color(0xFF8A5A2F),
  shadow: Colors.black,
  scrim: Colors.black,
  surfaceTint: Color(0xFFE8A87C),
);

final appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: _scheme,
  scaffoldBackgroundColor: _scheme.surface,
  appBarTheme: AppBarTheme(
    backgroundColor: _scheme.surfaceContainerLow,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
  ),
  cardTheme: CardThemeData(
    color: _scheme.surfaceContainer,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: _scheme.outlineVariant.withValues(alpha: 0.4)),
    ),
  ),
  tabBarTheme: TabBarThemeData(
    indicatorColor: _scheme.primary,
    labelColor: _scheme.primary,
    unselectedLabelColor: _scheme.onSurfaceVariant,
  ),
  chipTheme: ChipThemeData(
    backgroundColor: _scheme.surfaceContainerHigh,
    side: BorderSide(color: _scheme.outlineVariant.withValues(alpha: 0.4)),
  ),
  dividerTheme: DividerThemeData(color: _scheme.outlineVariant.withValues(alpha: 0.5)),
);

/// Fixed-order categorical chart palette, CVD-validated against this app's
/// dark surface (`node scripts/validate_palette.js` from the dataviz skill --
/// all six slots pass lightness/chroma/CVD/contrast). Always assign by slot
/// index, never cycle or reassign by rank, so a series keeps its color
/// whenever a filter changes which other series are visible.
class ChartColors {
  static const blue = Color(0xFF3987E5);
  static const green = Color(0xFF008300);
  static const magenta = Color(0xFFD55181);
  static const yellow = Color(0xFFC98500);
  static const aqua = Color(0xFF199E70);
  static const orange = Color(0xFFD95926);

  static const categorical = [blue, green, magenta, yellow, aqua, orange];

  // Fixed (never themed) -- always paired with an icon + label, never color alone.
  static const statusGood = Color(0xFF0CA30C);
  static const statusWarning = Color(0xFFFAB219);
  static const statusSerious = Color(0xFFEC835A);
  static const statusCritical = Color(0xFFD03B3B);
}
