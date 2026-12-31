import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import 'earnings_data.dart';
import 'earnings_screen.dart' show deliveriesText;
import 'earnings_widgets.dart';
import 'report_export.dart';
import '../../core/utils/save_file.dart';
import 'wallet_flows.dart';

/// Earnings card sheets: E1s/E2s/E3s download report · E2e weekly goal ·
/// E4f filter & sort · E9c cash out now — plus the E1p report preview.

// ── Download report (E1s · E2s · E3s) ───────────────────────────────────────
class _CheckRow {
  const _CheckRow(this.title, this.sub, {this.on = true});
  final String title, sub; // translated
  final bool on;
}

Future<void> _showReportSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<_CheckRow> rows,
  List<String>? periods,
  String? note,
  required void Function(BuildContext context, int period, bool pdf, List<bool> include) onDownload,
}) {
  var period = 0;
  var format = 0;
  final checks = [for (final r in rows) r.on];
  return showCardSheet<void>(
    context,
    scroll: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(subtitle, style: AppText.body.copyWith(color: AppColors.textSecondary)),
          if (periods != null) ...[
            const Overline('Period', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
            Row(
              children: [
                for (final (i, p) in periods.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChipBox(p, translate: false, selected: period == i, onTap: () => set(() => period = i)),
                  ),
                ],
              ],
            ),
          ],
          const Overline('Format', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
          Segmented(
            labels: const ['PDF', 'CSV'],
            subs: const ['Easy to read & share', 'Open in Excel'],
            selected: format,
            onSelected: (i) => set(() => format = i),
          ),
          const Overline('Include', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
          AppCard(
            padding: EdgeInsets.zero,
            radius: 14,
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) Divider(height: 1, color: AppColors.borderDefault),
                  InkWell(
                    onTap: () => set(() => checks[i] = !checks[i]),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                                Text(r.sub, style: AppText.caption),
                              ],
                            ),
                          ),
                          Checkbox(value: checks[i], onChanged: (v) => set(() => checks[i] = v ?? false)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (note != null) ...[const SizedBox(height: 12), InfoAlert(note)],
          const SizedBox(height: 16),
          AppButton(
            label: format == 0 ? 'Download PDF' : 'Download CSV',
            icon: Icons.download_rounded,
            onPressed: checks.contains(true)
                ? () {
                    Navigator.pop(ctx);
                    onDownload(context, period, format == 0, List.of(checks));
                  }
                : null,
          ),
          const SizedBox(height: 10),
          AppButton(label: 'Cancel', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    ),
  );
}

/// Builds the real file (PDF or CSV) and saves it — browser download on web,
/// Downloads folder on desktop. Toast names the file.
Future<void> saveReport(BuildContext context, EarningsReport report, {required bool pdf}) async {
  try {
    final name = pdf ? report.pdfName : report.csvName;
    final where = await saveFile(name, pdf ? report.toPdf() : report.toCsv(), mime: pdf ? 'application/pdf' : 'text/csv');
    if (context.mounted) {
      showToast(context, trn(context, '{file} saved to {where}', {'file': name, 'where': tr(context, where)}), icon: Icons.download_done_rounded);
    }
  } catch (_) {
    if (context.mounted) showToast(context, 'Couldn’t save the report · try again', icon: Icons.error_outline_rounded);
  }
}

/// The week in progress / the month in progress (E1s "This week" / "September").
WeekData get _currentWeek => weeks.lastWhere((w) => w.inProgress, orElse: () => weeks.last);
MonthData get _currentMonth => months.last;

/// E1s — Download earnings report (Today / This week / September).
Future<void> showDayReportSheet(BuildContext context, DaySummary d) => _showReportSheet(
  context,
  title: tr(context, 'Download earnings report'),
  subtitle: tr(context, 'Save a copy for your records, bank or accountant.'),
  periods: [d.isToday ? tr(context, 'Today') : d.day, tr(context, 'This week'), tr(context, 'September')],
  rows: [
    _CheckRow(tr(context, 'Delivery list'), tr(context, 'Time, route, distance and pay for each order')),
    _CheckRow(tr(context, 'Hourly breakdown'), tr(context, 'Earnings by hour and online time')),
    _CheckRow(tr(context, 'Cash collected'), tr(context, 'Cash orders and settlements')),
  ],
  // include: delivery list · hourly breakdown · cash collected.
  onDownload: (ctx, period, pdf, inc) {
    if (period == 0 && pdf) {
      Navigator.push(ctx, MaterialPageRoute<void>(builder: (_) => ReportPreviewScreen(day: d.day, include: inc)));
      return;
    }
    final report = switch (period) {
      0 => EarningsReport.day(d, deliveries: inc[0], hourly: inc[1], cash: inc[2]),
      1 => EarningsReport.week(_currentWeek, deliveries: inc[0], daily: inc[1], payouts: inc[2]),
      _ => EarningsReport.month(_currentMonth, deliveries: inc[0], daily: inc[1], payouts: inc[2]),
    };
    saveReport(ctx, report, pdf: pdf);
  },
);

/// E2s — Download weekly report.
Future<void> showWeekReportSheet(BuildContext context, WeekData w) {
  final account = EarningsState.instance.payoutMethod.short;
  return _showReportSheet(
    context,
    title: tr(context, 'Download weekly report'),
    subtitle: '${w.label} · ${deliveriesText(context, w.deliveryCount)} · ${money(w.total)}',
    rows: [
      _CheckRow(tr(context, 'Daily summary'), tr(context, 'Earnings, deliveries and hours per day')),
      _CheckRow(tr(context, 'Delivery list'), trn(context, 'All {n} orders with route and pay', {'n': w.deliveryCount})),
      _CheckRow(
        tr(context, 'Payout details'),
        w.paidOn != null
            ? trn(context, 'Paid {date} to {account}', {'date': w.paidOn!, 'account': account})
            : trn(context, 'Pays out {date} to {account}', {'date': nextPayoutDate, 'account': account}),
      ),
    ],
    onDownload: (ctx, _, pdf, inc) => saveReport(ctx, EarningsReport.week(w, daily: inc[0], deliveries: inc[1], payouts: inc[2]), pdf: pdf),
  );
}

/// E3s — Download monthly report.
Future<void> showMonthReportSheet(BuildContext context, MonthData m) {
  final mtd = m.daysSoFar < m.length;
  return _showReportSheet(
    context,
    title: trn(context, 'Download {month} report', {'month': tr(context, m.name)}),
    subtitle: [
      '1 – ${m.daysSoFar} ${m.short} ${m.year}',
      deliveriesText(context, m.deliveryCount),
      money(m.total),
      if (mtd) tr(context, 'month to date'),
    ].join(' · '),
    rows: [
      _CheckRow(tr(context, 'Monthly summary'), tr(context, 'Totals, best day and on-time rate')),
      _CheckRow(tr(context, 'Daily earnings'), trn(context, 'One row per day, {n} active days', {'n': m.activeDays})),
      _CheckRow(tr(context, 'Delivery list'), trn(context, 'All {n} orders with route and pay', {'n': m.deliveryCount})),
      _CheckRow(tr(context, 'Payouts & cash settlements'), tr(context, 'Weekly payouts, cash-outs and KHQR settlements'), on: false),
    ],
    note: mtd ? trn(context, 'The full {month} statement is ready after {date}.', {'month': tr(context, m.name), 'date': '${m.length} ${m.short}'}) : null,
    onDownload: (ctx, _, pdf, inc) =>
        saveReport(ctx, EarningsReport.month(m, summary: inc[0], daily: inc[1], deliveries: inc[2], payouts: inc[3]), pdf: pdf),
  );
}

// ── E1p · Report PDF preview ───────────────────────────────────────────────
class ReportPreviewScreen extends StatefulWidget {
  const ReportPreviewScreen({super.key, required this.day, this.include = const [true, true, true]});
  final String day;

  /// Delivery list · hourly breakdown · cash collected (from the sheet).
  final List<bool> include;

  @override
  State<ReportPreviewScreen> createState() => _ReportPreviewScreenState();
}

class _ReportPreviewScreenState extends State<ReportPreviewScreen> {
  bool _saved = false;

  static const _months = {'Aug': '08', 'Sep': '09', 'Oct': '10'};

  @override
  Widget build(BuildContext context) {
    final d = earningDays().firstWhere((x) => x.day == widget.day, orElse: () => earningDays().first);
    final p = d.day.split(' ');
    final iso = '2026-${_months[p[2]] ?? '09'}-${p[1].padLeft(2, '0')}';
    final long = '${d.day} 2026';
    final small = AppText.caption.copyWith(fontSize: 11);
    Widget row(String l, String v, {bool bold = false, bool raw = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              raw ? l : tr(context, l),
              style: bold ? AppText.label.copyWith(fontWeight: FontWeight.w800) : AppText.caption.copyWith(color: AppColors.textBody),
            ),
          ),
          Text(v, style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Earnings report'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            trn(context, '{file} · 1 page', {'file': 'RedAnt_Earnings_$iso.pdf'}),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 16, offset: Offset(0, 6))],
            ),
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
                            'RED ANT',
                            style: AppText.h3.copyWith(color: AppColors.brandLogo, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          Text('Red Ant Express', style: small),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        T('EARNINGS REPORT', style: AppText.label.copyWith(fontWeight: FontWeight.w800)),
                        Text(long, style: small),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(height: 2, color: AppColors.actionPrimary),
                const SizedBox(height: 18),
                Center(child: Pill.success('DAILY')),
                const SizedBox(height: 6),
                Center(child: Text(money(d.total), style: AppText.display)),
                Center(
                  child: Text(
                    trn(context, '{deliveries} · {t} online', {'deliveries': deliveriesText(context, d.deliveries), 't': hmMin(d.onlineMin)}),
                    style: small,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: AppColors.borderDefault),
                row('Period', long),
                row('Deliveries', '${d.deliveries}'),
                row('Delivery fees', money(d.fees)),
                row(trn(context, 'Tips ({n})', {'n': d.tipCount}), money(d.tips), raw: true),
                row('Peak & trip bonus', money(d.bonus)),
                row('Cash collected', money(d.cash)),
                Divider(height: 1, color: AppColors.borderDefault),
                row('Total earned', money(d.total), bold: true),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            T('DRIVER', style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 0.6)),
                            Text(Mock.driverName, style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                            Text(Mock.driverId, style: mono(11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            T('INCLUDES', style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 0.6)),
                            T('Deliveries · Hours · Cash', style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: AppColors.borderDefault),
                const SizedBox(height: 10),
                T('Red Ant Express · Phnom Penh, Cambodia', style: small),
                Text(trn(context, 'Generated electronically on {date} · valid without signature', {'date': '${p[1]} ${p[2]} 2026'}), style: small),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: _saved ? 'Saved · download again' : 'Save PDF to Downloads',
            type: _saved ? ButtonType.success : ButtonType.primary,
            icon: _saved ? Icons.check_rounded : Icons.download_rounded,
            onPressed: () async {
              final d = earningDays().firstWhere((x) => x.day == widget.day, orElse: () => earningDays().first);
              final inc = widget.include;
              await saveReport(context, EarningsReport.day(d, deliveries: inc[0], hourly: inc[1], cash: inc[2]), pdf: true);
              if (mounted) setState(() => _saved = true);
            },
          ),
        ],
      ),
    );
  }
}

