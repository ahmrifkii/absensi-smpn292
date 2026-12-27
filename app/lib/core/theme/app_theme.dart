import 'package:flutter/material.dart';

/// Token jarak sesuai DESIGN.md Bagian 5.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double section = 24;
  static const double pageMargin = 20;
}

/// Token radius sudut sesuai DESIGN.md Bagian 5.
class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double full = 9999;
}

/// Identitas warna logo resmi SMP Negeri 292 Jakarta (DESIGN.md Bagian 2).
class AppBrandColors {
  static const Color crestNavy = Color(0xFF02457D);
  static const Color crestGold = Color(0xFFFCC220);
  static const Color crestAmber = Color(0xFFF3831C);
  static const Color crestIvory = Color(0xFFEDE8E2);
  static const Color logoMedallionLightBg = Color(0xFFFFFFFF);
  static const Color logoMedallionDarkBg = Color(0xFFF5F7FA);
  static const Color logoMedallionDarkRim = Color(0xFFFCC220);
}

/// Kurva animasi signature Liquid Glass (DESIGN.md Bagian 6).
class AppMotion {
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Duration themeTransition = Duration(milliseconds: 280);
  static const Duration desktopNav = Duration(milliseconds: 380);
  static const Duration mobileTab = Duration(milliseconds: 400);
  static const Duration themeSwitcher = Duration(milliseconds: 380);

  static const Curve springCurve = Cubic(0.34, 1.56, 0.64, 1.0);
  static const Curve enterCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve exitCurve = Cubic(0.3, 0.0, 1.0, 1.0);
}

