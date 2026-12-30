import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const ink = Color(0xFF17141F);
  static const muted = Color(0xFF6A6476);
  static const line = Color(0xFFE7E3EE);
  static const mist = Color(0xFFF5F3F9);
  static const paper = Colors.white;

  /// Quiet text on [ink].
  static const onInk = Color(0xFFC9C3D6);
  static const danger = Color(0xFFC62828);
}

/// Phone's own bars over light screens: see-through at the top, so the page's
/// colour reaches the edge.
const darkBarIcons = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: AppColors.paper,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// The same, over the camera screens.
const lightBarIcons = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: AppColors.ink,
  systemNavigationBarIconBrightness: Brightness.light,
);

/// Every weekday has its own colour, so a month later "the orange day" is one
/// more thing to remember it by. All are light enough for ink text.
Color dayColor(DateTime day) => const [
      Color(0xFF86ABFF), // Monday
      Color(0xFFFF8E72), // Tuesday
      Color(0xFF4FDDB6), // Wednesday
      Color(0xFFFFCE45), // Thursday
      Color(0xFFFF93C5), // Friday
      Color(0xFFB79BFF), // Saturday
      Color(0xFFC6EE42), // Sunday
    ][day.weekday - 1];

/// Headlines, amounts and dates.
TextStyle display(double size, {Color color = AppColors.ink}) => TextStyle(
      fontFamily: 'Bricolage',
      fontWeight: FontWeight.w800,
      fontSize: size,
      height: 1.05,
      letterSpacing: size * -0.02,
      color: color,
    );

ThemeData buildTheme(Color accent) {
  const ink = AppColors.ink;
  final scheme = ColorScheme.fromSeed(seedColor: accent).copyWith(
    primary: ink,
    onPrimary: Colors.white,
    secondary: accent,
    onSecondary: ink,
    surface: AppColors.paper,
    onSurface: ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
    error: AppColors.danger,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: AppColors.paper,
    splashFactory: InkSparkle.splashFactory,
  );
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  const buttonText =
      TextStyle(fontFamily: 'Figtree', fontSize: 17, fontWeight: FontWeight.w700);
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: display(24),
      systemOverlayStyle: darkBarIcons,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: ink,
        disabledBackgroundColor: AppColors.mist,
        disabledForegroundColor: AppColors.muted,
        minimumSize: const Size(64, 58),
        shape: button,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(64, 54),
        side: const BorderSide(color: AppColors.line, width: 1.5),
        shape: button,
        textStyle: buttonText.copyWith(fontSize: 16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(48, 48),
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.mist,
      hintStyle: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: ink, width: 1.5),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.line,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? ink : AppColors.mist),
    ),
  );
}
