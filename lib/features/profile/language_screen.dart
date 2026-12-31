import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../home/home_state.dart';
import '../home/shift_sheets.dart';
import '../shell/driver_shell.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P4 · Language — English / ខ្មែរ / 中文 with a live preview.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  late AppLanguage _selected = AppSettings.instance.language;

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning, {name}' : (h < 18 ? 'Good afternoon, {name}' : 'Good evening, {name}');
  }

  static String _englishSub(AppLanguage l) => l == AppLanguage.zh ? 'Chinese (Simplified)' : l.english;

  void _save() {
    final changed = _selected != AppSettings.instance.language;
    final root = Navigator.of(context, rootNavigator: true).context;
    AppSettings.instance.setLanguage(_selected);
    Navigator.pop(context);
    // Toast after the rebuild so it shows in the new language.
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (root.mounted) showToast(root, 'Language updated');
      });
    }
  }

  /// Preview button → Home, then the same action as Home's button:
  /// Start shift → online · End shift → S1 End shift sheet · End break → online.
  /// An unsaved language pick is asked about first.
  Future<void> _shiftAction() async {
    if (_selected != AppSettings.instance.language) {
      final save = await showCardSheet<bool>(
        context,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(trn(ctx, 'Switch to {language} first?', {'language': _selected.label}),
              subtitle: 'You picked a new language but haven’t saved it yet.'),
          const SizedBox(height: 16),
          AppButton(label: 'Save and continue', onPressed: () => Navigator.pop(ctx, true)),
          const SizedBox(height: 10),
          AppButton(label: 'Keep current language', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx, false)),
        ]),
      );
      if (save == null || !mounted) return;
      if (save) AppSettings.instance.setLanguage(_selected);
    }
    if (!mounted) return;
    DriverShell.goHomeThen(context, (home) {
      switch (DriverStore.instance.shift) {
        case ShiftState.off:
          HomeState.instance.startShift();
          showToast(home, 'You’re online — shift started', icon: Icons.power_settings_new_rounded);
        case ShiftState.on:
          showEndShiftSheet(home);
        case ShiftState.onBreak:
          HomeState.instance.endBreakEarly();
          showToast(home, 'You’re back online', icon: Icons.power_settings_new_rounded);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProfilePage(
      title: 'Language',
      bottom: AppButton(label: 'Save', onPressed: _save),
      children: [
        const GroupLabel('App language'),
        // Standard option rows (baseline: Edit profile › Gender).
        for (final l in AppLanguage.values)
          OptionTile(label: l.label, sub: _englishSub(l), selected: l == _selected, onTap: () => setState(() => _selected = l)),
        const SizedBox(height: 18),
        const GroupLabel('Preview'),
        _Preview(language: _selected, greeting: _greeting(), onShift: _shiftAction),
        const SizedBox(height: 18),
        const GroupLabel('Voice navigation'),
        ListenableBuilder(
          listenable: ProfileState.instance,
          builder: (context, _) => MenuCard(children: [
            MenuRow(
              icon: Icons.volume_up_outlined,
              label: ProfileState.instance.voiceLanguage,
              // "Same as app language" → say which one (follows the pick above).
              sub: ProfileState.instance.voiceLanguage == 'Same as app language' ? _englishSub(_selected) : null,
              fg: AppColors.textBody,
              bg: AppColors.bgMuted,
              onTap: () => _pickVoice(context),
            ),
          ]),
        ),
      ],
    );
  }

  static Future<void> _pickVoice(BuildContext context) => showCardSheet<void>(
        context,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHeader('Voice navigation', subtitle: 'Language for spoken turn-by-turn directions.'),
          const SizedBox(height: 16),
          for (final v in const ['Same as app language', 'English', 'Khmer', 'Chinese (Simplified)'])
            OptionTile(
              label: v,
              selected: ProfileState.instance.voiceLanguage == v,
              onTap: () {
                ProfileState.instance.set(voiceLanguage: v);
                Navigator.pop(ctx);
              },
            ),
        ]),
      );
}

/// P4 preview: how the top of your Home screen will read in the language
/// being picked — before Save. Greeting, today's earnings and the shift
/// button as it is right now (Start shift / End shift / End break). The
/// button works like Home's: it goes to Home and does the same thing.
class _Preview extends StatelessWidget {
  const _Preview({required this.language, required this.greeting, required this.onShift});
  final AppLanguage language;
  final String greeting;
  final VoidCallback onShift;

  @override
  Widget build(BuildContext context) {
    final km = language == AppLanguage.km;
    // Fonts for the picked language, even while the app is in another one.
    final fallback = [
      GoogleFonts.getFont('Kantumruy Pro').fontFamily!,
      GoogleFonts.getFont('Noto Sans SC').fontFamily!,
    ];
    TextStyle f(TextStyle s, double latinHeight) => s.copyWith(fontFamilyFallback: fallback, height: km ? latinHeight + 0.3 : latinHeight);

    return Localizations.override(
      context: context,
      locale: Locale(language.name),
      child: Builder(
        builder: (context) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.home_outlined, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${tr(context, 'Home')} · ${language.label}',
                    style: f(AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w600), 1.3)),
              ),
              Pill(language.name.toUpperCase(), fg: AppColors.textBody, bg: AppColors.bgMuted),
            ]),
            const SizedBox(height: 10),
            Text(
              trn(context, greeting, {'name': Mock.firstName}),
              style: f(AppText.title.copyWith(fontWeight: FontWeight.w800), 1.35),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text(tr(context, 'Today’s earnings'),
                    style: f(AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500), 1.35)),
              ),
              Text(money(DriverStore.instance.earningsToday), style: AppText.title.copyWith(fontSize: 15)),
            ]),
            const SizedBox(height: 12),
            // Same button Home shows right now — and it does the same thing.
            AppButton(
              label: switch (DriverStore.instance.shift) {
                ShiftState.off => 'Start shift',
                ShiftState.on => 'End shift',
                ShiftState.onBreak => 'End break & go online',
              },
              type: DriverStore.instance.shift == ShiftState.on ? ButtonType.secondary : ButtonType.primary,
              icon: Icons.power_settings_new_rounded,
              size: ButtonSize.medium,
              onPressed: onShift,
            ),
          ]),
        ),
      ),
    );
  }
}