/// Palet lengkap Light & Dark Mode Royal Sapphire & Gold Crystal Liquid Glass (DESIGN.md Bagian 3).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final bool isDark;

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;

  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;

  final Color tertiary;
  final Color onTertiary;
  final Color tertiaryContainer;
  final Color onTertiaryContainer;

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color error;
  final Color onError;
  final Color errorContainer;
  final Color onErrorContainer;

  final Color background;
  final Color onBackground;
  final Color surface;
  final Color surfaceDim;
  final Color surfaceBright;

  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;

  final Color onSurface;
  final Color surfaceVariant;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;

  const AppPalette({
    required this.isDark,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.onTertiary,
    required this.tertiaryContainer,
    required this.onTertiaryContainer,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.surfaceDim,
    required this.surfaceBright,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.onSurface,
    required this.surfaceVariant,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
  });

  static const AppPalette light = AppPalette(
    isDark: false,
    primary: Color(0xFF02457D),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD6E7FA),
    onPrimaryContainer: Color(0xFF012B50),
    secondary: Color(0xFFA65200),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFFEF0C7),
    onSecondaryContainer: Color(0xFF6B3400),
    tertiary: Color(0xFF0369A1),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFE0F2FE),
    onTertiaryContainer: Color(0xFF0C4A6E),
    success: Color(0xFF0D7A56),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFD1F7E5),
    onSuccessContainer: Color(0xFF064E37),
    warning: Color(0xFF9A6300),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFEF0C3),
    onWarningContainer: Color(0xFF4A2F00),
    error: Color(0xFFB4232C),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE4E2),
    onErrorContainer: Color(0xFF7A1219),
    background: Color(0xFFF3F6FA),
    onBackground: Color(0xFF0B1F33),
    surface: Color(0xFFF3F6FA),
    surfaceDim: Color(0xFFDCE4EF),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAFD),
    surfaceContainer: Color(0xFFEEF3F9),
    surfaceContainerHigh: Color(0xFFE4ECF5),
    surfaceContainerHighest: Color(0xFFD7E3F0),
    onSurface: Color(0xFF0B1F33),
    surfaceVariant: Color(0xFFDFE7F1),
    onSurfaceVariant: Color(0xFF425469),
    outline: Color(0xFF6F8299),
    outlineVariant: Color(0xFFC5D2E1),
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    primary: Color(0xFF60B2FF),
    onPrimary: Color(0xFF012545),
    primaryContainer: Color(0xFF02457D),
    onPrimaryContainer: Color(0xFFE8F3FF),
    secondary: Color(0xFFFCC220),
    onSecondary: Color(0xFF3A2500),
    secondaryContainer: Color(0xFF4A3304),
    onSecondaryContainer: Color(0xFFFFE394),
    tertiary: Color(0xFF7DD3FC),
    onTertiary: Color(0xFF00344C),
    tertiaryContainer: Color(0xFF0C4A6E),
    onTertiaryContainer: Color(0xFFE0F2FE),
    success: Color(0xFF34D399),
    onSuccess: Color(0xFF003826),
    successContainer: Color(0xFF0A4634),
    onSuccessContainer: Color(0xFFA7F3D0),
    warning: Color(0xFFFCC220),
    onWarning: Color(0xFF3D2700),
    warningContainer: Color(0xFF523600),
    onWarningContainer: Color(0xFFFFE394),
    error: Color(0xFFFDA4AF),
    onError: Color(0xFF680619),
    errorContainer: Color(0xFF7F1D28),
    onErrorContainer: Color(0xFFFFE4E6),
    background: Color(0xFF071321),
    onBackground: Color(0xFFE8F0FA),
    surface: Color(0xFF071321),
    surfaceDim: Color(0xFF050D18),
    surfaceBright: Color(0xFF1A324D),
    surfaceContainerLowest: Color(0xFF040B14),
    surfaceContainerLow: Color(0xFF0B1B2E),
    surfaceContainer: Color(0xFF10243C),
    surfaceContainerHigh: Color(0xFF17304E),
    surfaceContainerHighest: Color(0xFF203E62),
    onSurface: Color(0xFFE8F0FA),
    surfaceVariant: Color(0xFF273E59),
    onSurfaceVariant: Color(0xFFA9BDD4),
    outline: Color(0xFF6F87A3),
    outlineVariant: Color(0xFF273E59),
  );

  @override
  AppPalette copyWith({bool? isDark}) => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    if (t < 0.5) {
      return AppPalette(
        isDark: isDark,
        primary: Color.lerp(primary, other.primary, t)!,
        onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
        primaryContainer: Color.lerp(primaryContainer, other.primaryContainer, t)!,
        onPrimaryContainer: Color.lerp(onPrimaryContainer, other.onPrimaryContainer, t)!,
        secondary: Color.lerp(secondary, other.secondary, t)!,
        onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
        secondaryContainer: Color.lerp(secondaryContainer, other.secondaryContainer, t)!,
        onSecondaryContainer: Color.lerp(onSecondaryContainer, other.onSecondaryContainer, t)!,
        tertiary: Color.lerp(tertiary, other.tertiary, t)!,
        onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
        tertiaryContainer: Color.lerp(tertiaryContainer, other.tertiaryContainer, t)!,
        onTertiaryContainer: Color.lerp(onTertiaryContainer, other.onTertiaryContainer, t)!,
        success: Color.lerp(success, other.success, t)!,
        onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
        successContainer: Color.lerp(successContainer, other.successContainer, t)!,
        onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
        warning: Color.lerp(warning, other.warning, t)!,
        onWarning: Color.lerp(onWarning, other.onWarning, t)!,
        warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
        onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
        error: Color.lerp(error, other.error, t)!,
        onError: Color.lerp(onError, other.onError, t)!,
        errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
        onErrorContainer: Color.lerp(onErrorContainer, other.onErrorContainer, t)!,
        background: Color.lerp(background, other.background, t)!,
        onBackground: Color.lerp(onBackground, other.onBackground, t)!,
        surface: Color.lerp(surface, other.surface, t)!,
        surfaceDim: Color.lerp(surfaceDim, other.surfaceDim, t)!,
        surfaceBright: Color.lerp(surfaceBright, other.surfaceBright, t)!,
        surfaceContainerLowest: Color.lerp(surfaceContainerLowest, other.surfaceContainerLowest, t)!,
        surfaceContainerLow: Color.lerp(surfaceContainerLow, other.surfaceContainerLow, t)!,
        surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
        surfaceContainerHigh: Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
        surfaceContainerHighest: Color.lerp(surfaceContainerHighest, other.surfaceContainerHighest, t)!,
        onSurface: Color.lerp(onSurface, other.onSurface, t)!,
        surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
        onSurfaceVariant: Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
        outline: Color.lerp(outline, other.outline, t)!,
        outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      );
    }
    return AppPalette(
      isDark: other.isDark,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primaryContainer: Color.lerp(primaryContainer, other.primaryContainer, t)!,
      onPrimaryContainer: Color.lerp(onPrimaryContainer, other.onPrimaryContainer, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      secondaryContainer: Color.lerp(secondaryContainer, other.secondaryContainer, t)!,
      onSecondaryContainer: Color.lerp(onSecondaryContainer, other.onSecondaryContainer, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
      tertiaryContainer: Color.lerp(tertiaryContainer, other.tertiaryContainer, t)!,
      onTertiaryContainer: Color.lerp(onTertiaryContainer, other.onTertiaryContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      onErrorContainer: Color.lerp(onErrorContainer, other.onErrorContainer, t)!,
      background: Color.lerp(background, other.background, t)!,
      onBackground: Color.lerp(onBackground, other.onBackground, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceDim: Color.lerp(surfaceDim, other.surfaceDim, t)!,
      surfaceBright: Color.lerp(surfaceBright, other.surfaceBright, t)!,
      surfaceContainerLowest: Color.lerp(surfaceContainerLowest, other.surfaceContainerLowest, t)!,
      surfaceContainerLow: Color.lerp(surfaceContainerLow, other.surfaceContainerLow, t)!,
      surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh: Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      surfaceContainerHighest: Color.lerp(surfaceContainerHighest, other.surfaceContainerHighest, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      onSurfaceVariant: Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  static const String fontFamily = 'Belanosima';
  static const String monoFontFamily = 'RedHatMono';

  static TextStyle monoStyle(
    BuildContext context, {
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double height = 1.5,
  }) {
    final p = context.palette;
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: 0,
      color: color ?? p.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData light() => _buildTheme(AppPalette.light, Brightness.light);

  static ThemeData dark() => _buildTheme(AppPalette.dark, Brightness.dark);

  static ThemeData _buildTheme(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.primaryContainer,
      onPrimaryContainer: p.onPrimaryContainer,
      secondary: p.secondary,
      onSecondary: p.onSecondary,
      secondaryContainer: p.secondaryContainer,
      onSecondaryContainer: p.onSecondaryContainer,
      tertiary: p.tertiary,
      onTertiary: p.onTertiary,
      tertiaryContainer: p.tertiaryContainer,
      onTertiaryContainer: p.onTertiaryContainer,
      error: p.error,
      onError: p.onError,
      errorContainer: p.errorContainer,
      onErrorContainer: p.onErrorContainer,
      surface: p.surface,
      onSurface: p.onSurface,
      surfaceContainerLowest: p.surfaceContainerLowest,
      surfaceContainerLow: p.surfaceContainerLow,
      surfaceContainer: p.surfaceContainer,
      surfaceContainerHigh: p.surfaceContainerHigh,
      surfaceContainerHighest: p.surfaceContainerHighest,
      onSurfaceVariant: p.onSurfaceVariant,
      outline: p.outline,
      outlineVariant: p.outlineVariant,
    );

    final textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 36,
        fontWeight: FontWeight.w400,
        height: 44 / 36,
        letterSpacing: -0.5,
        color: p.onSurface,
      ),
      displayMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w400,
        height: 34 / 28,
        letterSpacing: -0.25,
        color: p.onSurface,
      ),
      headlineLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w400,
        height: 32 / 24,
        letterSpacing: -0.25,
        color: p.onSurface,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w400,
        height: 28 / 20,
        letterSpacing: 0,
        color: p.onSurface,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 26 / 18,
        color: p.onSurface,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 24 / 18,
        color: p.onSurface,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 24 / 16,
        letterSpacing: 0,
        color: p.onSurface,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 22 / 15,
        color: p.onSurface,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        letterSpacing: 0,
        color: p.onSurface,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 18 / 12,
        letterSpacing: 0.1,
        color: p.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 20 / 14,
        letterSpacing: 0.1,
        color: p.onSurface,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 16 / 11,
        letterSpacing: 0.3,
        color: p.onSurfaceVariant,
      ),
    );

    final inputFill = p.isDark
        ? p.surfaceContainerHigh.withValues(alpha: 0.58)
        : p.surfaceContainerHigh.withValues(alpha: 0.72);
    final inputBorderColor = p.isDark
        ? p.outlineVariant.withValues(alpha: 0.78)
        : p.outlineVariant;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      extensions: [p],
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: p.surfaceContainerLow,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: p.outlineVariant.withValues(alpha: p.isDark ? 0.55 : 0.8),
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: p.onSurface,
        titleTextStyle: textTheme.titleMedium,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.isDark
            ? p.surfaceContainer.withValues(alpha: 0.96)
            : p.surfaceContainerLowest.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.7)),
        ),
        titleTextStyle: textTheme.headlineMedium,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.successContainer,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.onSuccessContainer,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: p.success.withValues(alpha: 0.45)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.isDark ? p.surfaceContainerHigh : p.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.75)),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
            p.isDark ? p.surfaceContainerHigh : p.surfaceContainerLowest,
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.75)),
            ),
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.isDark ? p.surfaceContainer : p.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.isDark ? p.surfaceContainer : p.surfaceContainerLowest,
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: p.primary,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: p.primary,
        unselectedLabelColor: p.onSurfaceVariant,
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        dividerColor: p.outlineVariant.withValues(alpha: 0.55),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceContainerHigh.withValues(alpha: p.isDark ? 0.55 : 0.72),
        selectedColor: p.primaryContainer,
        side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.7)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.full)),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.onPrimaryContainer,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return p.primaryContainer;
            }
            return p.surfaceContainerLow.withValues(alpha: 0.65);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return p.onPrimaryContainer;
            }
            return p.onSurfaceVariant;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: p.outlineVariant.withValues(alpha: 0.8))),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.isDark ? p.surfaceContainerHighest : p.onBackground,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: p.outlineVariant.withValues(alpha: 0.45)),
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.isDark ? p.onSurface : p.surfaceBright,
          fontSize: 12,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: const CircleBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.onSurfaceVariant.withValues(alpha: 0.85),
          fontSize: 14,
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.onSurfaceVariant,
          fontSize: 13.5,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: inputBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: p.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: p.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: p.error, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: p.surfaceContainerHigh.withValues(alpha: p.isDark ? 0.55 : 0.72),
          foregroundColor: p.primary,
          side: BorderSide(color: p.outlineVariant.withValues(alpha: 0.85)),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  /// Pasangan warna status absensi terverifikasi WCAG AA/AAA (DESIGN.md Bagian 3 & 8).
  static ({Color bg, Color fg, Color border}) statusStyle(BuildContext context, String status) {
    final p = context.palette;
    switch (status.toUpperCase()) {
      case 'HADIR':
      case 'APPROVED':
      case 'DISETUJUI':
      case 'DITINDAKLANJUTI':
        return (
          bg: p.successContainer,
          fg: p.onSuccessContainer,
          border: p.success.withValues(alpha: p.isDark ? 0.45 : 0.30),
        );
      case 'TELAT':
      case 'PENDING':
      case 'MENUNGGU':
      case 'BARU':
        return (
          bg: p.warningContainer,
          fg: p.onWarningContainer,
          border: p.warning.withValues(alpha: p.isDark ? 0.45 : 0.30),
        );
      case 'SAKIT':
      case 'IZIN':
        return (
          bg: p.tertiaryContainer,
          fg: p.onTertiaryContainer,
          border: p.tertiary.withValues(alpha: p.isDark ? 0.45 : 0.30),
        );
      case 'ALPA':
      case 'REJECTED':
      case 'DITOLAK':
        return (
          bg: p.errorContainer,
          fg: p.onErrorContainer,
          border: p.error.withValues(alpha: p.isDark ? 0.45 : 0.30),
        );
      case 'BELUM_ABSEN':
      default:
        return (
          bg: p.surfaceContainerHigh,
          fg: p.onSurfaceVariant,
          border: p.outlineVariant.withValues(alpha: 0.75),
        );
    }
  }

  static String statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'HADIR':
        return 'Hadir';
      case 'TELAT':
        return 'Telat';
      case 'SAKIT':
        return 'Sakit';
      case 'IZIN':
        return 'Izin';
      case 'ALPA':
        return 'Alpa';
      case 'BELUM_ABSEN':
        return 'Belum Absen';
      case 'PENDING':
        return 'Menunggu';
      case 'APPROVED':
        return 'Disetujui';
      case 'REJECTED':
        return 'Ditolak';
      case 'BARU':
        return 'Baru';
      case 'DITINDAKLANJUTI':
        return 'Ditindaklanjuti';
      default:
        return status;
    }
  }
}
