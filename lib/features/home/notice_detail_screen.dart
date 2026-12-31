import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../earnings/payout_history_screen.dart';
import '../orders/new_order_screen.dart';
import '../profile/documents_screen.dart';
import '../shell/driver_shell.dart';
import 'home_state.dart';
import 'home_widgets.dart';

/// Marks [n] read and opens its detail (D2d) — or the screen it points to.
void openNotice(BuildContext context, DriverNotice n) {
  DriverStore.instance.markRead(n.id);
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => noticeScreen(n)));
}

/// The detail screen for [n] (also shown in the Inbox detail pane on tablets).
Widget noticeScreen(DriverNotice n) {
  final s = DriverStore.instance;
  return switch (n.id) {
    'n1' when s.offers.isNotEmpty => NewOrderScreen(jobId: s.offers.first.id),
    'n2' => _BonusDetail(n),
    'n3' => _LicenceDetail(n),
    'n4' => _RainDetail(n),
    'n5' => _RatingDetail(n),
    'n6' => const PayoutHistoryScreen(),
    _ => _GenericDetail(n),
  };
}

/// Notices that open a full flow (new order offer) — always pushed, never
/// shown inside the Inbox detail pane.
bool noticeOpensFlow(DriverNotice n) => n.id == 'n1' && DriverStore.instance.offers.isNotEmpty;

/// "Today · 10:01" / "Yesterday · 14:10" from the mock relative time ("15m", "1d").
String noticeWhen(BuildContext context, DriverNotice n) {
  final m = RegExp(r'^(\d+)([mhd])$').firstMatch(n.time);
  var ago = Duration.zero;
  if (m != null) {
    final v = int.parse(m.group(1)!);
    ago = switch (m.group(2)) { 'm' => Duration(minutes: v), 'h' => Duration(hours: v), _ => Duration(days: v) };
  }
  final t = DateTime.now().subtract(ago);
  final now = DateTime.now();
  final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
  return trn(context, sameDay ? 'Today · {t}' : 'Yesterday · {t}', {'t': clock(t)});
}

/// Shared D2d layout: hero card (icon, kind pill, title, time) + content + CTA.
class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({required this.notice, required this.children, required this.cta, this.meta, this.heroExtra});
  final DriverNotice notice;
  final List<Widget> children;
  final Widget cta;
  final String? meta;
  final Widget? heroExtra;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = noticeColors(notice.kind);
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Notification'),
      body: Column(children: [
        Expanded(
          child: LoadingGate(
            id: 'notice:${notice.id}',
            skeleton: const NoticeDetailSkeleton(),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
            AppCard(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(children: [
                IconTile(notice.icon, fg: fg, bg: bg, size: 64, iconSize: 28, radius: 18),
                const SizedBox(height: 12),
                Pill.neutral(noticeKindLabel(notice.kind)),
                const SizedBox(height: 8),
                Text(tr(context, notice.title), style: AppText.h2, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(meta ?? noticeWhen(context, notice), style: AppText.body.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
                if (heroExtra != null) ...[const SizedBox(height: 10), heroExtra!],
              ]),
            ),
            const SizedBox(height: 14),
            ...children,
          ]),
          ),
        ),
        // Sticky CTA band: hairline on top so the scrolling content ends
        // cleanly above it, 16 dp breathing room, SafeArea at the bottom
        // (the tablet Inbox pane adds ~96 dp for the floating tab bar).
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.bgMuted,
            border: Border(top: BorderSide(color: AppColors.borderDefault)),
          ),
          child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), child: cta)),
        ),
      ]),
    );
  }
}

// ── Bonus unlocked ────────────────────────────────────────────────
class _BonusDetail extends StatelessWidget {
  const _BonusDetail(this.n);
  final DriverNotice n;

  @override
  Widget build(BuildContext context) => _DetailScaffold(
        notice: n,
        cta: AppButton(label: 'View today’s earnings', onPressed: () => DriverShell.go(context, 2)),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: T('Morning streak', style: AppText.title)),
                Text(trn(context, '{x} / {y} trips', {'x': 6, 'y': 5}), style: AppText.bodyStrong.copyWith(color: AppColors.success, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 10),
              ProgressTrack(value: 1, color: AppColors.success, track: AppColors.borderDefault),
              const SizedBox(height: 10),
              T('You finished 5 trips before 11:00 — your 6th came in at 10:01.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
            ]),
          ),
          const SizedBox(height: 14),
          InfoTable(rows: [
            const InfoRow('Goal', '5 trips before 11:00', translateValue: true),
            const InfoRow('Completed', '6 trips', translateValue: true),
            InfoRow('Bonus', '+${money(2)}', color: AppColors.success),
            const InfoRow('Added to', 'Today’s earnings', translateValue: true),
          ]),
          const SizedBox(height: 18),
          const OverlineLabel('NEXT BONUS'),
          AppCard(
            child: Row(children: [
              IconTile(Icons.local_fire_department_outlined, fg: AppColors.warning, bg: AppColors.warningBg, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(trn(context, 'Lunch rush · +{x}', {'x': money(1.5)}), style: AppText.title),
                  T('Finish 4 trips between 11:30 and 14:00', style: AppText.caption),
                ]),
              ),
            ]),
          ),
        ],
      );
}

// ── Licence expires ───────────────────────────────────────────────
class _LicenceDetail extends StatelessWidget {
  const _LicenceDetail(this.n);
  final DriverNotice n;

