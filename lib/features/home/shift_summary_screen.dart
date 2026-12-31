import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../earnings/wallet_screen.dart';
import '../shell/driver_shell.dart';
import 'home_state.dart';
import 'home_widgets.dart';

/// S2 · Shift summary — pushed after S1 "End shift". "Done" returns to Home
/// (D0 off-shift state).
class ShiftSummaryScreen extends StatelessWidget {
  const ShiftSummaryScreen({super.key, required this.summary});
  final ShiftSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Shift summary'),
      body: ListenableBuilder(
        listenable: DriverStore.instance,
        builder: (context, _) {
          final cash = DriverStore.instance.cashHeld;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
            AppCard(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              child: Column(children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, size: 36, color: AppColors.success),
                ),
                const SizedBox(height: 12),
                T('Shift ended', style: AppText.h2, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  '${tr(context, Mock.today)} · ${clock(s.startedAt)} – ${clock(s.endedAt)} · ${hm(s.worked)}',
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Text(money(s.total), style: AppText.display.copyWith(fontSize: 40, letterSpacing: -1)),
                const SizedBox(height: 2),
                Text(trn(context, 'earned this shift · ≈ {khr}', {'khr': khr(s.total)}), style: AppText.caption, textAlign: TextAlign.center),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _Stat(icon: Icons.inventory_2_outlined, value: '${s.trips}', label: 'Trips')),
              const SizedBox(width: 10),
              Expanded(child: _Stat(icon: Icons.schedule_rounded, value: hm(s.worked), label: 'Time online')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _Stat(icon: Icons.route_outlined, value: km(s.distanceKm), label: 'Distance')),
              const SizedBox(width: 10),
              Expanded(child: _Stat(icon: Icons.check_circle_outline_rounded, value: '${s.acceptance}%', label: 'Acceptance')),
            ]),
            const SizedBox(height: 18),
            const OverlineLabel('EARNINGS'),
            InfoTable(rows: [
              InfoRow('Delivery fees', money(s.fees)),
              InfoRow('Tips', money(s.tips)),
              InfoRow('Bonus · 5 trips before 11:00', '+${money(s.bonus)}', color: AppColors.success),
              InfoRow('Total', money(s.total)),
            ]),
            const SizedBox(height: 10),
            T('Paid with your weekly payout on Tue 29 Sep.', style: AppText.caption),
            const SizedBox(height: 14),
            if (cash > 0) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(18)),
                child: Row(children: [
                  IconTile(Icons.account_balance_wallet_outlined, fg: AppColors.warning, bg: AppColors.bgCanvas, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(trn(context, '{cash} cash to settle', {'cash': money(cash)}), style: AppText.title),
                      Text(trn(context, 'From {n} cash orders · settle within 24 hours', {'n': s.cashOrders}), style: AppText.caption.copyWith(color: AppColors.textBody)),
                    ]),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const WalletScreen())),
                    child: T('Settle', style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            AppCard(
              child: Row(children: [
                IconTile(Icons.calendar_today_outlined, fg: AppColors.info, bg: AppColors.infoBg, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Next shift', style: AppText.caption),
                    Text('${tr(context, 'Thu 24 Sep')} · ${Mock.shiftHours}', style: AppText.title),
                    Text(trn(context, 'Zone {z}', {'z': Mock.zone}), style: AppText.caption),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            AppButton(label: 'Done', onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
            const SizedBox(height: 10),
            AppButton(label: 'View earnings', type: ButtonType.ghost, onPressed: () => DriverShell.go(context, 2)),
          ]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value, label;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          IconTile(icon, fg: AppColors.textPrimary, bg: AppColors.bgMuted, size: 36, radius: 10),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: AppText.title.copyWith(fontSize: 17, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
              T(label, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      );
}
