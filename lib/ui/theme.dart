import 'package:material_ui/material_ui.dart';

import '../models/game_config.dart';

/// Tabletop felt & ivory visual theme for Sequent.
class SequentTheme {
  SequentTheme._();

  static const Color feltDark = Color(0xFF0B1F18);
  static const Color felt = Color(0xFF123227);
  static const Color feltSurface = Color(0xFF184234);
  static const Color feltBorder = Color(0xFF285F4C);

  static const Color ivory = Color(0xFFFAF5E8);
  static const Color ivoryDim = Color(0xFFECE4D2);
  static const Color ink = Color(0xFF1A202C);
  static const Color suitRed = Color(0xFFC81E1E);
  static const Color suitBlack = Color(0xFF1E293B);

  static const Color gold = Color(0xFFF59E0B);
  static const Color goldLight = Color(0xFFFDE68A);
  static const Color deadAmber = Color(0xFFD97706);
  static const Color dangerRed = Color(0xFFEF4444);

  static Color teamColor(TeamId team) => switch (team) {
        TeamId.emerald => const Color(0xFF10B981),
        TeamId.cobalt => const Color(0xFF2563EB),
        TeamId.crimson => const Color(0xFFDC2626),
      };

  static Color teamDarkColor(TeamId team) => switch (team) {
        TeamId.emerald => const Color(0xFF047857),
        TeamId.cobalt => const Color(0xFF1D4ED8),
        TeamId.crimson => const Color(0xFF991B1B),
      };

  static Color teamLightColor(TeamId team) => switch (team) {
        TeamId.emerald => const Color(0xFF6EE7B7),
        TeamId.cobalt => const Color(0xFF93C5FD),
        TeamId.crimson => const Color(0xFFFCA5A5),
      };

  static ThemeData buildTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF10B981),
      brightness: Brightness.dark,
      surface: felt,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: feltDark,
      appBarTheme: const AppBarTheme(
        backgroundColor: feltDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: feltSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: feltBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ivory,
          side: const BorderSide(color: feltBorder, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: feltSurface,
        contentTextStyle: const TextStyle(color: ivory),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: feltBorder),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
