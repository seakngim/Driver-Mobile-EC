import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../earnings/earnings_screen.dart';
import '../home/home_screen.dart';
import '../home/inbox_screen.dart';
import '../orders/orders_screen.dart';
import '../profile/profile_screen.dart';

/// Main app after sign-in: 5 tabs with the floating Driver tab bar
/// (Figma C/Tab bar (Driver) · Home / Orders / Earnings / Inbox / Profile).
class DriverShell extends StatefulWidget {
  const DriverShell({super.key, this.initialTab = 0});
  final int initialTab;

  static _DriverShellState? _current;

  /// True while the tabs are on screen (after sign-in).
  static bool get isActive => _current != null;

  /// Switch tab from anywhere — also from pushed screens: closes any pushed
  /// routes, then selects [tab].
  static void go(BuildContext context, int tab) {
    final s = _current;
    if (s == null) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => DriverShell(initialTab: tab)),
        (_) => false,
      );
      return;
    }
    Navigator.of(s.context, rootNavigator: true).popUntil((r) => r.isFirst);
    s._select(tab);
  }

  /// Go to Home, then run [action] there (e.g. the shift buttons from the
  /// Language preview) with Home's context, once the pushed screens are gone.
  static void goHomeThen(BuildContext context, void Function(BuildContext home) action) {
    go(context, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = _current;
      if (s != null && s.mounted) action(s.context);
    });
  }

  /// Back arrow on non-Home tabs: pop if pushed, else go to Home.
  static void backToHome(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      go(context, 0);
    }
  }

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  late int _tab = widget.initialTab;

  /// Tabs are built the first time they're opened (then kept alive), so each
  /// shows its skeleton loading on first visit, not hidden in the background.
  late final _visited = <int>{widget.initialTab};

  @override
  void initState() {
    super.initState();
    DriverShell._current = this;
    DriverStore.instance.missedOffer.addListener(_onMissed);
  }

  @override
  void dispose() {
    DriverStore.instance.missedOffer.removeListener(_onMissed);
    if (DriverShell._current == this) DriverShell._current = null;
    super.dispose();
  }

  /// A new order request ran out on Home / a tab (O1 shows its own toast).
  void _onMissed() {
    if (DriverStore.instance.missedOffer.value == null || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      showToast(context, 'Order missed · it went to another driver', icon: Icons.timer_off_outlined);
    }
  }

  void _select(int i) => setState(() {
        _tab = i;
        _visited.add(i);
      });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tab != 0) _select(0);
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppColors.bgMuted,
        body: IndexedStack(
          index: _tab,
          children: [
            for (final (i, w) in const [HomeScreen(), OrdersScreen(), EarningsScreen(), InboxScreen(), ProfileScreen()].indexed)
              TickerMode(enabled: i == _tab, child: _visited.contains(i) ? w : const SizedBox.shrink()),
          ],
        ),
        bottomNavigationBar: DriverTabBar(current: _tab, onTap: _select),
      ),
    );
  }
}

/// Floating pill tab bar, active tab = red icon pill + bold red label.
class DriverTabBar extends StatelessWidget {
  const DriverTabBar({super.key, required this.current, required this.onTap});
  final int current;
  final ValueChanged<int> onTap;

  static const _tabs = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.assignment_outlined, Icons.assignment_rounded, 'Orders'),
    (Icons.bar_chart_rounded, Icons.bar_chart_rounded, 'Earnings'),
    (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Inbox'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    // Even 14 px gap on the sides and below the bar (plus the home-indicator
    // inset on phones); inner padding 8 top / 10 bottom so the labels don't
    // sit on the rounded edge.
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      // Floating pill stays phone-sized (≤ 520 dp) and centred on tablets.
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            borderRadius: BorderRadius.circular(32),
            border: AppColors.dark ? Border.all(color: AppColors.borderDefault) : null,
            boxShadow: const [BoxShadow(color: Color(0x240F1729), blurRadius: 30, spreadRadius: -6, offset: Offset(0, 10))],
          ),
          child: ListenableBuilder(
            listenable: DriverStore.instance,
            builder: (context, _) {
              final unread = DriverStore.instance.unreadCount;
              return Row(children: [
                for (final (i, t) in _tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == current,
                      button: true,
                      label: tr(context, t.$3),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onTap(i),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Stack(clipBehavior: Clip.none, children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 56,
                              height: 32,
                              decoration: BoxDecoration(
                                color: i == current ? AppColors.tabActive : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(i == current ? t.$2 : t.$1, size: 22, color: i == current ? AppColors.actionPrimary : AppColors.textSecondary),
                            ),
                            if (i == 3 && unread > 0)
                              Positioned(
                                right: 6,
                                top: -4,
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 18),
                                  height: 18,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.actionPrimary,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(color: AppColors.bgCanvas, width: 2),
                                  ),
                                  child: Text(unread > 99 ? '99+' : '$unread', maxLines: 1, style: AppText.overline.copyWith(color: Colors.white, letterSpacing: 0, height: 1)),
                                ),
                              ),
                          ]),
                          const SizedBox(height: 4),
                          Text(
                            tr(context, t.$3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              fontSize: 11,
                              height: 1.25,
                              fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                              color: i == current ? AppColors.textLink : AppColors.textSecondary,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ),
        ),
      ),
    );
  }
}
