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
import 'receipt_doc.dart';

/// E17r · Payout receipt — paper preview, a real PDF download and copy as text.
/// Opened from "Download receipt (PDF)" on E17 and the ⤓ on wallet history rows.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _issued(DateTime t) =>
    '${t.day} ${_months[t.month - 1]} ${t.year}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The receipt for [e], in English (the PDF and copied text use it as is; the
/// screen translates the labels).
ReceiptDoc receiptFor(PayoutEntry e, {DateTime? now}) {
  final year = e.group.split(' ').last; // "SEPTEMBER 2026" → "2026"
  final when = '${e.date} $year, ${e.time}';
  final (title, type, status) = switch (e.kind) {
    PayoutKind.weekly => ('Payout receipt', 'Weekly payout', 'PAID'),
    PayoutKind.cashOut => ('Cash-out receipt', 'Instant cash-out', 'PAID'),
    PayoutKind.settled => ('Settlement receipt', 'Cash settlement', 'SETTLED'),
  };
  final settledVia = e.paidWith.split(' · ').first;
  return ReceiptDoc(
    title: title,
    number: e.ref,
    amount: money(e.amount),
    status: status,
    caption: e.kind == PayoutKind.settled ? 'Returned via $settledVia · $when' : 'Sent to ${e.method} · $when',
    driver: Mock.driverName,
    driverId: Mock.driverId,
    details: switch (e.kind) {
      PayoutKind.weekly => [
        ('Type', type),
        ('Period', '${e.period} $year'),
        ('Deliveries', '${e.deliveries}'),
        ('Paid to', e.method),
        ('Paid on', when),
        ('Reference', e.ref),
      ],
      PayoutKind.cashOut => [
        ('Type', type),
        ('Requested', '${e.date} $year, ${e.requested}'),
        ('Arrived', when),
        ('Paid to', e.method),
        ('Reference', e.ref),
      ],
      PayoutKind.settled => [
        ('Type', type),
        ('Cash orders', '${e.orders}'),
        ('Period', '${e.period} $year'),
        ('Paid with', e.paidWith),
        ('Reference', e.ref),
      ],
    },
    lines: switch (e.kind) {
      PayoutKind.weekly => [
        ('Delivery fees', money(e.fees)),
        ('Tips', money(e.tips)),
        ('Bonuses', money(e.bonuses)),
        ('Cash collected', e.cash == 0 ? money(0) : money(-e.cash)),
      ],
      PayoutKind.cashOut => [('Amount', money(e.amount)), ('Instant fee', money(-e.fee))],
      PayoutKind.settled => [('Cash collected', money(e.amount)), ('Cash balance after', money(0))],
    },
    total: switch (e.kind) {
      PayoutKind.weekly => ('Net paid', money(e.amount)),
      PayoutKind.cashOut => ('Received', money(e.amount - e.fee)),
      PayoutKind.settled => ('Cash returned', money(e.amount)),
    },
    issued: _issued(now ?? DateTime.now()),
    fileName: 'RedAnt_Receipt_${e.ref}.pdf',
  );
}

class PayoutReceiptScreen extends StatefulWidget {
  const PayoutReceiptScreen({super.key, required this.entry});
  final PayoutEntry entry;

  @override
  State<PayoutReceiptScreen> createState() => _PayoutReceiptScreenState();
}

