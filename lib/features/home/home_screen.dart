import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/red_ant_logo.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../earnings/wallet_screen.dart';
import '../orders/active_job_screen.dart';
import '../orders/available_orders_screen.dart';
import '../orders/new_order_screen.dart';
import '../orders/orders_widgets.dart' show CountdownRing;
import '../shell/driver_shell.dart';
import 'home_state.dart';
import 'home_widgets.dart';
import 'hot_zones_screen.dart';
import 'notice_detail_screen.dart';
import 'notifications_screen.dart';
import 'scan_qr_screen.dart';
import 'shift_sheets.dart';
import '../profile/profile_widgets.dart';
import '../profile/profile_state.dart';

// Hero header colours: the dashboard header is dark in BOTH modes (Figma D1).
const _heroBg = Color(0xFF0F172A);
const _heroRaised = Color(0xFF1E293B);
const _heroStroke = Color(0xFF334155);
const _slate400 = Color(0xFF94A3B8);
const _sky300 = Color(0xFF7DD3FC);
const _green400 = Color(0xFF50CD89);
const _green900 = Color(0xFF14532D);
const _amber = Color(0xFFF59E0B);
const _amberDeep = Color(0xFF422006);

/// Tab 0 · Home. D1 dashboard (on shift), D0 (off shift), B2 (on break).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bgMuted,
    // _Live makes every const child below that calls _Live.watch rebuild
    // when the shift / orders / break change (a const child returned from
    // a ListenableBuilder is otherwise never rebuilt).
    body: LoadingGate(
      id: 'home',
      skeleton: const HomeSkeleton(),
      child: _Live(
        notifier: _homeChanges,
        child: Builder(
          builder: (context) {
            _Live.watch(context);
            return DriverStore.instance.shift == ShiftState.onBreak ? const _BreakView() : const _Dashboard();
          },
        ),
      ),
    ),
  );
}

final _homeChanges = Listenable.merge([DriverStore.instance, HomeState.instance, ProfileState.instance]);

class _Live extends InheritedNotifier<Listenable> {
  const _Live({required super.notifier, required super.child});

  /// Rebuild the calling widget whenever the store or home state changes.
  static void watch(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Live>();
}

// ═══ D1 / D0 · Dashboard ══════════════════════════════════════════
class _Dashboard extends StatelessWidget {
  const _Dashboard();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final s = DriverStore.instance;
    final offers = s.offers;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const _Hero(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.current != null) ...[_CurrentJobBanner(job: s.current!), const SizedBox(height: 18)],
              const _EarningsCard(),
              const SizedBox(height: 18),
              const SectionHead('Quick actions'),
              const SizedBox(height: 12),
              const _QuickActions(),
              const SizedBox(height: 18),
              SectionHead(
                'Available orders',
                badge: offers.isEmpty ? null : trn(context, '{n} nearby', {'n': offers.length}),
                action: 'See all',
                onAction: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AvailableOrdersScreen())),
              ),
              const SizedBox(height: 12),
              if (offers.isEmpty)
                AppCard(
                  radius: 20,
                  child: Row(
                    children: [
                      IconTile(Icons.inbox_outlined, fg: AppColors.textSecondary, bg: AppColors.bgMuted),
                      const SizedBox(width: 12),
                      Expanded(child: T('No orders nearby right now. We’ll ping you when one comes in.', style: AppText.body)),
                    ],
                  ),
                )
              else if (isTablet(context))
                // Tablet: the two newest offers side by side (top-aligned).
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final (i, j) in offers.take(2).indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: _OrderCard(job: j)),
                    ],
                    if (offers.length == 1) ...[const SizedBox(width: 12), const Expanded(child: SizedBox.shrink())],
                  ]),
                )
              else
                for (final j in offers.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OrderCard(job: j),
                  ),
              const SizedBox(height: 6),
              SectionHead(
                'Notifications',
                badge: s.unreadCount > 0 ? trn(context, '{n} new', {'n': s.unreadCount}) : null,
                action: 'View all',
                onAction: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
              ),
              const SizedBox(height: 12),
              AppCard(
                radius: 20,
                padding: EdgeInsets.zero,
                child: Column(
                  children: [for (final (i, n) in s.notices.take(3).indexed) NoticeTile(notice: n, divider: i > 0, onTap: () => openNotice(context, n))],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Hero header ───────────────────────────────────────────────────
class _Hero extends StatelessWidget {
  const _Hero();

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning, {name}' : (h < 18 ? 'Good afternoon, {name}' : 'Good evening, {name}');
  }

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    return _HeroShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _TopBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trn(context, _greeting(), {'name': Mock.firstName}),
                  style: AppText.h2.copyWith(color: Colors.white),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: _slate400),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        trn(context, 'Zone {z} · {d} · {id}', {'z': Mock.zone, 'd': tr(context, Mock.today), 'id': Mock.driverId}),
                        style: AppText.label.copyWith(color: _slate400, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _ShiftCard()),
        ],
      ),
    );
  }
}

