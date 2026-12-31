import 'dart:typed_data';

import '../../core/utils/pdf_writer.dart';

/// One receipt, composed once and rendered three ways: the on-screen paper
/// preview, the PDF and the copied text — so they can't drift apart.
/// Pure Dart (no Flutter) so it can be checked from the command line.
class ReceiptDoc {
  const ReceiptDoc({
    required this.title,
    required this.number,
    required this.amount,
    required this.status,
    required this.caption,
    required this.driver,
    required this.driverId,
    required this.details,
    required this.lines,
    required this.total,
    required this.issued,
    required this.fileName,
  });

  /// "Payout receipt"
  final String title;

  /// "PO-2026-0922-4821"
  final String number;

  /// "$214.60"
  final String amount;

  /// "PAID" / "SETTLED"
  final String status;

  /// "Sent to ABA Bank ••• 4821 · Tue 22 Sep 2026, 09:02"
  final String caption;
  final String driver, driverId;

  /// Label → value (left-aligned values).
  final List<(String, String)> details;

  /// Money lines: label → amount text (right-aligned).
  final List<(String, String)> lines;

  /// Last, bold line: label → amount.
  final (String, String) total;

  /// "23 Sep 2026, 09:41"
  final String issued;

  /// "RedAnt_Receipt_PO-2026-0922-4821.pdf"
  final String fileName;

  static const company = 'Red Ant Express Co., Ltd.';
  static const address = 'Phnom Penh, Cambodia';
  static const legal = 'Computer-generated receipt - valid without a signature.';
  static const help = 'Questions about this payout? Contact support in the Red Ant Driver app.';

  /// Plain text for copying / pasting into a chat.
  String toText() {
    final b = StringBuffer()
      ..writeln('$title · $number')
      ..writeln('$amount · $status')
      ..writeln(caption)
      ..writeln()
      ..writeln('Driver: $driver ($driverId)');
    for (final (l, v) in details) {
      b.writeln('$l: $v');
    }
    b.writeln();
    for (final (l, v) in lines) {
      b.writeln('$l: $v');
    }
    b
      ..writeln('${total.$1}: ${total.$2}')
      ..writeln()
      ..writeln('$company · Issued $issued');
    return b.toString().trimRight();
  }

  /// A5 PDF (English — the built-in PDF fonts are Latin only).
  Uint8List toPdf() {
    final p = PdfPage();
    const ink = 0x0F172A, muted = 0x64748B, red = 0xDC2626, line = 0xE2E8F0, green = 0x16A34A;
    const l = 36.0, r = 384.0;

    // Header band.
    p.rect(0, 0, p.width, 64, red);
    // Logo tile + wordmark, as on the in-app receipt header.
    p.logoTile(l, 15, 34);
    p.text(l + 44, 31, 'RED ANT', font: PdfPage.bold, size: 16, rgb: 0xFFFFFF);
    p.text(l + 44, 46, 'Red Ant Express', size: 8, rgb: 0xFEE2E2);
    p.textRight(r, 32, title.toUpperCase(), font: PdfPage.bold, size: 10, rgb: 0xFFFFFF);
    p.textRight(r, 47, number, font: PdfPage.courier, size: 9, rgb: 0xFEE2E2);

    // Amount.
    var y = 112.0;
    p.textCenter(p.width / 2, y, amount, font: PdfPage.bold, size: 30, rgb: ink);
    y += 22;
    final sw = PdfPage.textWidth(status, font: PdfPage.bold, size: 8) + 16;
    p.rect(p.width / 2 - sw / 2, y - 10, sw, 14, status == 'SETTLED' ? 0xFEF3C7 : 0xDCFCE7);
    p.textCenter(p.width / 2, y, status, font: PdfPage.bold, size: 8, rgb: status == 'SETTLED' ? 0xB45309 : green);
    y += 18;
    p.textCenter(p.width / 2, y, caption, size: 8.5, rgb: muted);
    y += 18;
    p.line(l, y, r, y, line, dashed: true);

    // Details.
    y += 20;
    p.text(l, y, 'DETAILS', font: PdfPage.bold, size: 7.5, rgb: muted);
    for (final (k, v) in [('Driver', '$driver ($driverId)'), ...details]) {
      y += 17;
      p.text(l, y, k, size: 9.5, rgb: muted);
      p.text(150, y, v, font: k == 'Reference' ? PdfPage.courier : PdfPage.helvetica, size: 9.5, rgb: ink);
    }
    y += 14;
    p.line(l, y, r, y, line, dashed: true);

    // Money.
    y += 20;
    p.text(l, y, 'BREAKDOWN', font: PdfPage.bold, size: 7.5, rgb: muted);
    for (final (k, v) in lines) {
      y += 17;
      p.text(l, y, k, size: 9.5, rgb: muted);
      p.textRight(r, y, v, size: 9.5, rgb: v.startsWith('-') || v.startsWith('−') ? red : ink);
    }
    y += 10;
    p.line(l, y, r, y, ink, width: 1);
    y += 18;
    p.text(l, y, total.$1, font: PdfPage.bold, size: 11, rgb: ink);
    p.textRight(r, y, total.$2, font: PdfPage.bold, size: 11, rgb: ink);

    // Footer.
    final f = p.height - 64;
    p.line(l, f, r, f, line);
    p.text(l, f + 16, '$company · $address', font: PdfPage.bold, size: 8, rgb: ink);
    p.text(l, f + 29, 'Issued $issued · $legal', size: 7.5, rgb: muted);
    p.text(l, f + 41, help, size: 7.5, rgb: muted);
    return p.bytes(title: '$title $number');
  }
}
