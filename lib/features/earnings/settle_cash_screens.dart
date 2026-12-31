import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import 'earnings_data.dart';
import 'earnings_widgets.dart';
import 'hub_directions_screen.dart';

/// E11 settle cash → E12 KHQR → E13 settled · E11b deduct → E13b scheduled ·
/// E11c pay at hub → E13c hub code.

int _cashOrdersThisWeek() => DriverStore.instance.completed.where((c) => c.cash).length;

// ── E11 · Settle cash ──────────────────────────────────────────────────────
class SettleCashScreen extends StatefulWidget {
  const SettleCashScreen({super.key});

  @override
  State<SettleCashScreen> createState() => _SettleCashScreenState();
}

class _SettleCashScreenState extends State<SettleCashScreen> {
  int _choice = 0; // 0 KHQR · 1 deduct from payout · 2 pay at hub

  void _go() {
    final s = DriverStore.instance;
    final cash = s.cashHeld;
    switch (_choice) {
      case 0:
        Navigator.push(context, flowRoute<void>(PayKhqrScreen(amount: cash)));
      case 1:
        final earnings = s.walletBalance;
        // The cash comes off this week's payout: move it out of the balance.
        s.cashOut(cash);
        s.settleCash();
        Navigator.push(context, flowRoute<void>(DeductionScheduledScreen(amount: cash, earnings: earnings)));
      default:
        EarningsState.instance.issueHubCode();
        Navigator.push(context, flowRoute<void>(PayAtHubScreen(amount: cash)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: earningsListenable,
      builder: (context, _) {
        final cash = DriverStore.instance.cashHeld;
        final label = switch (_choice) {
          0 => trn(context, 'Pay {amount} with KHQR', {'amount': money(cash)}),
          1 => trn(context, 'Deduct {amount} from {date} payout', {'amount': money(cash), 'date': '29 Sep'}),
          _ => tr(context, 'Show hubs & my cash code'),
        };
        return Scaffold(
          backgroundColor: AppColors.bgSubtle,
          appBar: const AppTopBar('Settle cash'),
          body: cash <= 0
              ? const Center(
                  child: EmptyState(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Nothing to settle',
                    body: 'You don’t hold any cash for Red Ant right now.',
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    DarkCard(
                      glow: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          T('CASH TO RETURN', style: AppText.overline.copyWith(color: HC.sky, letterSpacing: 0.6)),
                          const SizedBox(height: 2),
                          Text(money(cash), style: AppText.display.copyWith(fontSize: 38, color: Colors.white)),
                          const SizedBox(height: 4),
                          Text(
                            trn(context, 'Collected from {n} cash orders this week ({range}).', {'n': _cashOrdersThisWeek(), 'range': '21–23 Sep'}),
                            style: AppText.body.copyWith(color: HC.soft),
                          ),
                        ],
                      ),
                    ),
                    const Overline('How do you want to settle?', padding: EdgeInsets.fromLTRB(2, 18, 2, 8)),
                    _Option(
                      title: 'Pay now with KHQR',
                      sub: tr(context, 'Scan with ABA, ACLEDA, Wing or any Bakong app · instant'),
                      recommended: true,
                      selected: _choice == 0,
                      onTap: () => setState(() => _choice = 0),
                    ),
                    _Option(
                      title: 'Deduct from Tuesday payout',
                      sub: trn(context, '{amount} comes off your {date} payout automatically', {'amount': money(cash), 'date': '29 Sep'}),
                      selected: _choice == 1,
                      onTap: () => setState(() => _choice = 1),
                    ),
                    _Option(
                      title: 'Pay at a Red Ant hub',
                      sub: tr(context, 'Tuol Kork or BKK1 hub · 8:00–20:00'),
                      selected: _choice == 2,
                      onTap: () => setState(() => _choice = 2),
                    ),
                    const SizedBox(height: 4),
                    T('Unsettled cash over \$100 pauses new cash orders until it’s returned.', style: AppText.caption.copyWith(color: AppColors.textDisabled)),
                  ],
                ),
          bottomNavigationBar: cash <= 0
              ? BottomActions(
                  children: [AppButton(label: 'Back', type: ButtonType.secondary, onPressed: () => Navigator.maybePop(context))],
                )
              : BottomActions(
                  children: [AppButton(label: label, onPressed: _go)],
                ),
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.title, required this.sub, required this.selected, required this.onTap, this.recommended = false});
  final String title, sub;
  final bool selected, recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: selected ? AppColors.actionPrimarySubtle : AppColors.bgCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? AppColors.actionPrimary : AppColors.borderDefault, width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        T(title, style: AppText.title),
                        if (recommended) Pill.success('RECOMMENDED'),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.actionPrimary : AppColors.borderStrong,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ── E12 · Pay with KHQR ────────────────────────────────────────────────────
class PayKhqrScreen extends StatefulWidget {
  const PayKhqrScreen({super.key, required this.amount});
  final double amount;

  @override
  State<PayKhqrScreen> createState() => _PayKhqrScreenState();
}

class _PayKhqrScreenState extends State<PayKhqrScreen> {
  static const _validFor = 14 * 60 + 52;
  int _left = _validFor;
  late final String _ref = EarningsState.instance.nextRef('CS');
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left > 0) setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _paid() {
    final n = _cashOrdersThisWeek();
    DriverStore.instance.settleCash();
    EarningsState.instance.addPayout(
      PayoutEntry(
        kind: PayoutKind.settled,
        date: Mock.today,
        time: nowHm(),
        group: 'SEPTEMBER 2026',
        amount: widget.amount,
        ref: _ref,
        period: '21–23 Sep',
        orders: n,
        paidWith: 'KHQR · ABA Mobile',
      ),
    );
    Navigator.pushReplacement(context, flowRoute<void>(CashSettledScreen(amount: widget.amount, reference: _ref)));
  }

  @override
  Widget build(BuildContext context) {
    final expired = _left == 0;
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: const AppTopBar('Pay with KHQR'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.bgCanvas,
                border: Border.all(color: AppColors.borderDefault),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    height: 44,
                    alignment: Alignment.center,
                    color: AppColors.actionPrimary,
                    child: Text(
                      'KHQR',
                      style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('RED ANT DELIVERY CO., LTD', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
                  Text(money(widget.amount), style: AppText.h1),
                  const SizedBox(height: 8),
                  Opacity(opacity: expired ? 0.15 : 1, child: const _QrCode(size: 190)),
                  const SizedBox(height: 8),
                  Text(trn(context, 'Ref · {ref}', {'ref': _ref}), style: AppText.caption),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: expired ? AppColors.dangerBg : AppColors.warningBg, borderRadius: BorderRadius.circular(999)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: expired ? AppColors.danger : AppColors.warning),
                  const SizedBox(width: 6),
                  Text(
                    expired ? tr(context, 'Code expired') : trn(context, 'Code expires in {time}', {'time': mmss(_left)}),
                    style: AppText.label.copyWith(color: expired ? AppColors.danger : AppColors.warning, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          T(
            'Open your banking app, tap Scan, and point it at this code. Or save the image and upload it in the app.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(label: 'Save QR to photos', type: ButtonType.secondary, onPressed: expired ? null : () => showToast(context, 'QR saved to Photos')),
          expired
              ? AppButton(label: 'Get a new code', icon: Icons.refresh_rounded, onPressed: () => setState(() => _left = _validFor))
              : AppButton(label: 'I’ve paid', onPressed: _paid),
        ],
      ),
    );
  }
}

/// Mock QR code (deterministic pattern with finder squares and an RA badge).
/// Stays dark-on-white in both modes like a real scannable code.
class _QrCode extends StatelessWidget {
  const _QrCode({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(12)),
    child: Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(size: Size.square(size - 16), painter: _QrPainter()),
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.actionPrimary,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFFFFFF), width: 3),
          ),
          child: Text(
            'RA',
            style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

class _QrPainter extends CustomPainter {
  static const _n = 25;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _n;
    final p = Paint()..color = const Color(0xFF0F172A);
    bool finder(int x, int y) => (x < 8 && y < 8) || (x >= _n - 8 && y < 8) || (x < 8 && y >= _n - 8);
    for (var y = 0; y < _n; y++) {
      for (var x = 0; x < _n; x++) {
        if (finder(x, y)) continue;
        if (((x * 7 + y * 13 + x * y) % 5) < 2) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.4, cell + 0.4), p);
        }
      }
    }
    void square(double ox, double oy) {
      canvas.drawRect(Rect.fromLTWH(ox, oy, cell * 7, cell * 7), p);
      canvas.drawRect(Rect.fromLTWH(ox + cell, oy + cell, cell * 5, cell * 5), Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRect(Rect.fromLTWH(ox + cell * 2, oy + cell * 2, cell * 3, cell * 3), p);
    }

    square(0, 0);
    square(size.width - cell * 7, 0);
    square(0, size.height - cell * 7);
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => false;
}

// ── E13 · Cash settled ─────────────────────────────────────────────────────
class CashSettledScreen extends StatelessWidget {
  const CashSettledScreen({super.key, required this.amount, required this.reference});
  final double amount;
  final String reference;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) popFlow(context);
    },
    child: Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: AppTopBar('Settle cash', onBack: () => popFlow(context)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
        children: [
          ResultHeader(
            title: tr(context, 'Cash settled'),
            body: trn(context, 'We received {amount} via KHQR. You’re all clear for cash orders this week.', {'amount': money(amount)}),
          ),
          const SizedBox(height: 16),
          KVCard([
            KV('Paid', money(amount)),
            const KV('Method', 'KHQR · ABA Mobile'),
            KV('Reference', reference),
            KV('Cash balance', money(DriverStore.instance.cashHeld), color: AppColors.success),
          ]),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [AppButton(label: 'Back to payouts', onPressed: () => popFlow(context))],
      ),
    ),
  );
}

