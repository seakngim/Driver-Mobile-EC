import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_colors.dart';

enum AppLanguage { en, km, zh }

extension AppLanguageX on AppLanguage {
  /// Native name shown in the language picker.
  String get label => switch (this) { AppLanguage.en => 'English', AppLanguage.km => 'ខ្មែរ', AppLanguage.zh => '中文' };
  String get english => switch (this) { AppLanguage.en => 'English', AppLanguage.km => 'Khmer', AppLanguage.zh => 'Chinese' };
}

/// Language, appearance and the mock session. Saved on the device
/// (shared_preferences → browser localStorage on web) so a reload keeps them.
/// Only flags are stored — never an email, phone, password or code; auth
/// fields still always open empty.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final instance = AppSettings._();

  SharedPreferences? _prefs;

  /// "Remember me" keeps the driver signed in on this device for 30 days.
  static const rememberFor = Duration(days: 30);
  DateTime? _signedInUntil;

  /// True when a remembered session is still valid → app opens on Home.
  bool get sessionValid => _signedInUntil != null && DateTime.now().isBefore(_signedInUntil!);

  /// Call once in main() before runApp.
  Future<void> load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      language = AppLanguage.values.firstWhere((l) => l.name == p.getString('language'), orElse: () => AppLanguage.en);
      darkMode = p.getBool('darkMode') ?? false;
      deviceTrusted = p.getBool('deviceTrusted') ?? false;
      accountId = p.getString('accountId');
      final until = p.getInt('signedInUntil');
      _signedInUntil = until == null ? null : DateTime.fromMillisecondsSinceEpoch(until);
      if (!sessionValid) _signedInUntil = null;
      AppColors.dark = darkMode;
    } catch (_) {
      // Storage unavailable (private window etc.) — run with defaults.
    }
  }

  void _save() {
    final p = _prefs;
    if (p == null) return;
    p.setString('language', language.name);
    p.setBool('darkMode', darkMode);
    p.setBool('deviceTrusted', deviceTrusted);
    final a = accountId;
    a == null ? p.remove('accountId') : p.setString('accountId', a);
    final u = _signedInUntil;
    u == null ? p.remove('signedInUntil') : p.setInt('signedInUntil', u.millisecondsSinceEpoch);
  }

  /// After a successful sign-in with "Remember me" on.
  void rememberSession() {
    _signedInUntil = DateTime.now().add(rememberFor);
    _save();
  }

  /// Log out / delete account / sign-in without "Remember me".
  void forgetSession() {
    _signedInUntil = null;
    _save();
  }

  AppLanguage language = AppLanguage.en;

  /// Profile › Dark mode → Figma "Driver app — Dark mode" frames.
  bool darkMode = false;

  /// Driver ID of the last driver signed in on this device ("DRV-20931").
  /// Kept after Log out. Only the ID — never the email, phone or password.
  String? accountId;

  /// A password sign-in as [id].
  void setAccount(String id) {
    accountId = id;
    _save();
  }

  /// This phone already passed 2-step verification (05) — later sign-ins skip it.
  bool deviceTrusted = false;

  /// Flip dark mode from anywhere (Profile): colour tokens are
  /// getters read at build time, so the whole tree is reassembled.
  void setDarkMode(bool v) {
    if (v == darkMode) return;
    darkMode = v;
    AppColors.dark = v;
    _save();
    notifyListeners();
    WidgetsBinding.instance.reassembleApplication();
  }

  /// Call after setting [deviceTrusted] directly.
  void touch() {
    _save();
    notifyListeners();
  }

  void setLanguage(AppLanguage l) {
    if (l == language) return;
    language = l;
    _save();
    notifyListeners();
  }
}