// ── E2e · Weekly goal ───────────────────────────────────────────────────────
Future<void> showGoalSheet(BuildContext context, WeekData w) {
  final st = EarningsState.instance;
  var goal = st.weeklyGoal;
  var remind = st.goalReminder;
  const picks = [200.0, 250.0, 300.0, 350.0];
  // Last 4 weeks range shown in the hint (Figma: $152 – $215).
  const low = 152, high = 215;
  return showCardSheet<void>(
    context,
    scroll: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final perDelivery = w.avgPerDelivery == 0 ? 4.13 : w.avgPerDelivery;
        final more = ((goal - w.total) / extraPerDelivery).round();
        Widget round(IconData icon, String tip, VoidCallback? onTap) => Material(
          color: AppColors.bgCanvas,
          shape: CircleBorder(side: BorderSide(color: AppColors.borderDefault)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Tooltip(
              message: tr(ctx, tip),
              child: SizedBox(width: 46, height: 46, child: Icon(icon, color: onTap == null ? AppColors.textDisabled : AppColors.textPrimary)),
            ),
          ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader('Weekly goal', subtitle: 'Set a target for Mon–Sun. We’ll show your progress on Earnings.'),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  round(Icons.remove_rounded, 'Decrease', goal > 100 ? () => set(() => goal -= 10) : null),
                  Expanded(
                    child: Column(
                      children: [
                        Text('\$${goal.round()}', style: AppText.display.copyWith(fontSize: 40)),
                        Text(
                          trn(ctx, '≈ {n} deliveries · {amount} / day', {'n': (goal / perDelivery).round(), 'amount': money(goal / 7)}),
                          textAlign: TextAlign.center,
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  round(Icons.add_rounded, 'Increase', goal < 600 ? () => set(() => goal += 10) : null),
                ],
              ),
            ),
            const Overline('Quick pick', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
            Row(
              children: [
                for (final (i, p) in picks.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChipBox('\$${p.round()}', translate: false, selected: goal == p, onTap: () => set(() => goal = p)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            InfoAlert(
              goal <= high
                  ? trn(ctx, 'Your last 4 weeks: {low} – {high}. This goal is within reach.', {'low': '\$$low', 'high': '\$$high'})
                  : trn(ctx, 'Your last 4 weeks: {low} – {high}. You’d need about {n} more deliveries than this week.', {
                      'low': '\$$low',
                      'high': '\$$high',
                      'n': more < 1 ? 1 : more,
                    }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      T('Remind me on Saturday', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                      Text(trn(ctx, 'If I’m more than {amount} short', {'amount': '\$30'}), style: AppText.caption),
                    ],
                  ),
                ),
                Switch(value: remind, activeTrackColor: AppColors.success, onChanged: (v) => set(() => remind = v)),
              ],
            ),
            const SizedBox(height: 14),
            AppButton(
              label: 'Save goal',
              onPressed: () {
                st.setGoal(goal, remind: remind);
                Navigator.pop(ctx);
                showToast(context, 'Weekly goal saved');
              },
            ),
            const SizedBox(height: 10),
            AppButton(label: 'Cancel', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  );
}

// ── E4f · Filter & sort ─────────────────────────────────────────────────────
Future<DeliveryFilter?> showDeliveryFilterSheet(BuildContext context, DeliveryFilter initial, int Function(DeliveryFilter) count) {
  var sort = initial.sort;
  var payment = initial.payment;
  final only = {...initial.only};
  return showCardSheet<DeliveryFilter>(
    context,
    scroll: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final f = DeliveryFilter(sort: sort, payment: payment, only: only);
        final n = count(f);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: T('Filter & sort', style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                ),
                TextButton(
                  onPressed: () => set(() {
                    sort = 0;
                    payment = 0;
                    only.clear();
                  }),
                  child: T(
                    'Reset',
                    style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const Overline('Sort by', padding: EdgeInsets.fromLTRB(0, 6, 0, 8)),
            // Standard option rows (same as every picker sheet).
            for (var i = 0; i < 3; i++)
              OptionTile(label: sortLabels[i], sub: sortSubs[i], selected: sort == i, onTap: () => set(() => sort = i)),
            const Overline('Payment', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
            Segmented(labels: const ['All', 'Cash', 'Online'], selected: payment, onSelected: (i) => set(() => payment = i)),
            const Overline('Show only', padding: EdgeInsets.fromLTRB(0, 14, 0, 8)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, l) in const ['With tip', 'Peak hour', 'Tip pending'].indexed)
                  SizedBox(
                    height: 38,
                    child: ChoiceChipBox(
                      l,
                      height: 38,
                      selected: only.contains(i),
                      red: true,
                      onTap: () => set(() => only.contains(i) ? only.remove(i) : only.add(i)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            AppButton(label: n == 1 ? tr(ctx, 'Show 1 delivery') : trn(ctx, 'Show {n} deliveries', {'n': n}), onPressed: () => Navigator.pop(ctx, f)),
            const SizedBox(height: 10),
            AppButton(label: 'Cancel', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  );
}

// ── E9c · Cash out now ─────────────────────────────────────────────────────
Future<void> showCashOutSheet(BuildContext context) {
  final st = EarningsState.instance;
  final available = nextPayout;
  var choice = 0; // 0 all · 1 $20 · 2 $10 · 3 other
  var method = st.defaultMethod;
  var picking = false;
  final other = TextEditingController();
  return showCardSheet<void>(
    context,
    scroll: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final amount = switch (choice) {
          0 => available,
          1 => 20.0,
          2 => 10.0,
          _ => double.tryParse(other.text.trim()) ?? 0,
        };
        final receive = amount - instantFee;
        final valid = amount > instantFee && amount <= available + 0.001;
        final m = st.methods[method];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader('Cash out now', subtitle: 'Send this week’s earnings to your account before Tuesday.'),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  T('AVAILABLE', style: AppText.overline.copyWith(color: AppColors.textSecondary, letterSpacing: 0.6)),
                  Text(money(available), style: AppText.display.copyWith(fontSize: 40)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (i, l) in [
                  trn(ctx, 'All · {amount}', {'amount': money(available)}),
                  '\$20',
                  '\$10',
                  tr(ctx, 'Other'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    flex: i == 0 ? 3 : 2,
                    child: Opacity(
                      opacity: (i == 1 && available < 20) || (i == 2 && available < 10) ? 0.4 : 1,
                      child: ChoiceChipBox(
                        l,
                        translate: false,
                        red: true,
                        selected: choice == i,
                        onTap: () {
                          if ((i == 1 && available < 20) || (i == 2 && available < 10)) return;
                          set(() => choice = i);
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (choice == 3) ...[
              const SizedBox(height: 12),
              AppTextField(
                label: 'Cash-out amount',
                controller: other,
                prefixText: '\$',
                hint: '0.00',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => set(() {}),
                error: other.text.isNotEmpty && !valid ? trn(ctx, 'Enter between {min} and {max}', {'min': money(1), 'max': money(available)}) : null,
              ),
            ],
            const SizedBox(height: 12),
            AppCard(
              radius: 14,
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      BankLogo(m.bank, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.long,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                            ),
                            T(method == st.defaultMethod ? 'Default · arrives in minutes' : 'Arrives in minutes', style: AppText.caption),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => set(() => picking = !picking),
                        child: T(
                          picking ? 'Done' : 'Change',
                          style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  if (picking)
                    for (final (i, pm) in st.methods.indexed)
                      if (i != method)
                        InkWell(
                          onTap: () => set(() {
                            method = i;
                            picking = false;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(
                              children: [
                                BankLogo(pm.bank, size: 30),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    pm.long,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.body.copyWith(color: AppColors.textPrimary),
                                  ),
                                ),
                                Icon(Icons.radio_button_off, size: 20, color: AppColors.borderStrong),
                              ],
                            ),
                          ),
                        ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            KVCard([
              KV('Cash-out amount', money(amount)),
              KV('Instant fee', money(-instantFee), color: AppColors.danger),
              KV('You receive', money(receive < 0 ? 0 : receive), bold: true),
            ]),
            const SizedBox(height: 16),
            AppButton(
              label: trn(ctx, 'Cash out {amount}', {'amount': money(receive < 0 ? 0 : receive)}),
              onPressed: valid
                  ? () {
                      final time = nowHm();
                      final ref = st.nextRef('CO');
                      DriverStore.instance.cashOut(amount);
                      st.addPayout(
                        PayoutEntry(
                          kind: PayoutKind.cashOut,
                          date: Mock.today,
                          time: nowHm(5),
                          group: 'SEPTEMBER 2026',
                          amount: amount,
                          ref: ref,
                          method: m.long,
                          requested: time,
                          fee: instantFee,
                        ),
                      );
                      Navigator.pop(ctx);
                      Navigator.push(context, flowRoute<void>(CashOutSentScreen(amount: amount, method: m, reference: ref, requestedAt: time)));
                    }
                  : null,
            ),
            const SizedBox(height: 10),
            AppButton(label: 'Cancel', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  ).whenComplete(() => Future<void>.delayed(const Duration(milliseconds: 500), other.dispose));
}