/// Dark rounded header with the red / blue glows (shared by D1 / D0 / B2).
class _HeroShell extends StatelessWidget {
  const _HeroShell({required this.child, this.amber = false});
  final Widget child;
  final bool amber;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
    child: DecoratedBox(
      decoration: const BoxDecoration(color: _heroBg),
      child: Stack(
        children: [
          Positioned(
            right: -90,
            top: -120,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    (amber ? _amber : const Color(0xFFDC2626)).withValues(alpha: amber ? 0.35 : 0.55),
                    (amber ? _amber : const Color(0xFFDC2626)).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(padding: const EdgeInsets.only(top: 6, bottom: 20), child: child),
          ),
        ],
      ),
    ),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final s = DriverStore.instance;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // Menu drawer removed — everything it held lives in Profile.
          const RedAntLogoTile(size: 40),
          const Spacer(),
          const _AvailabilityToggle(),
          const SizedBox(width: 10),
          _HeroButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Notifications',
            badge: s.unreadCount,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
          ),
          const SizedBox(width: 10),
          _Avatar(onTap: () => DriverShell.go(context, 4)),
        ],
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.icon, required this.tooltip, required this.onTap, this.badge = 0});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr(context, tooltip),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: _heroRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _heroStroke),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: Colors.white)),
          ),
        ),
        if (badge > 0)
          Positioned(
            left: 26,
            top: -6,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _heroBg, width: 2),
              ),
              child: Text('$badge', style: AppText.overline.copyWith(color: Colors.white, letterSpacing: 0, height: 1)),
            ),
          ),
      ],
    ),
  );
}

