import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Official Tachi brand palette extracted from tachibtc.com & mcp-signet.tachibtc.com.
abstract final class TachiColors {
  static const bg = Color(0xFF000000);
  static const bgElev1 = Color(0xFF0A0A0A);
  static const bgCard = Color(0xFF0D0D0D);
  static const bgField = Color(0xFF060606);
  static const bgChip = Color(0xFF161616);
  static const tintRed = Color(0xFF140000);

  static const red = Color(0xFFBC0000);
  static const redBright = Color(0xFFD90000);
  static const redDeep = Color(0xFF5A0008);
  static const redSoft = Color(0xFFFF5C5C);

  static const text = Color(0xFFFFFFFF);
  static const textMuted = Color(0xFFB3B3B3);
  static const textDim = Color(0xFF7D7D7D);

  static const border = Color(0x1FFFFFFF);
  static const borderSubtle = Color(0x14FFFFFF);
  static const borderRed = Color(0x59D90000);

  static const ok = Color(0xFF16A34A);
  static const warn = Color(0xFFF5A524);
  static const err = Color(0xFFFF5C5C);
}

class TachiTheme {
  const TachiTheme._();

  static TextStyle display(TextStyle base) {
    try {
      return GoogleFonts.chakraPetch(textStyle: base);
    } catch (_) {
      return base;
    }
  }

  static TextStyle body(TextStyle base) {
    try {
      return GoogleFonts.figtree(textStyle: base);
    } catch (_) {
      return base;
    }
  }

  static TextStyle mono(TextStyle base) {
    try {
      return GoogleFonts.spaceMono(textStyle: base);
    } catch (_) {
      return base;
    }
  }

  static ThemeData build() {
    const scheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: TachiColors.redBright,
      onPrimary: Colors.white,
      primaryContainer: TachiColors.redDeep,
      onPrimaryContainer: Colors.white,
      secondary: TachiColors.warn,
      onSecondary: Colors.black,
      secondaryContainer: Color(0xFF2B1C04),
      onSecondaryContainer: TachiColors.warn,
      tertiary: TachiColors.ok,
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFF072814),
      onTertiaryContainer: Color(0xFF86EFAC),
      error: TachiColors.err,
      onError: Colors.black,
      errorContainer: TachiColors.tintRed,
      onErrorContainer: TachiColors.err,
      surface: TachiColors.bgElev1,
      onSurface: TachiColors.text,
      surfaceContainerLowest: TachiColors.bg,
      surfaceContainerLow: TachiColors.bgElev1,
      surfaceContainer: TachiColors.bgCard,
      surfaceContainerHigh: TachiColors.bgChip,
      surfaceContainerHighest: Color(0xFF1E1E1E),
      onSurfaceVariant: TachiColors.textMuted,
      outline: TachiColors.border,
      outlineVariant: TachiColors.borderSubtle,
    );

    final baseText = ThemeData.dark(useMaterial3: true).textTheme;
    final themedText = baseText.copyWith(
      headlineSmall: display(
        const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: TachiColors.text,
        ),
      ),
      titleMedium: display(
        const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: TachiColors.text,
        ),
      ),
      titleSmall: display(
        const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: TachiColors.text,
        ),
      ),
      bodyMedium: body(
        const TextStyle(
          fontSize: 14,
          color: TachiColors.text,
        ),
      ),
      bodySmall: body(
        const TextStyle(
          fontSize: 12.5,
          color: TachiColors.textMuted,
        ),
      ),
      labelSmall: mono(
        const TextStyle(
          fontSize: 11,
          letterSpacing: 0.4,
          color: TachiColors.textMuted,
        ),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: TachiColors.bg,
      textTheme: themedText,
      appBarTheme: AppBarTheme(
        backgroundColor: TachiColors.bg,
        foregroundColor: TachiColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: display(
          const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: TachiColors.text,
          ),
        ),
        shape: const Border(
          bottom: BorderSide(color: TachiColors.borderSubtle, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: TachiColors.bgCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: TachiColors.borderSubtle, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: TachiColors.bgChip,
        selectedColor: TachiColors.redDeep,
        labelStyle: body(
          const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: TachiColors.text,
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: TachiColors.borderSubtle),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TachiColors.red,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: body(
            const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: TachiColors.text,
          side: const BorderSide(color: TachiColors.border),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: body(
            const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 2.5,
        activeTrackColor: TachiColors.redBright,
        inactiveTrackColor: const Color(0xFF232323),
        thumbColor: Colors.white,
        overlayColor: const Color(0x28D90000),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: TachiColors.bgElev1,
        indicatorColor: TachiColors.redDeep,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return display(
            TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: 0.8,
              color: active ? TachiColors.text : TachiColors.textDim,
            ),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TachiColors.bgField,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TachiColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TachiColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TachiColors.redBright, width: 1.5),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: TachiColors.bgChip,
        contentTextStyle: TextStyle(color: TachiColors.text),
      ),
    );
  }
}
