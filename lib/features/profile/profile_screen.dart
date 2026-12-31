import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../earnings/wallet_screen.dart';
import '../shell/driver_shell.dart';
import 'documents_screen.dart';
import 'driver_level_screen.dart';
import 'edit_profile_screen.dart';
import 'language_screen.dart';
import 'log_out_sheet.dart';
import 'notification_settings_screen.dart';
import 'performance_screen.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';
import 'help_center_screens.dart';
import '../home/home_widgets.dart' show showSupportSheet;
import 'safety_screens.dart';
import 'terms_privacy_screen.dart';
import 'vehicle_screen.dart';

/// Profile, settings (dark mode, language) and payout changes.
final _profileChanges = Listenable.merge([ProfileState.instance, AppSettings.instance, DriverStore.instance]);

/// P1 · Profile & settings (tab 4, full scroll).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      body: LoadingGate(
        id: 'profile',
        skeleton: const ProfileSkeleton(),
        child: ListenableBuilder(
        listenable: Listenable.merge([ProfileState.instance, AppSettings.instance]),
        builder: (context, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            const _Hero(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 124),
              child: _columns(context, [
                _TierCard(onTap: () => _push(context, const DriverLevelScreen())),
                const SizedBox(height: 18),
                const _AccountGroup(),
              ], [
                const _PreferencesGroup(),
                const SizedBox(height: 18),
                const GroupLabel('Support'),
                MenuCard(children: [
                  MenuRow(
                    icon: Icons.help_outline_rounded,
                    label: 'Help center',
                    fg: AppColors.textBody,
                    bg: AppColors.bgMuted,
                    onTap: () => openHelpCenter(context),
                  ),
                  // Was in the removed menu drawer.
                  MenuRow(
                    icon: Icons.headset_mic_outlined,
                    label: 'Contact support',
                    fg: AppColors.violet,
                    bg: AppColors.violetBg,
                    onTap: () => showSupportSheet(context),
                  ),
                  MenuRow(
                    icon: Icons.verified_user_outlined,
                    label: 'Safety toolkit',
                    fg: AppColors.success,
                    bg: AppColors.successBg,
                    onTap: () => _push(context, const SafetyToolkitScreen()),
                  ),
                  MenuRow(
                    icon: Icons.description_outlined,
                    label: 'Terms & privacy',
                    fg: AppColors.textBody,
                    bg: AppColors.bgMuted,
                    onTap: () => _push(context, const TermsPrivacyScreen()),
                  ),
                ]),
                const SizedBox(height: 18),
                Material(
                  color: AppColors.bgCanvas,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.actionPrimary.withValues(alpha: 0.3)),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => showLogOutSheet(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.logout_rounded, size: 18, color: AppColors.textLink),
                        const SizedBox(width: 10),
                        T('Log out', style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textLink)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(trn(context, 'Red Ant Driver v{v}', {'v': '3.8.0 (412)'}),
                    textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.textSecondary)),
              ]),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Phone: one column (left then right). Tablet (≥ 600 dp): two top-aligned
/// columns — Tier + Account | Preferences + Support + Log out.
Widget _columns(BuildContext context, List<Widget> left, List<Widget> right) {
  if (!isTablet(context)) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...left, const SizedBox(height: 18), ...right]);
  }
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
    const SizedBox(width: 16),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
  ]);
}

// ── Dark hero (dark in both modes) ────────────────────────────────
class _Hero extends StatelessWidget {
  const _Hero();

  static const _bg = Color(0xFF0F172A);
  static const _raised = Color(0xFF1E293B);
  static const _stroke = Color(0xFF334155);
  static const _muted = Color(0xFF94A3B8);

