import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// The web app's tokens (brand-600, sidebar, sun...), so both apps look like one product.
class AppColors {
  AppColors._();

  static const primary = Color(0xFF6258FF); // brand-600: buttons, login panel, current chart bar
  static const primaryDark = Color(0xFF4B41E0); // brand-700: pressed, gradient end
  static const primarySoft = Color(0xFFDCDAFF); // brand-100: older chart bars
  static const primaryTint = Color(0xFFEFEEFF); // brand-50: light tints
  static const link = Color(0xFF4338CA); // "Forgot password?", "Create one"
  static const accent = Color(0xFFFFAE1A); // sun: logo square, avatar, main call-to-action
  static const coral = Color(0xFFFF6B6B); // badges, alerts
  static const danger = Color(0xFFDC2626); // red-600: Log out

  static const navy = Color(0xFF2B2A6A); // sidebar: banner, dark surfaces
  static const navyActive = Color(0xFF3D3C87); // selected nav item

  static const ink = Color(0xFF1A1A3A); // headings, labels
  static const muted = Color(0xFF6B6B8A); // subtitles, secondary text
  static const hint = Color(0xFF8A8AA0); // input placeholders
  static const border = Color(0xFFD9DAE8); // inputs
  static const line = Color(0xFFE8E8F0); // cards
  static const background = Color(0xFFF5F6FB); // canvas: app pages
  static const surface = Colors.white; // cards, inputs

  // Status pairs: text colour on a pale tint (stat-card icons, pills).
  static const green = Color(0xFF0B7A58);
  static const greenSoft = Color(0xFFDDF6EC);
  static const amber = Color(0xFF8A5A00);
  static const amberSoft = Color(0xFFFFF1CC);
  static const blue = Color(0xFF0369A1);
  static const blueSoft = Color(0xFFDDF1FC);
  static const red = Color(0xFFB42318);
  static const redSoft = Color(0xFFFFE4E1);
}

/// Tinted icon colours, as Tailwind shades so they match the web: e.g. emerald-50 / 100 / 200 / 700.
enum Tone {
  green(Color(0xFFECFDF5), Color(0xFFD1FAE5), Color(0xFFA7F3D0), Color(0xFF047857)),
  amber(Color(0xFFFFFBEB), Color(0xFFFEF3C7), Color(0xFFFDE68A), Color(0xFFB45309)),
  blue(Color(0xFFF0F9FF), Color(0xFFE0F2FE), Color(0xFFBAE6FD), Color(0xFF0369A1)),
  red(Color(0xFFFEF2F2), Color(0xFFFEE2E2), Color(0xFFFECACA), Color(0xFFB91C1C)),
  violet(Color(0xFFF5F3FF), Color(0xFFEDE9FE), Color(0xFFDDD6FE), Color(0xFF6D28D9)),
  brand(AppColors.primaryTint, AppColors.primaryTint, AppColors.primarySoft, AppColors.primaryDark);

  const Tone(this.faint, this.soft, this.glow, this.strong);
  final Color faint; // 50: row icon tiles
  final Color soft; // 100: stat-card icon tiles, notification circles
  final Color glow; // 200: stat-card corner glow
  final Color strong; // 700: the icon itself
}

/// The web's ease-out for things appearing: fast at first, gently settling.
const easeOutSoft = Cubic(0.2, 0.7, 0.2, 1);

/// [googleFonts] is false in tests, which can't download fonts.
ThemeData buildAppTheme({bool googleFonts = true}) {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      error: AppColors.red,
    ),
    scaffoldBackgroundColor: AppColors.background,
  );

  final text = (googleFonts ? GoogleFonts.plusJakartaSansTextTheme(base.textTheme) : base.textTheme).apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );

  const radius = BorderRadius.all(Radius.circular(12));
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: color, width: width));

  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: text.bodyLarge?.copyWith(color: AppColors.hint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: outline(AppColors.border),
      enabledBorder: outline(AppColors.border),
      focusedBorder: outline(AppColors.primary, 1.5),
      errorBorder: outline(AppColors.red),
      focusedErrorBorder: outline(AppColors.red, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.6),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: AppColors.border),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: Colors.transparent,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => text.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
          )),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFEDEEF4), space: 1),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      side: const BorderSide(color: AppColors.muted, width: 1.5),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.link,
        textStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: AppColors.line),
      ),
    ),
  );
}
