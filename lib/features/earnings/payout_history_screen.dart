import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import 'earnings_data.dart';
import 'earnings_widgets.dart';
import 'payout_receipt_screen.dart';
import '../profile/help_center_screens.dart';

/// Round status icon for a payout row (check / bolt / wallet).
class PayoutIcon extends StatelessWidget {
  const PayoutIcon(this.kind, {super.key, this.size = 40});
  final PayoutKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (IconData i, Color fg, Color bg) = switch (kind) {
      PayoutKind.weekly => (Icons.check_rounded, AppColors.success, AppColors.successBg),
      PayoutKind.cashOut => (Icons.bolt_rounded, AppColors.info, AppColors.infoBg),
      PayoutKind.settled => (Icons.account_balance_wallet_outlined, AppColors.warning, AppColors.warningBg),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(i, size: size * 0.5, color: fg),
    );
  }
}

/// "14–20 Sep · 52 deliveries" / "Instant cash-out · ABA ••• 4821" / "Cash settled · KHQR".
String payoutSub(BuildContext context, PayoutEntry e) => switch (e.kind) {
  PayoutKind.weekly => trn(context, '{period} · {n} deliveries', {'period': e.period, 'n': e.deliveries}),
  PayoutKind.cashOut => trn(context, 'Instant cash-out · {account}', {'account': e.method.replaceAll(' Bank', '')}),
  PayoutKind.settled => trn(context, 'Cash settled · {method}', {'method': e.paidWith.split(' · ').first}),
};

/// E14 · Payout history (All / Weekly / Cash-outs / Cash settled).
class PayoutHistoryScreen extends StatefulWidget {
  const PayoutHistoryScreen({super.key});

  @override
  State<PayoutHistoryScreen> createState() => _PayoutHistoryScreenState();
}

class _PayoutHistoryScreenState extends State<PayoutHistoryScreen> {
  int _tab = 0;

  static const _kinds = <PayoutKind?>[null, PayoutKind.weekly, PayoutKind.cashOut, PayoutKind.settled];
  static const _titles = ['Paid out in 2026', 'Weekly payouts 2026', 'Instant cash-outs 2026', 'Cash settled 2026'];