class _PayoutReceiptScreenState extends State<PayoutReceiptScreen> {
  late final ReceiptDoc _doc = receiptFor(widget.entry);
  bool _busy = false, _saved = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    try {
      // Short pause so the button shows it's working (the PDF itself takes ~1 ms).
      await Future<void>.delayed(const Duration(milliseconds: 450));
      final where = await saveFile(_doc.fileName, _doc.toPdf());
      if (!mounted) return;
      setState(() => _saved = true);
      showToast(
        context,
        where == 'Downloads' || where.contains('Downloads') ? 'Receipt saved to Downloads' : trn(context, 'Receipt saved · {path}', {'path': where}),
        icon: Icons.download_done_rounded,
      );
    } catch (_) {
      if (mounted) showToast(context, 'Couldn’t save the receipt. Try again.', icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _doc.toText()));
    if (mounted) showToast(context, 'Receipt details copied', icon: Icons.copy_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final d = _doc;
    final settled = d.status == 'SETTLED';
    final small = AppText.caption.copyWith(fontSize: 11);
    final english = AppSettings.instance.language == AppLanguage.en;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: T(title, style: AppText.overline.copyWith(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 0.6)),
    );
    Widget row(String label, String value, {bool bold = false, bool monoValue = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: T(label, style: bold ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800) : AppText.caption.copyWith(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: monoValue
                  ? mono(12, color: AppColors.textPrimary, weight: FontWeight.w600)
                  : (bold ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800) : AppText.label.copyWith(fontWeight: FontWeight.w600, color: color ?? AppColors.textPrimary)),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: AppTopBar(
        'Receipt',
        actions: [SquareButton(icon: Icons.copy_rounded, tooltip: 'Copy details', onTap: _copy)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.picture_as_pdf_outlined, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  trn(context, '{file} · 1 page', {'file': d.fileName}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Paper.
          Container(
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 16, offset: Offset(0, 6))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: AppColors.actionPrimary,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Row(
                    children: [
                      const RedAntLogoTile(size: 34),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('RED ANT', style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                            Text('Red Ant Express', style: small.copyWith(color: const Color(0xFFFEE2E2))),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(tr(context, d.title).toUpperCase(), style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                          Text(d.number, style: mono(11, color: const Color(0xFFFEE2E2))),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: Text(d.amount, style: AppText.display)),
                      const SizedBox(height: 6),
                      Center(
                        child: Pill(
                          d.status,
                          fg: settled ? AppColors.warning : AppColors.success,
                          bg: settled ? AppColors.warningBg : AppColors.successBg,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_caption(context, d), textAlign: TextAlign.center, style: AppText.caption),
                      const SizedBox(height: 14),
                      const _Dashed(),
                      section('DETAILS'),
                      row('Driver', '${d.driver} · ${d.driverId}'),
                      for (final (l, v) in d.details) row(l, l == 'Type' ? tr(context, v) : v, monoValue: l == 'Reference'),
                      const SizedBox(height: 10),
                      const _Dashed(),
                      section('BREAKDOWN'),
                      for (final (l, v) in d.lines) row(l, v, color: v.startsWith('−') ? AppColors.danger : null),
                      const SizedBox(height: 6),
                      Container(height: 1.5, color: AppColors.textPrimary),
                      const SizedBox(height: 4),
                      row(d.total.$1, d.total.$2, bold: true),
                      const SizedBox(height: 14),
                      Divider(height: 1, color: AppColors.borderDefault),
                      const SizedBox(height: 10),
                      Text('${ReceiptDoc.company} · ${ReceiptDoc.address}', style: small.copyWith(fontWeight: FontWeight.w700, color: AppColors.textBody)),
                      const SizedBox(height: 2),
                      Text(trn(context, 'Issued {date} · valid without signature', {'date': d.issued}), style: small),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!english) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Expanded(child: T('The PDF is in English so banks and accountants can read it.', style: AppText.caption)),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: _saved ? 'Saved · download again' : 'Download PDF',
            type: _saved ? ButtonType.success : ButtonType.primary,
            icon: _saved ? Icons.download_done_rounded : Icons.download_rounded,
            loading: _busy,
            onPressed: _busy ? null : _download,
          ),
          AppButton(label: 'Copy details', type: ButtonType.secondary, icon: Icons.copy_rounded, onPressed: _copy),
        ],
      ),
    );
  }

  String _caption(BuildContext context, ReceiptDoc d) {
    final e = widget.entry;
    final when = d.details.firstWhere((x) => x.$1 == 'Paid on' || x.$1 == 'Arrived', orElse: () => ('', '${e.date}, ${e.time}')).$2;
    return e.kind == PayoutKind.settled
        ? trn(context, 'Returned via {method} · {date}, {time}', {'method': e.paidWith.split(' · ').first, 'date': e.date, 'time': e.time})
        : trn(context, 'Sent to {account} · {when}', {'account': e.method, 'when': when});
  }
}

/// Dashed rule like a paper receipt's tear line.
class _Dashed extends StatelessWidget {
  const _Dashed();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final n = (c.maxWidth / 8).floor();
      return Row(
        children: [
          for (var i = 0; i < n; i++) ...[
            Expanded(child: Container(height: 1, color: i.isEven ? AppColors.borderStrong : Colors.transparent)),
          ],
        ],
      );
    },
  );
}