  // const in the parent → watch the profile here so edits show at once.
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _profileChanges, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final v = ProfileState.instance.vehicle;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        color: _bg,
        child: Stack(children: [
          const Positioned(left: 170, top: -150, child: HeroGlow(size: 380, opacity: 0.85)),
          const Positioned(left: -120, bottom: -140, child: HeroGlow(size: 280, color: Color(0xFF0EA5E9), opacity: 0.18)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Title row
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(children: [
                    SquareButton(icon: Icons.chevron_left, dark: true, tooltip: 'Back', onTap: () => DriverShell.backToHome(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: T('Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.h1.copyWith(fontSize: 24, color: Colors.white)),
                    ),
                    SquareButton(
                      icon: Icons.edit_outlined,
                      dark: true,
                      tooltip: 'Edit profile',
                      onTap: () => openEditProfile(context),
                    ),
                  ]),
                ),
                // Identity
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(children: [
                    const _Avatar(),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(ProfileState.instance.nameEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.h2.copyWith(fontSize: 20, color: Colors.white)),
                        const SizedBox(height: 3),
                        Text(Mock.driverId, style: mono(12, color: const Color(0xFF7DD3FC))),
                        const SizedBox(height: 3),
                        Text(
                          trn(context, '{vehicle} · {city} · since {date}', {
                            'vehicle': tr(context, v.type),
                            'city': tr(context, ProfileState.instance.city),
                            'date': Mock.memberSince,
                          }),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(color: _muted, fontWeight: FontWeight.w500),
                        ),
                      ]),
                    ),
                  ]),
                ),
                // Stats
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: ListenableBuilder(
                    listenable: DriverStore.instance,
                    builder: (context, _) {
                      final s = DriverStore.instance;
                      void open() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PerformanceScreen()));
                      return Row(children: [
                        _Stat(value: s.rating.toStringAsFixed(1), label: 'Rating', star: true, onTap: open),
                        const SizedBox(width: 8),
                        _Stat(value: _thousands(ProfileState.deliveriesAllTime), label: 'Deliveries', onTap: open),
                        const SizedBox(width: 8),
                        _Stat(value: '${s.acceptance}%', label: 'Acceptance', onTap: open),
                        const SizedBox(width: 8),
                        _Stat(value: '${ProfileState.completion}%', label: 'Completion', onTap: open),
                      ]);
                    },
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 72,
        height: 72,
        child: Stack(clipBehavior: Clip.none, children: [
          DriverAvatar(
            size: 72,
            border: Border.all(color: Colors.white, width: 3),
            textStyle: AppText.h1.copyWith(fontSize: 24, color: Colors.white),
          ),
          // Green check = verified driver; amber clock = new photo in review.
          Positioned(
            left: 47,
            top: 47,
            child: Tooltip(
              message: tr(context, ProfileState.instance.photoInReview != null ? 'New photo in review' : 'Verified'),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: ProfileState.instance.photoInReview != null ? AppColors.warning : const Color(0xFF16A34A),
                  shape: BoxShape.circle,
                  border: Border.all(color: _Hero._bg, width: 3),
                ),
                child: Icon(ProfileState.instance.photoInReview != null ? Icons.schedule_rounded : Icons.check_rounded, size: 12, color: Colors.white),
              ),
            ),
          ),
        ]),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.star = false, this.onTap});
  final String value, label;
  final bool star;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: _Hero._raised,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: _Hero._stroke)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (star) ...[const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)), const SizedBox(width: 3)],
                  Flexible(child: Text(value, maxLines: 1, style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 2),
                Text(tr(context, label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(fontSize: 11, color: _Hero._muted)),
              ]),
            ),
          ),
        ),
      );
}

// ── Gold tier card ────────────────────────────────────────────────
class _TierCard extends StatelessWidget {
  const _TierCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              IconTile(Icons.workspace_premium_outlined, fg: AppColors.warning, bg: AppColors.bgCanvas, size: 44, iconSize: 22, radius: 14),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('Gold driver', style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.warning)),
                  const SizedBox(height: 6),
                  ProgressBar(value: ProfileState.points / ProfileState.nextLevelAt, color: AppColors.warning, track: AppColors.bgCanvas),
                  const SizedBox(height: 6),
                  Text(
                    trn(context, '{n} points to Platinum · priority orders', {'n': ProfileState.nextLevelAt - ProfileState.points}),
                    style: AppText.caption.copyWith(color: AppColors.warning),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.warning),
            ]),
          ),
        ),
      );
}

// ── ACCOUNT ───────────────────────────────────────────────────────
class _AccountGroup extends StatelessWidget {
  const _AccountGroup();

