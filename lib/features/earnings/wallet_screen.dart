import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import 'earnings_data.dart';
import 'earnings_sheets.dart';
import 'earnings_widgets.dart';
import 'statement_screen.dart';
import 'payout_receipt_screen.dart';
import 'payout_history_screen.dart';
import 'settle_cash_screens.dart';
import 'wallet_flows.dart';

/// E5 · Payouts & payments (wallet).
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Payouts & payments'),
      body: LoadingGate(
        id: 'wallet',
        skeleton: const ListSkeleton(summary: true, rows: 3),
        child: ListenableBuilder(
        listenable: earningsListenable,
        builder: (context, _) {
          final st = EarningsState.instance;
          final weekly = st.payouts.where((e) => e.kind == PayoutKind.weekly).take(3).toList();
          final methods = <Widget>[
              const _WalletHero(),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardTitle('Payout methods', action: '+ Add', onAction: () => Navigator.push(context, flowRoute<void>(const AddPayoutMethodScreen()))),
                    const SizedBox(height: 6),
                    for (final (i, m) in st.methods.indexed) _MethodRow(m, isDefault: i == st.defaultMethod, onSetDefault: () => st.setDefault(i)),
                  ],
                ),
              ),
          ];
          final history = <Widget>[
              AppCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardTitle(
                      'Payout history',
                      action: 'See all',
                      onAction: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PayoutHistoryScreen())),
                    ),
                    const SizedBox(height: 4),
                    for (final e in weekly) _HistoryRow(e),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                radius: 14,
                padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const StatementScreen())),
                child: Row(
                  children: [
                    Icon(Icons.description_outlined, size: 20, color: AppColors.textPrimary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: T('Download monthly statement (PDF)', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              InfoAlert(
                tr(context, 'Payouts run every Tuesday. Cash you collect is deducted from that week’s payout, or you can settle it at the Toul Kork hub.'),
              ),
          ];
          // Phone: one column. Tablet (≥ 600 dp): balance + payout methods
          // left | history, statement, info right. Bottom: 32 + safe area.
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: isTablet(context)
                ? [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: methods)),
                      const SizedBox(width: 16),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: history)),
                    ]),
                  ]
                : [...methods, const SizedBox(height: 14), ...history],
          );
        },
      ),
      ),
    );
  }
}

class _WalletHero extends StatelessWidget {
  const _WalletHero();

  @override
  Widget build(BuildContext context) {
    final s = DriverStore.instance;
    final next = nextPayout;
    return DarkCard(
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
                    Text(
                      trn(context, 'NEXT PAYOUT · {date}', {'date': nextPayoutDate.toUpperCase()}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.overline.copyWith(color: HC.sky, letterSpacing: 0.8),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(money(next), style: AppText.display.copyWith(fontSize: 34, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: HC.raised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: HC.stroke),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.account_balance_outlined, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      s.payoutAccount,
                      style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _heroLine(trn(context, 'Earnings this week ({range})', {'range': '21–23 Sep'}), money(s.walletBalance), Colors.white),
          const SizedBox(height: 10),
          _heroLine(tr(context, 'Cash collected from customers'), money(-s.cashHeld), HC.redSoft),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cash out now',
                  icon: Icons.bolt_rounded,
                  size: ButtonSize.medium,
                  onPressed: next > instantFee ? () => showCashOutSheet(context) : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroButton(
                  label: 'Settle cash',
                  icon: Icons.payments_outlined,
                  onTap: s.cashHeld > 0 ? () => Navigator.push(context, flowRoute<void>(const SettleCashScreen())) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(trn(context, 'Instant cash-out fee {fee} · arrives in minutes', {'fee': money(instantFee)}), style: AppText.caption.copyWith(color: HC.muted)),
        ],
      ),
    );
  }

  Widget _heroLine(String l, String v, Color c) => Row(
    children: [
      Expanded(
        child: Text(
          l,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.body.copyWith(color: HC.muted),
        ),
      ),
      Text(
        v,
        style: AppText.bodyStrong.copyWith(color: c, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.label, required this.icon, this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: onTap == null ? HC.raised : HC.stroke,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: onTap == null ? HC.muted : Colors.white),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                tr(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.button.copyWith(fontSize: 15, color: onTap == null ? HC.muted : Colors.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _MethodRow extends StatelessWidget {
  const _MethodRow(this.m, {required this.isDefault, required this.onSetDefault});
  final PayoutMethod m;
  final bool isDefault;
  final VoidCallback onSetDefault;

  @override
  Widget build(BuildContext context) {
    final Widget icon = switch (m.bank.code) {
      'ABA' => IconTile(Icons.account_balance_outlined, fg: AppColors.info, bg: AppColors.infoBg, size: 40),
      'W' => IconTile(Icons.account_balance_wallet_outlined, fg: AppColors.warning, bg: AppColors.warningBg, size: 40),
      _ => BankLogo(m.bank),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: AppText.title),
                Text(m.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isDefault)
            Pill.success('DEFAULT', icon: Icons.check_rounded)
          else
            TextButton(
              onPressed: () {
                onSetDefault();
                showToast(context, trn(context, '{bank} is now your default', {'bank': m.name}));
              },
              child: T('Set default', style: AppText.label.copyWith(color: AppColors.textSecondary)),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.e);
  final PayoutEntry e;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutDetailScreen(entry: e))),
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          PayoutIcon(e.kind, size: 36),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(money(e.amount), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              T(
                'Paid',
                style: AppText.caption.copyWith(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          IconButton(
            tooltip: tr(context, 'Download receipt (PDF)'),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutReceiptScreen(entry: e))),
            icon: Icon(Icons.download_rounded, size: 18, color: AppColors.textSecondary),
          ),
        ],
      ),
    ),
  );
}
