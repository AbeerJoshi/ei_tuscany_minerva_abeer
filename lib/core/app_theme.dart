import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  const AppColors._();

  static const Color bg = Color(0xFF070B10);
  static const Color panel = Color(0xFF0E141C);
  static const Color border = Color(0xFF1E2A38);
  static const Color accent = Color(0xFF29D3C2);
  static const Color warn = Color(0xFFFFB020);
  static const Color text = Color(0xFFD6E2EE);
  static const Color textDim = Color(0xFF7A8CA0);
}

class AppTheme {
  const AppTheme._();

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.accent,
        surface: AppColors.panel,
      ),
      textTheme: GoogleFonts.rajdhaniTextTheme(base.textTheme).apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      dividerColor: AppColors.border,
      splashFactory: NoSplash.splashFactory,
    );
  }

  /// Monospace style for numeric HUD readouts (Share Tech Mono).
  static TextStyle mono({double size = 12, Color? color}) =>
      GoogleFonts.shareTechMono(
        fontSize: size,
        color: color ?? AppColors.text,
        letterSpacing: 0.4,
      );
}