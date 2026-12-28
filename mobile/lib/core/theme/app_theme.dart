import 'package:flutter/material.dart';
import '../widgets/app_motion.dart';

/// Reference-inspired sage, cream and peach, with readable earth-tone controls.
/// Pale sage is a surface/accent; dark moss carries text and actions.
class AppTheme {
  static AppPalette of(BuildContext context) =>
      AppPalette(Theme.of(context).brightness == Brightness.dark);
  static const String bodyFont = 'Nunito';
  static const String displayFont = 'Nunito';
  static const Color sageWash = Color(0xFFEBEEDD);
  static const Color mintWash = sageWash;
  static const Color peachWash = Color(0xFFF5DFC5);
  static const Color peach = Color(0xFFE1A58A);
  static const Color onDeep = Color(0xFFFFF6E8);
  static const Color walkerSkin = Color(0xFFF2CDB4);
  static const Duration motion = Duration(milliseconds: 220);
  static const Curve easeOut = Curves.easeOutCubic;
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];
  static const Color accentBright = Color(0xFFB6C49E);
  static const Color accentDeep = Color(0xFF264A3A);
  static const Color accentSolid = Color(0xFF4F6A4D);

  static const Color inkPrimary = Color(0xFF332B23);
  static const Color inkSecondary = Color(0xFF554C40);
  static const Color inkTertiary = Color(0xFF665B4E);

  static const Color surface = Color(0xFFFFFBF3);
  static const Color surfaceMuted = Color(0xFFFEF8EC);
  static const Color hairline = Color(0xFFDEDCCA);

  static const Color destructive = Color(
    0xFFB43837,
  ); // Strictly reserved for account deletion

  // Backward-compatibility aliases (mapped directly to Stepsy brand tokens)
  static const Color black = inkPrimary;
  static const Color offBlack = inkPrimary;
  static const Color charcoal = inkPrimary;
  static const Color white = surface;
  static const Color offWhite = surfaceMuted;
  static const Color beige = surfaceMuted;
  static const Color beigeDark = hairline;
  static const Color grey = inkSecondary;
  static const Color greyMuted = inkTertiary;
  static const Color greyLight = surfaceMuted;
  static const Color border = hairline;
  static const Color borderDark = hairline;
  static const Color taupe = accentSolid;
  static const Color accentGreen = accentSolid;
  static const Color accentRed = destructive;
  static const Color accentAmber = Color(0xFFA46638);
  static const Color primaryColor = accentSolid;
  static const Color secondaryColor = accentSolid;
  static const String monoFont = displayFont;

  // Soft corners stay consistent across cards, sheets and controls.
  static const double radiusNone = 0.0;
  static const double radiusSm = 10.0;
  static const double radiusMd = 14.0;
  static const double radiusLg = 22.0;
  static const double radiusPill = 999.0;

  // Typography Constants (iOS Native Type Scale)
  static const TextStyle largeTitleStyle = TextStyle(
    fontFamily: displayFont,
    fontSize: 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    color: inkPrimary,
  );

  static const TextStyle titleStyle = TextStyle(
    fontFamily: displayFont,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: inkPrimary,
  );

  static const TextStyle headlineStyle = TextStyle(
    fontFamily: displayFont,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: inkPrimary,
  );

  static const TextStyle bodyStyle = TextStyle(
    fontFamily: bodyFont,
    height: 1.5,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    color: inkPrimary,
  );

  static const TextStyle captionStyle = TextStyle(
    fontFamily: bodyFont,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: inkSecondary,
  );

  static const TextStyle heroNumeralStyle = TextStyle(
    fontFamily: displayFont,
    fontFeatures: tabular,
    fontSize: 48,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.5,
    color: accentDeep,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: surfaceMuted,
      fontFamily: bodyFont,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: StepsyPageTransitions(),
          TargetPlatform.iOS: StepsyPageTransitions(),
          TargetPlatform.windows: StepsyPageTransitions(),
          TargetPlatform.macOS: StepsyPageTransitions(),
          TargetPlatform.linux: StepsyPageTransitions(),
        },
      ),
      splashColor: accentBright.withValues(alpha: .18),
      highlightColor: accentBright.withValues(alpha: .10),
      textTheme: const TextTheme(
        displayLarge: heroNumeralStyle,
        headlineLarge: largeTitleStyle,
        titleLarge: titleStyle,
        titleMedium: headlineStyle,
        bodyLarge: bodyStyle,
        bodyMedium: bodyStyle,
        bodySmall: captionStyle,
      ),
      colorScheme: const ColorScheme.light(
        primary: accentDeep,
        onPrimary: surface,
        secondary: accentSolid,
        onSecondary: surface,
        tertiary: accentBright,
        onTertiary: inkPrimary,
        surface: surface,
        onSurface: inkPrimary,
        surfaceContainerHighest: surfaceMuted,
        outline: hairline,
        error: destructive,
        onError: surface,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: accentSolid,
        linearTrackColor: hairline,
        circularTrackColor: sageWash,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentDeep,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentSolid,
          foregroundColor: onDeep,
          minimumSize: const Size(0, 48),
          animationDuration: motion,
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? onDeep : inkSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? accentSolid : hairline,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceMuted,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: inkPrimary,
          fontFamily: displayFont,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: inkPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: hairline, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: surface,
        modalBackgroundColor: surface,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: hairline, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: hairline, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: hairline, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: accentSolid, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: destructive, width: 1),
        ),
        labelStyle: const TextStyle(
          fontFamily: bodyFont,
          color: inkSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        hintStyle: const TextStyle(
          fontFamily: bodyFont,
          color: inkTertiary,
          fontSize: 14,
        ),
        prefixIconColor: inkSecondary,
        suffixIconColor: inkSecondary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentSolid,
          foregroundColor: surface,
          minimumSize: const Size(0, 48),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkPrimary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: hairline, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return surface;
            }
            return surfaceMuted;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.selected)) {
              return inkPrimary;
            }
            return inkSecondary;
          }),
          side: const WidgetStatePropertyAll(
            BorderSide(color: Colors.transparent, width: 0),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm),
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: bodyFont,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: hairline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: inkPrimary,
        contentTextStyle: const TextStyle(
          fontFamily: bodyFont,
          color: surface,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get darkTheme {
    const palette = AppPalette(true);
    final base = lightTheme;
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.accentSolid,
      brightness: Brightness.dark,
      surface: palette.surface,
      onSurface: palette.inkPrimary,
      primary: palette.accentSolid,
      onPrimary: palette.onDeep,
      error: palette.destructive,
      outline: palette.hairline,
    );
    return base.copyWith(
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.surfaceMuted,
      textTheme: base.textTheme.apply(
        bodyColor: palette.inkPrimary,
        displayColor: palette.inkPrimary,
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: palette.surfaceMuted,
        foregroundColor: palette.inkPrimary,
        titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(
          color: palette.inkPrimary,
        ),
        iconTheme: IconThemeData(color: palette.inkPrimary),
      ),
      cardTheme: base.cardTheme.copyWith(color: palette.surface),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: palette.surface,
        modalBackgroundColor: palette.surface,
      ),
      dialogTheme: base.dialogTheme.copyWith(backgroundColor: palette.surface),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: palette.surface,
        labelStyle: TextStyle(color: palette.inkSecondary),
        hintStyle: TextStyle(color: palette.inkTertiary),
        prefixIconColor: palette.inkSecondary,
        suffixIconColor: palette.inkSecondary,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: palette.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: palette.accentSolid, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: base.filledButtonTheme.style?.copyWith(
          backgroundColor: WidgetStatePropertyAll(palette.accentSolid),
          foregroundColor: WidgetStatePropertyAll(palette.onDeep),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: base.elevatedButtonTheme.style?.copyWith(
          backgroundColor: WidgetStatePropertyAll(palette.accentSolid),
          foregroundColor: WidgetStatePropertyAll(palette.onDeep),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: base.textButtonTheme.style?.copyWith(
          foregroundColor: WidgetStatePropertyAll(palette.accentDeep),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: base.outlinedButtonTheme.style?.copyWith(
          foregroundColor: WidgetStatePropertyAll(palette.inkPrimary),
          side: WidgetStatePropertyAll(BorderSide(color: palette.hairline)),
        ),
      ),
      dividerTheme: base.dividerTheme.copyWith(color: palette.hairline),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.accentSolid,
        linearTrackColor: palette.hairline,
        circularTrackColor: palette.sageWash,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? palette.onDeep
              : palette.inkSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? palette.accentSolid
              : palette.hairline,
        ),
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        backgroundColor: palette.sageWash,
        contentTextStyle: TextStyle(color: palette.inkPrimary),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: base.segmentedButtonTheme.style?.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? palette.sageWash
                : palette.surface,
          ),
          foregroundColor: WidgetStatePropertyAll(palette.inkPrimary),
        ),
      ),
    );
  }
}