// ── E13b · Deduction scheduled ─────────────────────────────────────────────
class DeductionScheduledScreen extends StatelessWidget {
  const DeductionScheduledScreen({super.key, required this.amount, required this.earnings});
  final double amount, earnings;

  void _undo(BuildContext context) {
    final s = DriverStore.instance;
    s.walletBalance += amount;
    s.cashHeld += amount;
    s.touch();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) popFlow(context);
    },
    child: Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: AppTopBar('Settle cash', onBack: () => popFlow(context)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
        children: [
          ResultHeader(
            icon: Icons.calendar_today_outlined,
            fg: AppColors.info,
            bg: AppColors.infoBg,
            title: tr(context, 'Deduction scheduled'),
            body: trn(context, '{amount} will come off your Tuesday payout. Nothing else to do — you can keep taking cash orders.', {'amount': money(amount)}),
          ),
          const SizedBox(height: 16),
          KVCard([
            KV('Earnings this week', money(earnings)),
            KV('Cash to settle', money(-amount), color: AppColors.danger),
            KV(trn(context, 'Payout on {date}', {'date': nextPayoutDate}), money((earnings - amount).clamp(0, double.infinity)), bold: true, labelRaw: true),
            KV('To', EarningsState.instance.payoutMethod.long),
          ]),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(label: 'Back to payouts', onPressed: () => popFlow(context)),
          AppButton(label: 'Change method', type: ButtonType.secondary, onPressed: () => _undo(context)),
        ],
      ),
    ),
  );
}