  @override
  Widget build(BuildContext context) {
    final doc = Mock.documents().first;
    const steps = [
      'Renew your licence at the Department of Public Works and Transport.',
      'Take a clear photo of the front and back.',
      'Upload it here — we review within 24 hours.',
    ];
    return _DetailScaffold(
      notice: n,
      cta: AppButton(
        label: 'Upload renewed licence',
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DocumentsScreen())),
      ),
      children: [
        InfoTable(rows: [
          InfoRow('Document', doc.name, translateValue: true),
          InfoRow('Licence no.', doc.number),
          InfoRow('Expires', doc.expires, color: AppColors.danger),
          InfoRow('Status', 'Action needed', color: AppColors.warning, translateValue: true),
        ]),
        const SizedBox(height: 14),
        NoteBox(icon: Icons.warning_amber_rounded, tone: NoteTone.danger, text: tr(context, 'If your licence expires, you can’t go online until the new one is approved.')),
        const SizedBox(height: 18),
        const OverlineLabel('HOW TO RENEW'),
        AppCard(
          child: Column(children: [
            for (final (i, step) in steps.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.bgEmphasis, shape: BoxShape.circle),
                    child: Text('${i + 1}', style: AppText.caption.copyWith(color: AppColors.bgCanvas, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  // Wraps freely (no maxLines), 1.45 line height for multi-line steps.
                  Expanded(child: T(step, style: AppText.body.copyWith(color: AppColors.textPrimary, fontSize: 15, height: 1.45))),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

// ── Dispatch rain ─────────────────────────────────────────────────
class _RainDetail extends StatelessWidget {
  const _RainDetail(this.n);
  final DriverNotice n;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final live = now.hour >= DriverStore.rainFrom && now.hour < DriverStore.rainTo;
    const tips = [
      (Icons.warning_amber_rounded, 'Slow down — roads get slippery fast.'),
      (Icons.inventory_2_outlined, 'Keep orders in a waterproof delivery bag.'),
      (Icons.alt_route_rounded, 'Pause and reroute if a street is flooded.'),
    ];
    return _DetailScaffold(
      notice: n,
      meta: '${noticeWhen(context, n)} · ${tr(context, 'Red Ant Dispatch')}',
      heroExtra: live
          ? Pill.success('Rain bonus is on now')
          : Pill.neutral(now.hour < DriverStore.rainFrom ? 'Starts at 14:00' : 'Ended at 19:00'),
      // While the bonus runs, the main action takes you to orders; "Got it"
      // just closes the notification (back to Home or the notifications list).
      cta: live
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              AppButton(
                label: 'Find orders',
                subLabel: trn(context, '+{v} rain bonus on each trip', {'v': money(DriverStore.rainBonus)}),
                icon: Icons.search_rounded,
                onPressed: () => DriverShell.go(context, 1),
              ),
              const SizedBox(height: 10),
              AppButton(label: 'Got it', type: ButtonType.ghost, onPressed: () => DetailPane.close(context)),
            ])
          : AppButton(label: 'Got it', onPressed: () => DetailPane.close(context)),
      children: [
        AppCard(
          child: T(
            'Heavy rain is forecast across Phnom Penh this afternoon. Every trip you complete between 14:00 and 19:00 earns an extra \$0.30 rain bonus. Ride safe.',
            style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary, height: 1.5),
          ),
        ),
        const SizedBox(height: 14),
        InfoTable(rows: [
          const InfoRow('Window', '14:00 – 19:00 today', translateValue: true),
          InfoRow('Rain bonus', '+\$0.30 per trip', color: AppColors.success, translateValue: true),
          const InfoRow('Zones', 'All Phnom Penh zones', translateValue: true),
        ]),
        const SizedBox(height: 18),
        const OverlineLabel('STAY SAFE'),
        AppCard(
          child: Column(children: [
            for (final (i, t) in tips.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                child: Row(children: [
                  IconTile(t.$1, fg: AppColors.textPrimary, bg: AppColors.bgMuted, size: 30, radius: 8),
                  const SizedBox(width: 12),
                  Expanded(child: T(t.$2, style: AppText.body.copyWith(color: AppColors.textPrimary))),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

// ── 5-star rating ─────────────────────────────────────────────────
class _RatingDetail extends StatelessWidget {
  const _RatingDetail(this.n);
  final DriverNotice n;

  @override
  Widget build(BuildContext context) => _DetailScaffold(
        notice: n,
        heroExtra: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 5; i++) Icon(Icons.star_rounded, size: 26, color: AppColors.star),
        ]),
        cta: AppButton(label: 'View order RA-48177', type: ButtonType.ghost, onPressed: () => DriverShell.go(context, 1)),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('“Fast and friendly, food still hot!”', style: AppText.h3),
              const SizedBox(height: 6),
              Text('— Dara · ${tr(context, 'Order')} RA-48177 · Brown Coffee → BKK1', style: AppText.caption),
              const SizedBox(height: 10),
              const Wrap(spacing: 8, runSpacing: 8, children: [
                Pill.success('On time'),
                Pill.success('Friendly'),
                Pill.success('Careful with food'),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: DriverStore.instance,
            builder: (context, _) => InfoTable(rows: [
              InfoRow('Your rating', '★ ${DriverStore.instance.rating.toStringAsFixed(1)}'),
              const InfoRow('Based on', 'Last 100 trips', translateValue: true),
              InfoRow('5-star trips this week', '15 of 18', color: AppColors.success, translateValue: true),
            ]),
          ),
        ],
      );
}

// ── Any other notice ──────────────────────────────────────────────
class _GenericDetail extends StatelessWidget {
  const _GenericDetail(this.n);
  final DriverNotice n;

  @override
  Widget build(BuildContext context) => _DetailScaffold(
        notice: n,
        cta: AppButton(label: 'Got it', onPressed: () => DetailPane.close(context)),
        children: [AppCard(child: Text(tr(context, n.body), style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary)))],
      );
}
