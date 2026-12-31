import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/save_file.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/red_ant_logo.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import 'earnings_data.dart';
import 'earnings_widgets.dart';
import 'statement_doc.dart';

/// E15 · Monthly earnings statement — month picker, paper preview, a real
/// PDF download and copy as text. Opened from Wallet and Completed deliveries.

const _monthsShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _issued(DateTime t) =>
    '${t.day} ${_monthsShort[t.month - 1]} ${t.year}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The statement for [m] (English; the screen translates labels).
StatementDoc statementFor(MonthData m, {DateTime? now}) {
  final mon = m.short;
  final monthNo = _monthsShort.indexOf(mon) + 1;
  final partial = m.daysSoFar < m.length;
  final group = '${m.name.toUpperCase()} ${m.year}';
  final rows = EarningsState.instance.payouts.where((e) => e.group == group).toList();
  var paid = 0.0;
  final payouts = <(String, String, String, String)>[];
  for (final e in rows) {
    switch (e.kind) {
      case PayoutKind.weekly:
        paid += e.amount;
        payouts.add((e.date, 'Weekly payout · ${e.period}', e.ref, money(e.amount)));
      case PayoutKind.cashOut:
        paid += e.amount - e.fee;
        payouts.add((e.date, 'Instant cash-out (fee ${money(e.fee)})', e.ref, money(e.amount - e.fee)));
      case PayoutKind.settled:
        payouts.add((e.date, 'Cash returned · ${e.paidWith.split(' · ').first}', e.ref, money(-e.amount)));
    }
  }
  final best = m.bestDay;
  return StatementDoc(
    month: '${m.name} ${m.year}',
    period: '1–${m.daysSoFar} $mon ${m.year}${partial ? ' · month to date' : ''}',
    driver: Mock.driverName,
    driverId: Mock.driverId,
    account: EarningsState.instance.payoutMethod.short,
    summary: [
      ('Deliveries', '${m.deliveryCount}'),
      ('Days worked', '${m.activeDays} of ${m.daysSoFar}'),
      ('Average per day worked', money(m.avgPerActiveDay)),
      ('Best day', '$best $mon · ${money(m.earnings[best - 1])}'),
      ('On-time rate', '${m.onTimeRate}%'),
    ],
    total: ('Total earned', money(m.total)),
    payouts: payouts,
    payoutTotal: ('Paid to you', money(paid)),
    issued: _issued(now ?? DateTime.now()),
    fileName: 'RedAnt_Statement_${m.year}-${monthNo.toString().padLeft(2, '0')}.pdf',
  );
}

class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key, this.month = defaultMonth});
  final int month;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late int _m = widget.month.clamp(0, months.length - 1);
  bool _busy = false;
  final _saved = <int>{};

  StatementDoc get _doc => statementFor(months[_m]);

  Future<void> _download() async {
    final doc = _doc;
    setState(() => _busy = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      final where = await saveFile(doc.fileName, doc.toPdf());
      if (!mounted) return;
      setState(() => _saved.add(_m));
      showToast(
        context,
        where.contains('Downloads') ? 'Statement saved to Downloads' : trn(context, 'Statement saved · {path}', {'path': where}),
        icon: Icons.download_done_rounded,
      );
    } catch (_) {
      if (mounted) showToast(context, 'Couldn’t save the statement. Try again.', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _doc.toText()));
    if (mounted) showToast(context, 'Statement copied', icon: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final d = _doc;
    final small = AppText.caption.copyWith(fontSize: 11);
    final english = AppSettings.instance.language == AppLanguage.en;

    Widget section(String t) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: T(t, style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 0.6)),
    );
    Widget row(String l, String v, {bool bold = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(child: T(l, style: bold ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800) : AppText.caption.copyWith(color: AppColors.textSecondary))),
        Text(v, style: bold ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800) : AppText.label.copyWith(fontWeight: FontWeight.w600, color: color ?? AppColors.textPrimary)),
      ]),
    );

    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: AppTopBar('Earnings statement', actions: [SquareButton(icon: Icons.copy_rounded, tooltip: 'Copy details', onTap: _copy)]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // Month picker.
          Row(children: [
            for (final (i, m) in months.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: i == _m ? AppColors.bgEmphasis : AppColors.bgCanvas,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _m = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(children: [
                        Text('${tr(context, m.name)} ${m.year}',
                            style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: i == _m ? AppColors.bgCanvas : AppColors.textPrimary)),
                        T(m.daysSoFar < m.length ? 'Month to date' : 'Full month',
                            style: AppText.caption.copyWith(fontSize: 11, color: i == _m ? AppColors.slate400 : AppColors.textSecondary)),
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.picture_as_pdf_outlined, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(trn(context, '{file} · 1 page', {'file': d.fileName}),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.textSecondary)),
            ),
          ]),
          const SizedBox(height: 12),
          // Paper.
          Container(
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 16, offset: Offset(0, 6))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                color: AppColors.actionPrimary,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                child: Row(children: [
                  const RedAntLogoTile(size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('RED ANT', style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                      Text('Red Ant Express', style: small.copyWith(color: const Color(0xFFFEE2E2))),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(tr(context, 'EARNINGS STATEMENT'), style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                    Text('${tr(context, months[_m].name)} ${months[_m].year}', style: small.copyWith(color: const Color(0xFFFEE2E2))),
                  ]),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(d.period, style: AppText.caption),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(8)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('DRIVER', style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11)),
                          Text(d.driver, style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                          Text(d.driverId, style: mono(11, color: AppColors.textSecondary)),
                        ]),
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('PAYOUT ACCOUNT', style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11)),
                          Text(d.account, style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
                  ),
                  section('SUMMARY'),
                  for (final (l, v) in d.summary) row(l, v),
                  const SizedBox(height: 4),
                  Container(height: 1.5, color: AppColors.textPrimary),
                  const SizedBox(height: 4),
                  row(d.total.$1, d.total.$2, bold: true),
                  section('PAYOUTS THIS MONTH'),
                  if (d.payouts.isEmpty) T('No payouts in this month yet.', style: AppText.caption),
                  for (final (date, what, ref, amt) in d.payouts)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderDefault))),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(date, style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                            Text(what, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
                            Text(ref, style: mono(10, color: AppColors.textDisabled)),
                          ]),
                        ),
                        Text(amt,
                            style: AppText.label.copyWith(
                                fontWeight: FontWeight.w700, color: amt.startsWith('−') ? AppColors.danger : AppColors.textPrimary)),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  row(d.payoutTotal.$1, d.payoutTotal.$2, bold: true),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: AppColors.borderDefault),
                  const SizedBox(height: 10),
                  Text('${StatementDoc.company} · ${StatementDoc.address}', style: small.copyWith(fontWeight: FontWeight.w700, color: AppColors.textBody)),
                  Text(trn(context, 'Issued {date} · valid without signature', {'date': d.issued}), style: small),
                ]),
              ),
            ]),
          ),
          if (!english) ...[
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(child: T('The PDF is in English so banks and accountants can read it.', style: AppText.caption)),
            ]),
          ],
        ],
      ),
      bottomNavigationBar: BottomActions(children: [
        AppButton(
          label: _saved.contains(_m) ? 'Saved · download again' : 'Download PDF',
          type: _saved.contains(_m) ? ButtonType.success : ButtonType.primary,
          icon: _saved.contains(_m) ? Icons.download_done_rounded : Icons.download_rounded,
          loading: _busy,
          onPressed: _busy ? null : _download,
        ),
      ]),
    );
  }
}
