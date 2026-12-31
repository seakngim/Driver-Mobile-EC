import 'dart:typed_data';

import '../../core/utils/pdf_writer.dart';

/// Monthly earnings statement, composed once and rendered as the on-screen
/// paper preview, the PDF and copied text. Pure Dart (no Flutter).
class StatementDoc {
  const StatementDoc({
    required this.month,
    required this.period,
    required this.driver,
    required this.driverId,
    required this.account,
    required this.summary,
    required this.total,
    required this.payouts,
    required this.payoutTotal,
    required this.issued,
    required this.fileName,
  });

  /// "September 2026"
  final String month;

  /// "1–23 Sep 2026 · month to date"
  final String period;
  final String driver, driverId;

  /// "ABA Bank ••• 4821"
  final String account;

  /// Label → value (deliveries, active days, earnings parts…).
  final List<(String, String)> summary;

  /// ("Total earned", "$612.40")
  final (String, String) total;

  /// Payout rows: (date, description, reference, amount).
  final List<(String, String, String, String)> payouts;

  /// ("Paid to you", "$540.40")
  final (String, String) payoutTotal;

  /// "28 Oct 2026, 09:41"
  final String issued;

  /// "RedAnt_Statement_2026-09.pdf"
  final String fileName;

  static const company = 'Red Ant Express Co., Ltd.';
  static const address = 'Phnom Penh, Cambodia';

  String toText() {
    final b = StringBuffer()
      ..writeln('Red Ant · Earnings statement · $month')
      ..writeln(period)
      ..writeln('Driver: $driver ($driverId) · Payout account: $account')
      ..writeln();
    for (final (l, v) in summary) {
      b.writeln('$l: $v');
    }
    b
      ..writeln('${total.$1}: ${total.$2}')
      ..writeln()
      ..writeln('Payouts');
    for (final (d, what, ref, amt) in payouts) {
      b.writeln('$d · $what · $ref · $amt');
    }
    b
      ..writeln('${payoutTotal.$1}: ${payoutTotal.$2}')
      ..writeln()
      ..writeln('$company · Issued $issued');
    return b.toString().trimRight();
  }

  /// One A4 page (English — the built-in PDF fonts are Latin only).
  Uint8List toPdf() {
    final p = PdfPage(width: 595, height: 842);
    const ink = 0x0F172A, muted = 0x64748B, red = 0xDC2626, line = 0xE2E8F0, band = 0xF1F5F9;
    const l = 48.0, r = 547.0;

    p.rect(0, 0, p.width, 78, red);
    // Logo tile + wordmark, as on the in-app statement header.
    p.logoTile(l, 19, 40);
    p.text(l + 52, 38, 'RED ANT', font: PdfPage.bold, size: 20, rgb: 0xFFFFFF);
    p.text(l + 52, 54, 'Red Ant Express', size: 9, rgb: 0xFEE2E2);
    p.textRight(r, 38, 'EARNINGS STATEMENT', font: PdfPage.bold, size: 12, rgb: 0xFFFFFF);
    p.textRight(r, 56, month, size: 10, rgb: 0xFEE2E2);

    var y = 112.0;
    p.text(l, y, period, size: 10, rgb: muted);
    y += 26;
    // Driver box.
    p.rect(l, y - 14, r - l, 46, band);
    p.text(l + 12, y + 2, 'DRIVER', font: PdfPage.bold, size: 7.5, rgb: muted);
    p.text(l + 12, y + 18, '$driver  ($driverId)', font: PdfPage.bold, size: 10.5, rgb: ink);
    p.text(300, y + 2, 'PAYOUT ACCOUNT', font: PdfPage.bold, size: 7.5, rgb: muted);
    p.text(300, y + 18, account, size: 10.5, rgb: ink);

    // Summary.
    y += 62;
    p.text(l, y, 'SUMMARY', font: PdfPage.bold, size: 8, rgb: muted);
    for (final (k, v) in summary) {
      y += 19;
      p.text(l, y, k, size: 10, rgb: muted);
      p.textRight(r, y, v, size: 10, rgb: ink);
    }
    y += 10;
    p.line(l, y, r, y, ink, width: 1);
    y += 20;
    p.text(l, y, total.$1, font: PdfPage.bold, size: 12, rgb: ink);
    p.textRight(r, y, total.$2, font: PdfPage.bold, size: 12, rgb: ink);

    // Payouts table.
    y += 38;
    p.text(l, y, 'PAYOUTS THIS MONTH', font: PdfPage.bold, size: 8, rgb: muted);
    y += 10;
    p.rect(l, y, r - l, 20, band);
    p.text(l + 8, y + 14, 'Date', font: PdfPage.bold, size: 8.5, rgb: muted);
    p.text(140, y + 14, 'Description', font: PdfPage.bold, size: 8.5, rgb: muted);
    p.text(330, y + 14, 'Reference', font: PdfPage.bold, size: 8.5, rgb: muted);
    p.textRight(r - 8, y + 14, 'Amount', font: PdfPage.bold, size: 8.5, rgb: muted);
    y += 20;
    for (final (d, what, ref, amt) in payouts) {
      y += 18;
      p.text(l + 8, y, d, size: 9.5, rgb: ink);
      p.text(140, y, what, size: 9.5, rgb: ink);
      p.text(330, y, ref, font: PdfPage.courier, size: 8.5, rgb: muted);
      p.textRight(r - 8, y, amt, size: 9.5, rgb: amt.startsWith('-') || amt.startsWith('−') ? red : ink);
      y += 7;
      p.line(l, y, r, y, line, width: 0.5);
    }
    y += 18;
    p.text(l + 8, y, payoutTotal.$1, font: PdfPage.bold, size: 10.5, rgb: ink);
    p.textRight(r - 8, y, payoutTotal.$2, font: PdfPage.bold, size: 10.5, rgb: ink);

    final f = p.height - 70;
    p.line(l, f, r, f, line);
    p.text(l, f + 18, '$company · $address', font: PdfPage.bold, size: 8.5, rgb: ink);
    p.text(l, f + 32, 'Issued $issued · Computer-generated statement - valid without a signature.', size: 8, rgb: muted);
    p.text(l, f + 45, 'Questions about your earnings? Contact support in the Red Ant Driver app.', size: 8, rgb: muted);
    return p.bytes(title: 'Earnings statement $month');
  }
}
