import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

@immutable
class OtakuPalette extends ThemeExtension<OtakuPalette> {
  final Color bg;
  final Color bgElevated;
  final Color card;
  final Color cardElevated;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSecondary;
  final Color gold;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color glassFill;
  final Color glassBorder;
  final Color scrim;

  const OtakuPalette({
    required this.bg,
    required this.bgElevated,
    required this.card,
    required this.cardElevated,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSecondary,
    required this.gold,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.glassFill,
    required this.glassBorder,
    required this.scrim,
  });

  static const Color _solidAccent = Color(0xFFE11D48);

  static const OtakuPalette dark = OtakuPalette(
    bg: Color(0xFF0B0C10),
    bgElevated: Color(0xFF12141B),
    card: Color(0xFF161821),
    cardElevated: Color(0xFF1E212D),
    surface: Color(0xFF252836),
    border: Color(0xFF2B2F3E),
    textPrimary: Color(0xFFF5F6F8),
    textSecondary: Color(0xFFA2A8B8),
    textMuted: Color(0xFF6B7282),
    accent: _solidAccent,
    accentSecondary: _solidAccent,
    gold: Color(0xFFF59E0B),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    info: Color(0xFF0EA5E9),
    glassFill: Color(0xE6161821),
    glassBorder: Color(0x1AFFFFFF),
    scrim: Color(0xD90B0C10),
  );

  static const OtakuPalette light = OtakuPalette(
    bg: Color(0xFFF6F6F7),
    bgElevated: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardElevated: Color(0xFFEFEFF2),
    surface: Color(0xFFE5E6EB),
    border: Color(0xFFE1E2E7),
    textPrimary: Color(0xFF111318),
    textSecondary: Color(0xFF545966),
    textMuted: Color(0xFF8A909E),
    accent: _solidAccent,
    accentSecondary: _solidAccent,
    gold: Color(0xFFD97706),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    info: Color(0xFF0284C7),
    glassFill: Color(0xF0FFFFFF),
    glassBorder: Color(0x14000000),
    scrim: Color(0xD9F6F6F7),
  );

  @override
  OtakuPalette copyWith({
    Color? bg,
    Color? bgElevated,
    Color? card,
    Color? cardElevated,
    Color? surface,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSecondary,
    Color? gold,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? glassFill,
    Color? glassBorder,
    Color? scrim,
  }) {
    return OtakuPalette(
      bg: bg ?? this.bg,
      bgElevated: bgElevated ?? this.bgElevated,
      card: card ?? this.card,
      cardElevated: cardElevated ?? this.cardElevated,
      surface: surface ?? this.surface,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      gold: gold ?? this.gold,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  OtakuPalette lerp(ThemeExtension<OtakuPalette>? other, double t) {
    if (other is! OtakuPalette) return this;
    return OtakuPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardElevated: Color.lerp(cardElevated, other.cardElevated, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}

extension OtakuThemeContext on BuildContext {
  OtakuPalette get otaku =>
      Theme.of(this).extension<OtakuPalette>() ?? OtakuPalette.dark;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static TextStyle displayFont({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.outfit(
      fontSize: fontSize,
      fontWeight: fontWeight ?? FontWeight.w800,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle editorialFont({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.cinzel(
      fontSize: fontSize,
      fontWeight: fontWeight ?? FontWeight.w800,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle bodyFont({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    FontStyle? fontStyle,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight ?? FontWeight.w500,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontStyle: fontStyle,
    );
  }

  static ThemeData dark() => _build(Brightness.dark, OtakuPalette.dark);

  static ThemeData light() => _build(Brightness.light, OtakuPalette.light);

  static ThemeData _build(Brightness brightness, OtakuPalette palette) {
    final base = brightness == Brightness.dark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    return base.copyWith(
      brightness: brightness,
      scaffoldBackgroundColor: palette.bg,
      primaryColor: palette.accent,
      dividerColor: palette.border,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.accent,
        onPrimary: Colors.white,
        secondary: palette.accent,
        onSecondary: Colors.white,
        error: palette.danger,
        onError: Colors.white,
        surface: palette.card,
        onSurface: palette.textPrimary,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
        bodyColor: palette.textPrimary,
        displayColor: palette.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: palette.textPrimary),
        titleTextStyle: GoogleFonts.outfit(
          color: palette.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.accent, width: 1.5),
        ),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: palette.textMuted,
          fontSize: 14,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      extensions: [palette],
    );
  }
}
