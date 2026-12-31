import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_text.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/dark_mode.dart';
import 'core/utils/frame.dart';
import 'data/app_settings.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/shell/driver_shell.dart';
import 'features/auth/driver_session.dart';

/// Red Ant Express — Driver app (front-end only, mock data, no API).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Restore language, dark mode and a remembered session (Remember me).
  await AppSettings.instance.load();
  restoreDriverAccount(); // the driver last signed in on this device
  AppColors.dark = AppSettings.instance.darkMode;
  SystemChrome.setSystemUIOverlayStyle(overlayStyle());
  runApp(const RedAntDriverApp());
}

class RedAntDriverApp extends StatelessWidget {
  const RedAntDriverApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSettings.instance,
        builder: (context, _) {
          final s = AppSettings.instance;
          // Kantumruy Pro + taller line height for Khmer, Noto Sans SC for Chinese.
          AppText.khmer = s.language == AppLanguage.km;
          AppText.chinese = s.language == AppLanguage.zh;
          // Profile › Dark mode → Figma "Dark" variable mode. Tokens are read at
          // build time; the toggle reassembles the tree when this flips.
          AppColors.dark = s.darkMode;
          SystemChrome.setSystemUIOverlayStyle(overlayStyle());
          return MaterialApp(
            title: 'Red Ant Driver',
            debugShowCheckedModeBanner: false,
            locale: Locale(s.language.name),
            supportedLocales: const [Locale('en'), Locale('km'), Locale('zh')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.current(),
            scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
              PointerDeviceKind.stylus,
            }),
            // Remember me (30 days) → straight to Home after a reload.
            home: s.sessionValid ? const DriverShell() : const SignInScreen(),
            // Web/desktop: full width up to 880 dp, then centred (FullBleed screens: whole window).
            builder: (context, child) => DarkScope(
              dark: s.darkMode,
              // Sides use the page surface (bgMuted, light/dark) — no frame bars.
              child: ColoredBox(
                color: AppColors.bgMuted,
                // Full-bleed while a screen asks for it (DriverFrame.fullBleed).
                child: ValueListenableBuilder<bool>(
                  valueListenable: DriverFrame.fullBleed,
                  builder: (context, full, _) => LayoutBuilder(
                    builder: (context, box) => Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: full || box.maxWidth <= DriverFrame.contentWidth ? box.maxWidth : DriverFrame.contentWidth,
                        height: box.maxHeight,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

/// Status / navigation bar icons: dark icons on light screens, light icons in dark mode.
SystemUiOverlayStyle overlayStyle() => AppColors.dark
    ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
    : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);