  // const in the parent → watch the profile here so edits show at once.
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _profileChanges, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final p = ProfileState.instance;
    final expiring = p.expiringCount;
    final review = p.inReviewCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const GroupLabel('Account'),
      MenuCard(children: [
        MenuRow(
          icon: Icons.person_outline_rounded,
          label: 'Personal information',
          fg: AppColors.info,
          bg: AppColors.infoBg,
          onTap: () => openEditProfile(context),
        ),
        MenuRow(
          icon: Icons.pedal_bike_outlined,
          label: 'Vehicle information',
          fg: AppColors.actionPrimary,
          bg: AppColors.actionPrimarySubtle,
          value: p.vehicle.plate,
          translateValue: false,
          onTap: () => ProfileScreen._push(context, const VehicleScreen()),
        ),
        MenuRow(
          icon: Icons.insert_drive_file_outlined,
          label: 'Documents',
          fg: AppColors.warning,
          bg: AppColors.warningBg,
          badge: expiring > 0
              ? Pill(trn(context, '{n} EXPIRING', {'n': expiring}), fg: AppColors.warning, bg: AppColors.warningBg)
              : review > 0
                  ? Pill(trn(context, '{n} IN REVIEW', {'n': review}), fg: AppColors.info, bg: AppColors.infoBg)
                  : null,
          onTap: () => ProfileScreen._push(context, const DocumentsScreen()),
        ),
        ListenableBuilder(
          listenable: DriverStore.instance,
          builder: (context, _) => MenuRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Payout methods',
            fg: AppColors.success,
            bg: AppColors.successBg,
            value: DriverStore.instance.payoutAccount,
            translateValue: false,
            onTap: () => ProfileScreen._push(context, const WalletScreen()),
          ),
        ),
      ]),
    ]);
  }
}

// ── PREFERENCES ───────────────────────────────────────────────────
class _PreferencesGroup extends StatelessWidget {
  const _PreferencesGroup();

  // const in the parent → watch the profile here so edits show at once.
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _profileChanges, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final s = AppSettings.instance;
    final p = ProfileState.instance;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const GroupLabel('Preferences'),
      MenuCard(children: [
        MenuRow(
          icon: Icons.language_rounded,
          label: 'Language',
          fg: AppColors.violet,
          bg: AppColors.violetBg,
          value: s.language.label,
          translateValue: false,
          onTap: () => ProfileScreen._push(context, const LanguageScreen()),
        ),
        MenuRow(
          icon: s.darkMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
          label: 'Appearance',
          fg: AppColors.violet,
          bg: AppColors.violetBg,
          trailing: _ThemeSwitch(dark: s.darkMode),
        ),
        MenuRow(
          icon: Icons.notifications_none_rounded,
          label: 'Notifications',
          fg: AppColors.actionPrimary,
          bg: AppColors.actionPrimarySubtle,
          onTap: () => ProfileScreen._push(context, const NotificationSettingsScreen()),
        ),
        MenuRow(
          icon: Icons.navigation_outlined,
          label: 'Navigation app',
          fg: AppColors.info,
          bg: AppColors.infoBg,
          value: p.navigationApp,
          translateValue: false,
          onTap: () => _pickNavigationApp(context),
        ),
      ]),
    ]);
  }

  static Future<void> _pickNavigationApp(BuildContext context) => showCardSheet<void>(
        context,
        builder: (ctx) => ListenableBuilder(
          listenable: ProfileState.instance,
          builder: (ctx, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SheetHeader('Navigation app', subtitle: 'Opens when you tap Navigate on an order.'),
            const SizedBox(height: 16),
            for (final app in const ['Google Maps', 'Waze', 'Apple Maps'])
              OptionTile(
                label: app,
                icon: Icons.navigation_outlined,
                selected: ProfileState.instance.navigationApp == app,
                onTap: () {
                  ProfileState.instance.set(navigationApp: app);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      );
}

/// Figma "Theme switch": Light | Dark segments → AppSettings.setDarkMode.
class _ThemeSwitch extends StatelessWidget {
  const _ThemeSwitch({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _segment(context, Icons.light_mode_outlined, 'Light', !dark, () => AppSettings.instance.setDarkMode(false)),
          const SizedBox(width: 2),
          _segment(context, Icons.dark_mode_outlined, 'Dark', dark, () => AppSettings.instance.setDarkMode(true)),
        ]),
      );

  Widget _segment(BuildContext context, IconData icon, String label, bool on, VoidCallback onTap) => Semantics(
        selected: on,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: on ? null : onTap,
          child: Container(
            height: 30,
            constraints: const BoxConstraints(minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: on ? AppColors.bgCanvas : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              boxShadow: on ? const [BoxShadow(color: Color(0x1F0F1729), blurRadius: 3, offset: Offset(0, 1))] : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 16, color: AppColors.textPrimary),
              const SizedBox(width: 6),
              Text(tr(context, label), style: AppText.label.copyWith(color: AppColors.textPrimary)),
            ]),
          ),
        ),
      );
}