/// ONLINE / OFFLINE pill. Online → S1 end shift; offline → start shift.
class _AvailabilityToggle extends StatelessWidget {
  const _AvailabilityToggle();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final on = DriverStore.instance.online;
    return Semantics(
      toggled: on,
      button: true,
      child: Material(
        color: on ? Colors.white : _heroRaised,
        shape: StadiumBorder(side: on ? BorderSide.none : const BorderSide(color: _heroStroke)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () {
            if (on) {
              showEndShiftSheet(context);
            } else {
              HomeState.instance.startShift();
              showToast(context, 'You’re online — shift started', icon: Icons.power_settings_new_rounded);
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: on ? _green400 : _heroBg, shape: BoxShape.circle),
                  child: Icon(Icons.power_settings_new_rounded, size: 15, color: on ? Colors.white : _slate400),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 76),
                  child: Text(
                    tr(context, on ? 'ONLINE' : 'OFFLINE'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: on ? const Color(0xFF16A34A) : _slate400, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shift = DriverStore.instance.shift;
    final dot = switch (shift) {
      ShiftState.on => _green400,
      ShiftState.onBreak => _amber,
      ShiftState.off => _slate400,
    };
    return Tooltip(
      message: tr(context, 'Profile'),
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            DriverAvatar(
              size: 40,
              border: Border.all(color: _heroStroke, width: 2),
              textStyle: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
            Positioned(
              left: 29,
              top: 29,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                  border: Border.all(color: _heroBg, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Current shift card (D1 on / D0 off) ──────────────────────────
class _ShiftCard extends StatelessWidget {
  const _ShiftCard();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final s = DriverStore.instance;
    final on = s.shift != ShiftState.off;
    final last = HomeState.instance.lastShift;
    final worked = on ? s.shiftElapsed : (last?.worked ?? Duration.zero);
    final progress = worked.inSeconds / DriverStore.shiftLength.inSeconds;
    final caption = on
        ? trn(context, 'elapsed · {left} left', {'left': hm(s.shiftLeft)})
        : (last == null ? tr(context, 'not started yet') : trn(context, 'worked · ended {t}', {'t': clock(last.endedAt)}));
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: _heroRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _heroStroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    T(on ? 'CURRENT SHIFT' : 'TODAY’S SHIFT', style: AppText.overline.copyWith(color: _sky300)),
                    const SizedBox(height: 4),
                    Text(
                      Mock.shiftHours,
                      style: AppText.bodyLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: on ? _green900 : _heroStroke, borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: on ? _green400 : _slate400, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    T(
                      on ? 'ON SHIFT' : 'OFF SHIFT',
                      style: AppText.overline.copyWith(color: on ? _green400 : _slate400, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                hhmmss(worked),
                style: AppText.display.copyWith(color: Colors.white, fontSize: 36, letterSpacing: -1, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  caption,
                  style: AppText.label.copyWith(color: _slate400, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ProgressTrack(value: progress, color: on ? const Color(0xFFDC2626) : _slate400, track: _heroStroke),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroStat(value: '${s.tripsToday}', label: 'Trips'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroStat(value: on || last != null ? hm(worked) : s.onlineToday, label: 'Online'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroStat(value: '${s.acceptance}%', label: 'Acceptance'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroStat(value: s.rating.toStringAsFixed(1), label: 'Rating', star: true),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (on)
            Row(
              children: [
                Expanded(
                  child: _HeroAction(
                    icon: Icons.coffee_outlined,
                    label: 'Take a break',
                    fill: _heroStroke,
                    fg: Colors.white,
                    onTap: () => showTakeBreakSheet(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HeroAction(
                    icon: Icons.power_settings_new_rounded,
                    label: 'End shift',
                    border: const Color(0xFFF87171),
                    fg: const Color(0xFFFCA5A5),
                    onTap: () => showEndShiftSheet(context),
                  ),
                ),
              ],
            )
          else
            AppButton(
              label: 'Start shift',
              icon: Icons.power_settings_new_rounded,
              onPressed: () {
                HomeState.instance.startShift();
                showToast(context, 'You’re online — shift started', icon: Icons.power_settings_new_rounded);
              },
            ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label, this.star = false});
  final String value, label;
  final bool star;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(color: _heroBg, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (star) ...[const Icon(Icons.star_rounded, size: 13, color: _amber), const SizedBox(width: 3)],
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.bodyLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        T(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption.copyWith(color: _slate400, fontSize: 11),
        ),
      ],
    ),
  );
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.label, required this.fg, required this.onTap, this.fill, this.border});
  final IconData icon;
  final String label;
  final Color fg;
  final Color? fill, border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: fill ?? Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: border == null ? BorderSide.none : BorderSide(color: border!, width: 1.5),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: T(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.bodyStrong.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── Current job banner ────────────────────────────────────────────
class _CurrentJobBanner extends StatelessWidget {
  const _CurrentJobBanner({required this.job});
  final DeliveryJob job;

  @override
  Widget build(BuildContext context) {
    final status = switch (job.status) {
      JobStatus.toStore => trn(context, 'Heading to {place}', {'place': job.store}),
      JobStatus.atStore => trn(context, 'At {place} · pick up the order', {'place': job.store}),
      JobStatus.delivering => trn(context, 'Delivering to {place}', {'place': job.dropoff}),
      JobStatus.arrived => trn(context, 'Arrived at {place}', {'place': job.dropoff}),
      JobStatus.delivered => tr(context, 'Delivered · tap to finish'),
      _ => '',
    };
    return AppCard(
      radius: 20,
      borderColor: AppColors.actionPrimary,
      borderWidth: 1.5,
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ActiveJobScreen())),
      child: Row(
        children: [
          IconTile(Icons.delivery_dining_outlined, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: T('Current job', style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    Text(job.id, style: mono(12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(status, style: AppText.caption.copyWith(fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

// ── Today's earnings ──────────────────────────────────────────────
class _EarningsCard extends StatelessWidget {
  const _EarningsCard();

  /// Mock earnings for the six days before today (Thu … Tue) and last Wednesday.
  static const _past = [41.20, 52.60, 61.80, 48.30, 37.10, 44.90];
  static const _lastWednesday = 34.40;
  static const _days = ['Thu', 'Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed'];

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final s = DriverStore.instance;
    final today = s.earningsToday;
    final values = [..._past, today];
    final maxV = values.reduce(math.max);
    final pct = ((today - _lastWednesday) / _lastWednesday * 100).round();
    final up = pct >= 0;
    final en = tr(context, 'Mon') == 'Mon';
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    T('Today’s earnings', style: AppText.label.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(money(today), style: AppText.display.copyWith(letterSpacing: -0.8)),
                        Container(
                          padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
                          decoration: BoxDecoration(color: up ? AppColors.successBg : AppColors.dangerBg, borderRadius: BorderRadius.circular(999)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                up ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 14,
                                color: up ? AppColors.success : AppColors.danger,
                              ),
                              Text('${pct.abs()}%', style: AppText.overline.copyWith(color: up ? AppColors.success : AppColors.danger, letterSpacing: 0)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trn(context, '≈ {khr} · vs last Wednesday', {'khr': khr(today)}),
                      style: AppText.caption.copyWith(color: AppColors.textDisabled, fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const WalletScreen())),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      T('Wallet', style: AppText.label.copyWith(color: AppColors.textLink)),
                      Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textLink),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 118,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, v) in values.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (i == values.length - 1) ...[
                          FittedBox(
                            child: Text('\$${v.toStringAsFixed(1)}', style: AppText.overline.copyWith(color: AppColors.textLink, letterSpacing: 0)),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Container(
                          height: math.max(6, 64 * v / maxV),
                          decoration: BoxDecoration(
                            color: i == values.length - 1 ? AppColors.actionPrimary : AppColors.borderDefault,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          en ? _days[i][0] : tr(context, '${_days[i]} (initial)'),
                          maxLines: 1,
                          style: AppText.caption.copyWith(
                            fontSize: 11,
                            color: i == values.length - 1 ? AppColors.textPrimary : AppColors.textDisabled,
                            fontWeight: i == values.length - 1 ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.borderDefault),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Breakdown(label: 'Delivery fees', value: money(s.deliveryFeesToday)),
              ),
              Expanded(
                child: _Breakdown(label: 'Tips', value: money(s.tipsToday)),
              ),
              Expanded(
                child: _Breakdown(label: 'Bonus', value: money(s.bonusToday), color: AppColors.success),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.label, required this.value, this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      T(label, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 2),
      Text(
        value,
        style: AppText.bodyLarge.copyWith(color: color ?? AppColors.textPrimary, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

// ── Quick actions ─────────────────────────────────────────────────
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    void push(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    final items = <(IconData, String, Color, Color, VoidCallback)>[
      (Icons.account_balance_wallet_outlined, 'Wallet', AppColors.actionPrimary, AppColors.actionPrimarySubtle, () => push(const WalletScreen())),
      (Icons.local_fire_department_outlined, 'Hot zones', AppColors.warning, AppColors.warningBg, () => push(const HotZonesScreen())),
      (Icons.qr_code_scanner_rounded, 'Scan QR', AppColors.info, AppColors.infoBg, () => push(const ScanQrScreen())),
      (Icons.headset_mic_outlined, 'Support', AppColors.violet, AppColors.violetBg, () => showSupportSheet(context)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, a) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: AppCard(
              radius: 16,
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
              onTap: a.$5,
              child: Column(
                children: [
                  IconTile(a.$1, fg: a.$3, bg: a.$4, size: 44, iconSize: 22, radius: 14),
                  const SizedBox(height: 8),
                  T(
                    a.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Available order card (C/Order card) ──────────────────────────
class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.job});
  final DeliveryJob job;

  @override
  Widget build(BuildContext context) {
    final j = job;
    final hi = j.isNew;
    final store = DriverStore.instance;
    void open() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => NewOrderScreen(jobId: j.id)));
    final items = j.weight.isNotEmpty
        ? trn(context, '{n} bag · {w}', {'n': j.itemCount, 'w': j.weight})
        : (j.itemCount == 1 ? tr(context, '1 item') : trn(context, '{n} items', {'n': j.itemCount}));
    final card = AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderColor: hi ? AppColors.actionPrimary : null,
      borderWidth: hi ? 1.5 : 1,
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (hi) Pill('NEW', fg: Colors.white, bg: AppColors.actionPrimary),
                    Pill(j.kindLabel, fg: AppColors.textBody, bg: AppColors.bgMuted, uppercase: true),
                    if (j.bonusLabel.isNotEmpty) Pill(j.bonusLabel, fg: AppColors.warning, bg: AppColors.warningBg),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(j.fee), style: AppText.h2.copyWith(fontSize: 20, letterSpacing: -0.4)),
                  T('delivery fee', style: AppText.caption.copyWith(fontSize: 11, color: AppColors.textDisabled)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  children: [
                    IconTile(Icons.storefront_outlined, size: 24, iconSize: 14, radius: 8),
                    Container(width: 2, height: 22, color: AppColors.borderStrong),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(color: AppColors.bgEmphasis, shape: BoxShape.circle),
                      child: Icon(Icons.location_on_outlined, size: 13, color: AppColors.bgCanvas),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      j.store,
                      style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      j.readyIn == 'ready now'
                          ? trn(context, 'Pickup · {km} away', {'km': km(j.pickupKm)})
                          : trn(context, 'Pickup · {km} away · {ready}', {'km': km(j.pickupKm), 'ready': tr(context, j.readyIn)}),
                      style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      j.dropoff,
                      style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      trn(context, 'Drop-off · {km} · ETA {m} min', {'km': km(j.dropoffKm), 'm': j.etaMin}),
                      style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.borderDefault),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _Meta(icon: Icons.inventory_2_outlined, text: items),
              j.cash
                  ? _Meta(icon: Icons.payments_outlined, text: trn(context, 'Cash {x}', {'x': money(j.cashToCollect)}))
                  : _Meta(icon: Icons.account_balance_wallet_outlined, text: tr(context, 'Paid online')),
              if (j.deliverBy.isNotEmpty) _Meta(icon: Icons.schedule_rounded, text: trn(context, 'Deliver by {t}', {'t': j.deliverBy})),
            ],
          ),
          if (hi) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 112,
                  height: 48,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.borderDefault, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      store.reject(j.id, 'Declined from Home');
                      showToast(
                        context,
                        'Order declined',
                        icon: Icons.close_rounded,
                        action: 'Undo',
                        onAction: () {
                          j.status = JobStatus.offered;
                          store.touch();
                        },
                      );
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: T(
                        'Decline',
                        maxLines: 1,
                        style: AppText.bodyStrong.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: AppColors.actionPrimary,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        store.accept(j.id);
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ActiveJobScreen()));
                      },
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: T(
                                'Accept order',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Same ring as Available orders: empties as time runs out.
                            CountdownRing(seconds: j.acceptWithin, total: DriverStore.offerSeconds, size: 28, onRed: true),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
    if (!hi) return card;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x1FDC2626), blurRadius: 24, spreadRadius: -4, offset: Offset(0, 8))],
      ),
      child: card,
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.textSecondary),
      const SizedBox(width: 5),
      Text(text, style: AppText.caption.copyWith(color: AppColors.textBody)),
    ],
  );
}

// ═══ B2 · On break ════════════════════════════════════════════════
class _BreakView extends StatelessWidget {
  const _BreakView();

  @override
  Widget build(BuildContext context) {
    _Live.watch(context);
    final s = DriverStore.instance;
    final home = HomeState.instance;
    final total = s.breakMinutes * 60;
    final left = s.breakLeft.inSeconds;
    final endsAt = clock(s.breakEndsAt ?? DateTime.now());
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _HeroShell(
                amber: true,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: T('On break', style: AppText.h2.copyWith(color: Colors.white)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: _amberDeep, borderRadius: BorderRadius.circular(999)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(color: _amber, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 6),
                                T(
                                  'ON BREAK',
                                  style: AppText.overline.copyWith(color: _amber, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 236,
                      height: 236,
                      child: CustomPaint(
                        painter: _RingPainter(total == 0 ? 0 : left / total),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(color: _amberDeep, shape: BoxShape.circle),
                                child: const Icon(Icons.coffee_outlined, size: 20, color: _amber),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                mmss(left),
                                style: AppText.display.copyWith(
                                  color: Colors.white,
                                  fontSize: 52,
                                  letterSpacing: -1.5,
                                  height: 1.1,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              Text(
                                trn(context, 'left of {m} min', {'m': s.breakMinutes}),
                                style: AppText.label.copyWith(color: _slate400, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.schedule_rounded, size: 16, color: _slate400),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              trn(context, home.autoOnline ? 'Back online automatically at {t}' : 'Break ends at {t}', {'t': endsAt}),
                              style: AppText.label.copyWith(color: _slate400, fontWeight: FontWeight.w500),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconTile(Icons.info_outline_rounded, fg: AppColors.info, bg: AppColors.infoBg, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                T('New orders are paused', style: AppText.title),
                                const SizedBox(height: 2),
                                T(
                                  'You won’t get order requests during your break. Your acceptance rate isn’t affected.',
                                  style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _BreakStat(value: hhmm(s.shiftElapsed), label: 'Shift time'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BreakStat(value: trn(context, '{m} min', {'m': s.breakMinutes}), label: 'This break'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _BreakStat(value: trn(context, '{m} min', {'m': home.breakLeftToday}), label: 'Allowance left'),
                        ),
                      ],
                    ),
                    if (home.remindBeforeEnd) ...[
                      const SizedBox(height: 12),
                      NoteBox(icon: Icons.notifications_none_rounded, text: tr(context, 'We’ll remind you 2 minutes before your break ends.')),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          child: AppButton(
            label: 'End break & go online',
            onPressed: () {
              HomeState.instance.endBreakEarly();
              showToast(context, 'You’re back online', icon: Icons.power_settings_new_rounded);
            },
          ),
        ),
      ],
    );
  }
}

class _BreakStat extends StatelessWidget {
  const _BreakStat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.title.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        T(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
      ],
    ),
  );
}

/// Amber countdown ring: [fraction] of the break still left.
class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 26.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = _heroRaised
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final sweep = math.pi * 2 * fraction.clamp(0.0, 1.0);
    // Remaining time runs clockwise from 12 o'clock, shrinking as time passes.
    canvas.drawArc(
      rect,
      -math.pi / 2 + (math.pi * 2 - sweep),
      sweep,
      false,
      Paint()
        ..color = _amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}