// ── E13c · Pay at a Red Ant hub ────────────────────────────────────────────
class PayAtHubScreen extends StatelessWidget {
  const PayAtHubScreen({super.key, required this.amount});
  final double amount;

  @override
  Widget build(BuildContext context) {
    final code = 'RA-CS ${Mock.payoutAccount.replaceAll(RegExp(r'\D'), '')}';
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: const AppTopBar('Pay at a hub'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          DarkCard(
            glow: false,
            child: Column(
              children: [
                T(
                  'SHOW THIS AT THE COUNTER',
                  textAlign: TextAlign.center,
                  style: AppText.overline.copyWith(color: HC.sky, letterSpacing: 0.6),
                ),
                const SizedBox(height: 4),
                Text(code, style: AppText.display.copyWith(color: Colors.white, letterSpacing: 1)),
                const SizedBox(height: 4),
                Text(
                  trn(context, 'Amount due {amount} · valid until {date}', {'amount': money(amount), 'date': 'Sun 28 Sep'}),
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: HC.muted),
                ),
              ],
            ),
          ),
          const Overline('Nearest hubs', padding: EdgeInsets.fromLTRB(2, 18, 2, 8)),
          AppCard(
            padding: EdgeInsets.zero,
            radius: 16,
            child: Column(
              children: [
                // Nearest first (road distance from where you are now).
                for (final (i, h) in ([...CashHub.all]..sort((a, b) => a.km.compareTo(b.km))).indexed) ...[
                  if (i > 0) Divider(height: 1, color: AppColors.borderDefault),
                  _Hub(
                    hub: h,
                    nearest: i == 0,
                    onDirections: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => HubDirectionsScreen(hub: h, code: code, amount: amount)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          T('Pay in cash (USD or KHR). You’ll get a receipt in Inbox once the hub confirms.', style: AppText.caption.copyWith(color: AppColors.textDisabled)),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [AppButton(label: 'Done', onPressed: () => popFlow(context))],
      ),
    );
  }
}

class _Hub extends StatelessWidget {
  const _Hub({required this.hub, required this.onDirections, this.nearest = false});
  final CashHub hub;
  final VoidCallback onDirections;
  final bool nearest;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
    child: Row(
      children: [
        nearest
            ? IconTile(Icons.location_on_outlined, fg: AppColors.actionPrimary, bg: AppColors.actionPrimarySubtle, size: 40)
            : IconTile(Icons.location_on_outlined, fg: AppColors.textSecondary, bg: AppColors.bgMuted, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              T(hub.name, style: AppText.title),
              T(hub.address, style: AppText.caption),
              Text(
                CashHub.openNow
                    ? trn(context, '{km} · {m} min · open now · {from}:00–{to}:00',
                        {'km': km(hub.km), 'm': hub.minutes, 'from': CashHub.opensAt, 'to': CashHub.closesAt})
                    : trn(context, '{km} · {m} min · closed · opens {from}:00', {'km': km(hub.km), 'm': hub.minutes, 'from': CashHub.opensAt}),
                style: AppText.caption.copyWith(
                  color: !CashHub.openNow ? AppColors.danger : (nearest ? AppColors.success : AppColors.textBody),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onDirections,
          icon: Icon(Icons.directions_rounded, size: 16, color: AppColors.textLink),
          label: T(
            'Directions',
            style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textLink,
            side: BorderSide(color: AppColors.borderDefault),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    ),
  );
}
