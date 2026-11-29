import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';
import 'tokens.dart';

/// Typography: Mukta (Ek Type, Mumbai) covers Latin + Devanagari, so Hindi,
/// Marathi and English share one voice. Tiro Devanagari Hindi is reserved for
/// the wordmark and greeting only.
/// TODO(T-M2): bundle both fonts under assets/fonts for offline use.
TextTheme _textTheme() {
  TextStyle mukta(
    double size,
    FontWeight w, {
    double height = 1.4,
    Color c = AsColors.ink,
  }) => GoogleFonts.getFont(
    'Mukta',
    fontSize: size,
    fontWeight: w,
    height: height,
    color: c,
  );

  return TextTheme(
    displaySmall: mukta(30, FontWeight.w700, height: 1.2),
    headlineMedium: mukta(26, FontWeight.w700, height: 1.25),
    headlineSmall: mukta(22, FontWeight.w600, height: 1.3),
    titleLarge: mukta(20, FontWeight.w600),
    titleMedium: mukta(18, FontWeight.w600),
    titleSmall: mukta(16, FontWeight.w600),
    bodyLarge: mukta(18, FontWeight.w400, height: 1.5),
    bodyMedium: mukta(16, FontWeight.w400, height: 1.5),
    bodySmall: mukta(14, FontWeight.w400, c: AsColors.inkSoft),
    labelLarge: mukta(17, FontWeight.w600),
    labelMedium: mukta(15, FontWeight.w500),
    labelSmall: mukta(13, FontWeight.w500, c: AsColors.inkSoft),
  );
}

TextStyle wordmarkStyle({double size = 26}) => GoogleFonts.getFont(
  'Tiro Devanagari Hindi',
  fontSize: size,
  color: AsColors.neel,
  height: 1.1,
);

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AsColors.neel,
    onPrimary: Colors.white,
    primaryContainer: AsColors.neelTint,
    onPrimaryContainer: AsColors.neel,
    secondary: AsColors.haldi,
    onSecondary: AsColors.ink,
    secondaryContainer: AsColors.haldiTint,
    onSecondaryContainer: AsColors.ink,
    tertiary: AsColors.mor,
    onTertiary: Colors.white,
    error: AsColors.sindoor,
    onError: Colors.white,
    surface: AsColors.paper,
    onSurface: AsColors.ink,
    surfaceContainerLowest: AsColors.card,
    surfaceContainerLow: AsColors.card,
    surfaceContainer: AsColors.sunken,
    surfaceContainerHigh: AsColors.sunken,
    outline: AsColors.line,
    outlineVariant: AsColors.line,
    onSurfaceVariant: AsColors.inkSoft,
  );
  final text = _textTheme();
  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AsRadius.md),
    side: const BorderSide(color: AsColors.line),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AsColors.paper,
    textTheme: text,
    splashFactory: InkRipple.splashFactory, // calmer than the M3 sparkle
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: AppBarTheme(
      backgroundColor: AsColors.paper,
      foregroundColor: AsColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: AsColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardShape,
    ),
    dividerTheme: const DividerThemeData(
      color: AsColors.line,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AsColors.neel,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(AsSize.minTap),
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AsRadius.sm),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AsColors.neel,
        minimumSize: const Size.fromHeight(AsSize.minTap),
        side: const BorderSide(color: AsColors.neel, width: 1.2),
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AsRadius.sm),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AsColors.mor,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AsColors.sunken,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AsSpace.lg,
        vertical: AsSpace.md,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AsRadius.sm),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AsRadius.sm),
        borderSide: const BorderSide(color: AsColors.neel, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AsColors.card,
      selectedColor: AsColors.neelTint,
      side: const BorderSide(color: AsColors.line),
      labelStyle: text.labelMedium,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AsRadius.pill),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AsSpace.md,
        vertical: AsSpace.sm,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AsColors.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