class AppPalette {
  final bool dark;
  const AppPalette(this.dark);
  Color get surface => dark ? const Color(0xFF202923) : AppTheme.surface;
  Color get surfaceMuted =>
      dark ? const Color(0xFF151D18) : AppTheme.surfaceMuted;
  Color get inkPrimary => dark ? const Color(0xFFF0F2E9) : AppTheme.inkPrimary;
  Color get inkSecondary =>
      dark ? const Color(0xFFC3CCBF) : AppTheme.inkSecondary;
  Color get inkTertiary =>
      dark ? const Color(0xFFA8B4A5) : AppTheme.inkTertiary;
  Color get hairline => dark ? const Color(0xFF3E4B41) : AppTheme.hairline;
  Color get sageWash => dark ? const Color(0xFF2B3A2E) : AppTheme.sageWash;
  Color get mintWash => sageWash;
  Color get peachWash => dark ? const Color(0xFF45352A) : AppTheme.peachWash;
  Color get peach => AppTheme.peach;
  Color get accentDeep => dark ? const Color(0xFFB6D5A8) : AppTheme.accentDeep;
  Color get accentSolid =>
      dark ? const Color(0xFFA8CB99) : AppTheme.accentSolid;
  Color get accentBright =>
      dark ? const Color(0xFF769468) : AppTheme.accentBright;
  Color get onDeep => dark ? const Color(0xFF172514) : AppTheme.onDeep;
  Color get destructive =>
      dark ? const Color(0xFFFFA49C) : AppTheme.destructive;
  Color get white => surface;
  Color get offWhite => surfaceMuted;
  Color get grey => inkSecondary;
  Color get greyMuted => inkTertiary;
  Color get greyLight => surfaceMuted;
  Color get black => inkPrimary;
  Color get offBlack => inkPrimary;
  Color get charcoal => inkPrimary;
  Color get beige => surfaceMuted;
  Color get beigeDark => hairline;
  Color get border => hairline;
  Color get borderDark => hairline;
  Color get taupe => accentSolid;
  Color get accentGreen => accentSolid;
  Color get accentRed => destructive;
  Color get accentAmber =>
      dark ? const Color(0xFFE5B27E) : AppTheme.accentAmber;
  Color get primaryColor => accentSolid;
  Color get secondaryColor => accentSolid;
  TextStyle get largeTitleStyle =>
      AppTheme.largeTitleStyle.copyWith(color: inkPrimary);
  TextStyle get titleStyle => AppTheme.titleStyle.copyWith(color: inkPrimary);
  TextStyle get headlineStyle =>
      AppTheme.headlineStyle.copyWith(color: inkPrimary);
  TextStyle get bodyStyle => AppTheme.bodyStyle.copyWith(color: inkPrimary);
  TextStyle get captionStyle =>
      AppTheme.captionStyle.copyWith(color: inkSecondary);
  TextStyle get heroNumeralStyle =>
      AppTheme.heroNumeralStyle.copyWith(color: accentDeep);
}