  String _count(BuildContext context, int n) => switch (_tab) {
    2 => n == 1 ? tr(context, '1 cash-out') : trn(context, '{n} cash-outs', {'n': n}),
    3 => n == 1 ? tr(context, '1 settlement') : trn(context, '{n} settlements', {'n': n}),
    _ => n == 1 ? tr(context, '1 payout') : trn(context, '{n} payouts', {'n': n}),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: const AppTopBar('Payout history'),
      body: LoadingGate(
        id: 'payout-history',
        skeleton: const ListSkeleton(tabs: 4, rows: 6),
        child: ListenableBuilder(
        listenable: EarningsState.instance,
        builder: (context, _) {
          final kind = _kinds[_tab];
          final list = EarningsState.instance.payouts.where((e) => kind == null || e.kind == kind).toList();
          final (total, count) = EarningsState.instance.totalsFor(kind);
          final groups = <String, List<PayoutEntry>>{};
          for (final e in list) {
            groups.putIfAbsent(e.group, () => []).add(e);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(color: HC.bg, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(context, _titles[_tab]).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.overline.copyWith(color: HC.sky, letterSpacing: 0.6),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(money(kind == PayoutKind.settled ? -total : total), style: AppText.h1.copyWith(color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                      Text(_count(context, count), style: AppText.body.copyWith(color: HC.soft)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilterChips(
                labels: const ['All', 'Weekly', 'Cash-outs', 'Cash settled'],
                selected: _tab,
                dark: true,
                onSelected: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 6),
              if (list.isEmpty) const EmptyState(icon: Icons.receipt_long_outlined, title: 'Nothing here yet'),
              for (final g in groups.entries)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Overline(_groupLabel(context, g.key)),
                      AppCard(
                        padding: EdgeInsets.zero,
                        radius: 16,
                        child: Column(
                          children: [
                            for (final (i, e) in g.value.indexed) ...[if (i > 0) Divider(height: 1, color: AppColors.borderDefault), _Row(e)],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      ),
    );
  }

  /// "SEPTEMBER 2026" → translated month + year.
  String _groupLabel(BuildContext context, String g) {
    final p = g.split(' ');
    final month = p.first[0] + p.first.substring(1).toLowerCase();
    return '${tr(context, month)} ${p.last}';
  }
}

class _Row extends StatelessWidget {
  const _Row(this.e);
  final PayoutEntry e;

  @override
  Widget build(BuildContext context) {
    final (String status, Color c) = switch (e.kind) {
      PayoutKind.weekly => ('Paid', AppColors.success),
      PayoutKind.cashOut => ('Instant', AppColors.info),
      PayoutKind.settled => ('Settled', AppColors.warning),
    };
    return InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutDetailScreen(entry: e))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            PayoutIcon(e.kind),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.date, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                  Text(payoutSub(context, e), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  money(e.signed),
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800, color: e.kind == PayoutKind.settled ? AppColors.textSecondary : null),
                ),
                T(
                  status,
                  style: AppText.caption.copyWith(color: c, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── E17 · Payout detail ────────────────────────────────────────────────────
class PayoutDetailScreen extends StatelessWidget {
  const PayoutDetailScreen({super.key, required this.entry});
  final PayoutEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (String title, String pill, Color pFg, Color pBg, String caption) = switch (e.kind) {
      PayoutKind.weekly => (
        'Weekly payout',
        'PAID',
        AppColors.success,
        AppColors.successBg,
        trn(context, 'Sent to {account} · {date}, {time}', {'account': e.method, 'date': e.date, 'time': e.time}),
      ),
      PayoutKind.cashOut => (
        'Instant cash-out',
        'INSTANT · PAID',
        AppColors.infoText,
        AppColors.infoBg,
        trn(context, 'Sent to {account} · {date}, {time}', {'account': e.method, 'date': e.date, 'time': e.time}),
      ),
      PayoutKind.settled => (
        'Cash settlement',
        'SETTLED',
        AppColors.warning,
        AppColors.warningBg,
        trn(context, 'Returned via {method} · {date}, {time}', {'method': e.paidWith.split(' · ').first, 'date': e.date, 'time': e.time}),
      ),
    };
    final rows = switch (e.kind) {
      PayoutKind.weekly => [
        KV('Period', e.period),
        KV('Deliveries', '${e.deliveries}'),
        KV('Delivery fees', money(e.fees)),
        KV('Tips', money(e.tips)),
        KV('Bonuses', money(e.bonuses), color: AppColors.success),
        KV('Cash collected', money(e.cash)),
        KV('Net paid', money(e.amount), bold: true),
      ],
      PayoutKind.cashOut => [
        KV('Requested', '${e.date}, ${e.requested}'),
        KV('Arrived', '${e.date}, ${e.time}'),
        KV('Amount', money(e.amount)),
        KV('Instant fee', money(-e.fee), color: AppColors.danger),
        KV('Received', money(e.amount - e.fee), bold: true),
      ],
      PayoutKind.settled => [
        KV('Cash orders', '${e.orders}'),
        KV(trn(context, 'Collected {period}', {'period': e.period}), money(e.amount), labelRaw: true),
        KV('Paid with', e.paidWith),
        KV('Cash balance after', money(0), color: AppColors.success),
      ],
    };
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: AppTopBar(title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
            child: Column(
              children: [
                PayoutIcon(e.kind, size: 48),
                const SizedBox(height: 10),
                Text(money(e.signed), style: AppText.display.copyWith(color: e.kind == PayoutKind.settled ? AppColors.textSecondary : null)),
                const SizedBox(height: 6),
                Pill(pill, fg: pFg, bg: pBg),
                const SizedBox(height: 8),
                Text(caption, textAlign: TextAlign.center, style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(height: 14),
          KVCard(rows),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                T('Reference', style: AppText.caption.copyWith(fontSize: 13)),
                const Spacer(),
                Text(
                  e.ref,
                  style: mono(13, color: AppColors.textPrimary, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: 'Download receipt (PDF)',
            type: ButtonType.secondary,
            icon: Icons.receipt_long_outlined,
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutReceiptScreen(entry: e))),
          ),
          LinkText('Something wrong with this payout? Contact support', onTap: () => openSupportChat(context, topic: 'Payouts & cash')),
        ],
      ),
    );
  }
}
