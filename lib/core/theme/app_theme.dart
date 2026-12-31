import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text.dart';

/// Spacing & radius — Customer Design system · Foundations.
abstract final class AppSpace {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
}

abstract final class AppRadius {
  static const badge = 6.0, small = 10.0, input = 12.0, button = 14.0, card = 16.0, sheet = 24.0;
  static const pill = 999.0;
}

abstract final class AppTheme {
  /// Theme for the current Figma variable mode ([AppColors.dark]): every
  /// colour comes from the tokens, so call this again after the mode flips.
  static ThemeData current() {
    final dark = AppColors.dark;
    final brightness = dark ? Brightness.dark : Brightness.light;
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppText.family,
      fontFamilyFallback: AppText.fallback,
      // Light keeps bg/subtle; dark pages sit on bg/muted (Figma dark frames).
      scaffoldBackgroundColor: dark ? AppColors.bgMuted : AppColors.bgSubtle,
      canvasColor: AppColors.bgCanvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.brandLogo,
        brightness: brightness,
        primary: AppColors.buttonPrimary,
        surface: AppColors.bgCanvas,
        onSurface: dark ? AppColors.textPrimary : null,
        onSurfaceVariant: dark ? AppColors.textSecondary : null,
        outline: dark ? AppColors.borderStrong : null,
        outlineVariant: dark ? AppColors.borderDefault : null,
        error: AppColors.danger,
      ),
      splashFactory: InkRipple.splashFactory,
    );
    return base.copyWith(
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.h3,
        foregroundColor: AppColors.textPrimary,
      ),
      // Text buttons (Not now, Retake, links): neutral grey press / hover, not the
      // brand-pink Material default, and the button radius instead of a stadium.
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStatePropertyAll(AppColors.textPrimary.withValues(alpha: 0.06)),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)))),
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        ),
      ),
      dividerTheme: DividerThemeData(color: AppColors.borderDefault, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: AppColors.bgCanvas,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: AppColors.borderDefault),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.bgCanvas,
        hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: _border(AppColors.borderDefault),
        enabledBorder: _border(AppColors.borderDefault),
        focusedBorder: _border(AppColors.actionPrimary, 1.5),
        errorBorder: _border(AppColors.danger),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: AppColors.borderStrong, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.actionPrimary : AppColors.bgCanvas,
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.actionPrimary : AppColors.borderStrong,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.bgInverseRaised : AppColors.bgInverse,
        contentTextStyle: AppText.bodyStrong.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.input)),
      ),
      // Dark-only surfaces (null keeps the light defaults exactly as before).
      dialogTheme: dark ? DialogThemeData(
        backgroundColor: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
      ) : null,
      bottomSheetTheme: dark ? BottomSheetThemeData(
        backgroundColor: AppColors.bgCanvas,
        modalBackgroundColor: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
      ) : null,
      popupMenuTheme: dark ? PopupMenuThemeData(
        color: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
      ) : null,
      drawerTheme: dark ? DrawerThemeData(backgroundColor: AppColors.bgCanvas, surfaceTintColor: Colors.transparent) : null,
    );
  }

  static OutlineInputBorder _border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: c, width: w),
      );
}
