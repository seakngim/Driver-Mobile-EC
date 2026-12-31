import 'dart:convert';
import 'dart:typed_data';

import '../../core/utils/pdf_writer.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import 'earnings_data.dart';

/// Earnings reports (E1s · E2s · E3s) as real files: a PDF (A4, as many
/// pages as needed) and a CSV that opens in Excel. Built from the same
/// numbers the Earnings screens show. English only — the built-in PDF fonts
/// are Latin, and CSV columns stay stable for spreadsheets.

enum ColKind { text, integer, money, km }

class ReportCol {
  const ReportCol(this.title, this.kind, this.width);
  final String title;
  final ColKind kind;

  /// Share of the table width (the columns of a table add up to 1).
  final double width;
}

class ReportTable {
  const ReportTable(this.title, this.cols, this.rows, {this.totals});
  final String title;
  final List<ReportCol> cols;

  /// Cells: String for text, int / double for numbers (formatted per column).
  final List<List<Object>> rows;
  final List<Object>? totals;
}

class EarningsReport {
  EarningsReport({
    required this.kind,
    required this.period,
    required this.fileStem,
    required this.summary,
    required this.total,
    required this.tables,
  });

  /// "Daily" · "Weekly" · "Monthly"
  final String kind;

  /// "14 – 20 Sep 2026"
  final String period;

  /// "RedAnt_Earnings_2026-W38"
  final String fileStem;

  /// Key figures (empty when the summary isn't included).
  final List<(String, String)> summary;
  final (String, String) total;
  final List<ReportTable> tables;

  String get pdfName => '$fileStem.pdf';
  String get csvName => '$fileStem.csv';

  static String get _issued {
    final n = DateTime.now();
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${n.day} ${m[n.month - 1]} ${n.year}, ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  // ── Builders ────────────────────────────────────────────────────
  /// E1s "Today" (or a past day): delivery list · hourly breakdown · cash.
  factory EarningsReport.day(DaySummary d, {bool deliveries = true, bool hourly = true, bool cash = true}) {
    final p = d.day.split(' ');
    const months = {'Aug': '08', 'Sep': '09', 'Oct': '10'};
    final iso = '2026-${months[p[2]] ?? '09'}-${p[1].padLeft(2, '0')}';
    return EarningsReport(
      kind: 'Daily',
      period: '${d.day} 2026${d.isToday ? ' · so far today' : ''}',
      fileStem: 'RedAnt_Earnings_$iso',
      summary: [
        ('Deliveries', '${d.deliveries}'),
        ('Online time', hmMin(d.onlineMin)),
        ('Delivery fees', money(d.fees)),
        ('Tips (${d.tipCount})', money(d.tips)),
        ('Peak & trip bonus', money(d.bonus)),
        ('Cash collected', money(d.cash)),
      ],
      total: ('Total earned', money(d.total)),
      tables: [
        if (deliveries) _deliveryTable([for (final t in d.trips.reversed) _Trip.real(t)]),
        if (hourly)
          ReportTable(
            'Hourly breakdown',
            const [ReportCol('Hour', ColKind.text, 0.5), ReportCol('Deliveries', ColKind.integer, 0.25), ReportCol('Earnings (USD)', ColKind.money, 0.25)],
            [
              for (var i = 0; i < 8; i++)
                [
                  '${(d.firstHour + i).toString().padLeft(2, '0')}:00–${(d.firstHour + i + 1).toString().padLeft(2, '0')}:00',
                  d.trips.where((t) => int.parse(t.time.split(':').first) == d.firstHour + i).length,
                  d.hourly[i],
                ],
            ],
            totals: ['Total', d.deliveries, d.total],
          ),
        if (cash)
          ReportTable(
            'Cash collected',
            const [
              ReportCol('Time', ColKind.text, 0.14),
              ReportCol('Order', ColKind.text, 0.18),
              ReportCol('Route', ColKind.text, 0.48),
              ReportCol('Cash (USD)', ColKind.money, 0.2),
            ],
            [
              for (final t in d.trips.reversed.where((t) => t.cash)) [t.time, t.id, '${t.store} -> ${t.dropoff}', cashCollected(t)],
            ],
            totals: ['Total', '${d.cashOrders} orders', '', d.trips.where((t) => t.cash).fold<double>(0.0, (a, t) => a + cashCollected(t))],
          ),
      ],
    );
  }

  /// E2s: daily summary · delivery list · payout details.
  factory EarningsReport.week(WeekData w, {bool daily = true, bool deliveries = true, bool payouts = true}) {
    final trips = <_Trip>[
      for (var i = 0; i < 7; i++) ..._tripsFor(w.dayLabel(i), w.deliveries[i], w.earnings[i], w.minutes[i]),
    ];
    final paid = EarningsState.instance.payouts.where((e) => e.kind == PayoutKind.weekly && e.period == w.range).toList();
    return EarningsReport(
      kind: 'Weekly',
      period: '${w.label}${w.inProgress ? ' · week to date' : ''}',
      fileStem: 'RedAnt_Earnings_2026-W${w.number}',
      summary: [
        ('Deliveries', '${w.deliveryCount}'),
        ('Online time', hmMin(w.onlineMin)),
        ('Active days', '${w.activeDays} of 7'),
        ('Delivery fees', money(w.fees)),
        ('Tips (${w.tipCount})', money(w.tips)),
        ('Bonuses', money(w.bonuses)),
        ('Cash collected (${w.cashOrders} orders)', money(w.cashCollected)),
        ('On-time rate', '${w.onTimeRate}%'),
      ],
      total: ('Total earned', money(w.total)),
      tables: [
        if (daily)
          ReportTable(
            'Daily summary',
            const [
              ReportCol('Day', ColKind.text, 0.34),
              ReportCol('Deliveries', ColKind.integer, 0.2),
              ReportCol('Online', ColKind.text, 0.2),
              ReportCol('Earnings (USD)', ColKind.money, 0.26),
            ],
            [for (var i = 0; i < 7; i++) [w.dayLabel(i), w.deliveries[i], hmMin(w.minutes[i]), w.earnings[i]]],
            totals: ['Total', w.deliveryCount, hmMin(w.onlineMin), w.total],
          ),
        if (deliveries) _deliveryTable(trips),
        if (payouts) _payoutTable(paid, pending: w.paidOn == null ? (nextPayoutDate, w.total) : null),
      ],
    );
  }

  /// E3s: monthly summary · daily earnings · delivery list · payouts.
  factory EarningsReport.month(MonthData m, {bool summary = true, bool daily = true, bool deliveries = true, bool payouts = false}) {
    String dayLabel(int day) => '${weekdays[(m.firstWeekday + day - 1) % 7]} $day ${m.short}';
    final best = m.bestDay;
    final mm = (const {'August': '08', 'September': '09', 'October': '10'})[m.name] ?? '09';
    final group = '${m.name.toUpperCase()} ${m.year}';
    return EarningsReport(
      kind: 'Monthly',
      period: '1 – ${m.daysSoFar} ${m.short} ${m.year}${m.daysSoFar < m.length ? ' · month to date' : ''}',
      fileStem: 'RedAnt_Earnings_${m.year}-$mm',
      summary: summary
          ? [
              ('Deliveries', '${m.deliveryCount}'),
              ('Days worked', '${m.activeDays} of ${m.daysSoFar}'),
              ('Average per day worked', money(m.avgPerActiveDay)),
              ('Best day', '${dayLabel(best)} · ${money(m.earnings[best - 1])}'),
              ('On-time rate', '${m.onTimeRate}%'),
            ]
          : const [],
      total: ('Total earned', money(m.total)),
      tables: [
        if (daily)
          ReportTable(
            'Daily earnings',
            const [ReportCol('Day', ColKind.text, 0.5), ReportCol('Deliveries', ColKind.integer, 0.22), ReportCol('Earnings (USD)', ColKind.money, 0.28)],
            [
              for (var d = 1; d <= m.daysSoFar; d++)
                if (m.earnings[d - 1] > 0) [dayLabel(d), m.deliveries[d - 1], m.earnings[d - 1]],
            ],
            totals: ['Total', m.deliveryCount, m.total],
          ),
        if (deliveries)
          _deliveryTable([
            for (var d = 1; d <= m.daysSoFar; d++)
              if (m.earnings[d - 1] > 0) ..._tripsFor(dayLabel(d), m.deliveries[d - 1], m.earnings[d - 1], m.deliveries[d - 1] * 22),
          ]),
        if (payouts) _payoutTable(EarningsState.instance.payouts.where((e) => e.group == group).toList()),
      ],
    );
  }

  static ReportTable _deliveryTable(List<_Trip> trips) => ReportTable(
        'Delivery list',
        const [
          ReportCol('Date', ColKind.text, 0.13),
          ReportCol('Time', ColKind.text, 0.08),
          ReportCol('Order', ColKind.text, 0.12),
          ReportCol('Route', ColKind.text, 0.38),
          ReportCol('Km', ColKind.km, 0.08),
          ReportCol('Paid', ColKind.text, 0.09),
          ReportCol('Pay (USD)', ColKind.money, 0.12),
        ],
        [for (final t in trips) [t.day, t.time, t.id, '${t.store} -> ${t.dropoff}', t.km, t.cash ? 'Cash' : 'Online', t.pay]],
        totals: ['Total', '', '${trips.length} orders', '', trips.fold<double>(0.0, (a, t) => a + t.km), '', trips.fold<double>(0.0, (a, t) => a + t.pay)],
      );

  static ReportTable _payoutTable(List<PayoutEntry> list, {(String, double)? pending}) => ReportTable(
        'Payout details',
        const [
          ReportCol('Date', ColKind.text, 0.16),
          ReportCol('Description', ColKind.text, 0.34),
          ReportCol('Reference', ColKind.text, 0.24),
          ReportCol('Amount (USD)', ColKind.money, 0.26),
        ],
        [
          for (final e in list)
            [
              e.date,
              switch (e.kind) {
                PayoutKind.weekly => 'Weekly payout · ${e.period} · ${e.method}',
                PayoutKind.cashOut => 'Instant cash-out · ${e.method}',
                PayoutKind.settled => 'Cash returned · ${e.paidWith}',
              },
              e.ref,
              e.signed,
            ],
          if (pending != null) [pending.$1, 'Scheduled payout · ${EarningsState.instance.payoutMethod.long}', 'pending', pending.$2],
        ],
      );

  // ── CSV ─────────────────────────────────────────────────────────
  /// UTF-8 with BOM so Excel shows "•" / "–" correctly. Money columns are
  /// plain numbers (no "$") so they can be summed.
  Uint8List toCsv() {
    String q(Object v) {
      final s = v is double ? v.toStringAsFixed(2) : '$v';
      return RegExp(r'[",\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
    }

    final b = StringBuffer()
      ..writeln(q('Red Ant Express · $kind earnings report'))
      ..writeln('Driver,${q('${Mock.driverName} (${Mock.driverId})')}')
      ..writeln('Period,${q(period)}')
      ..writeln('Payout account,${q(EarningsState.instance.payoutMethod.long)}')
      ..writeln('Generated,${q(_issued)}')
      ..writeln();
    if (summary.isNotEmpty) {
      b.writeln('Summary');
      for (final (k, v) in summary) {
        b.writeln('${q(k)},${q(v)}');
      }
    }
    b
      ..writeln('${q(total.$1)},${q(total.$2)}')
      ..writeln();
    for (final t in tables) {
      b
        ..writeln(q(t.title))
        ..writeln(t.cols.map((c) => q(c.title)).join(','));
      for (final r in t.rows) {
        b.writeln([for (var i = 0; i < r.length; i++) q(_csvCell(r[i], t.cols[i].kind))].join(','));
      }
      final tot = t.totals;
      if (tot != null) b.writeln([for (var i = 0; i < tot.length; i++) q(_csvCell(tot[i], t.cols[i].kind))].join(','));
      b.writeln();
    }
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(b.toString().replaceAll('\n', '\r\n'))]);
  }

  static Object _csvCell(Object v, ColKind k) => switch (k) {
        ColKind.money when v is num => v.toDouble(),
        ColKind.km when v is num => v.toStringAsFixed(1),
        _ => v,
      };

  static String _pdfCell(Object v, ColKind k) => switch (k) {
        ColKind.money when v is num => money(v.toDouble()),
        ColKind.km when v is num => v.toStringAsFixed(1),
        _ => '$v',
      };

  // ── PDF ─────────────────────────────────────────────────────────
  Uint8List toPdf() {
    const ink = 0x0F172A, muted = 0x64748B, red = 0xDC2626, line = 0xE2E8F0, band = 0xF1F5F9;
    const l = 48.0, r = 547.0, bottom = 772.0;
    final pages = <PdfPage>[];
    late PdfPage p;
    var y = 0.0;

    void newPage() {
      p = PdfPage(width: 595, height: 842);
      pages.add(p);
      if (pages.length == 1) {
        p.rect(0, 0, p.width, 78, red);
        p.logoTile(l, 19, 40);
        p.text(l + 52, 38, 'RED ANT', font: PdfPage.bold, size: 20, rgb: 0xFFFFFF);
        p.text(l + 52, 54, 'Red Ant Express', size: 9, rgb: 0xFEE2E2);
        p.textRight(r, 38, 'EARNINGS REPORT', font: PdfPage.bold, size: 12, rgb: 0xFFFFFF);
        p.textRight(r, 56, kind.toUpperCase(), size: 10, rgb: 0xFEE2E2);
        y = 104;
      } else {
        p.text(l, 40, 'RED ANT · Earnings report', font: PdfPage.bold, size: 9, rgb: red);
        p.textRight(r, 40, period, size: 9, rgb: muted);
        p.line(l, 48, r, 48, line);
        y = 70;
      }
    }

    void ensure(double h) {
      if (y + h > bottom) newPage();
    }

    newPage();
    p.text(l, y, period, size: 10, rgb: muted);
    y += 24;
    p.rect(l, y - 14, r - l, 46, band);
    p.text(l + 12, y + 2, 'DRIVER', font: PdfPage.bold, size: 7.5, rgb: muted);
    p.text(l + 12, y + 18, '${Mock.driverName}  (${Mock.driverId})', font: PdfPage.bold, size: 10.5, rgb: ink);
    p.text(300, y + 2, 'PAYOUT ACCOUNT', font: PdfPage.bold, size: 7.5, rgb: muted);
    p.text(300, y + 18, EarningsState.instance.payoutMethod.long, size: 10.5, rgb: ink);
    y += 54;

    if (summary.isNotEmpty) {
      p.text(l, y, 'SUMMARY', font: PdfPage.bold, size: 8, rgb: muted);
      for (final (k, v) in summary) {
        y += 18;
        p.text(l, y, k, size: 10, rgb: muted);
        p.textRight(r, y, v, size: 10, rgb: ink);
      }
      y += 10;
    }
    p.line(l, y, r, y, ink, width: 1);
    y += 20;
    p.text(l, y, total.$1, font: PdfPage.bold, size: 12, rgb: ink);
    p.textRight(r, y, total.$2, font: PdfPage.bold, size: 12, rgb: ink);
    y += 18;

    for (final t in tables) {
      final xs = <double>[];
      var x = l;
      for (final c in t.cols) {
        xs.add(x);
        x += c.width * (r - l);
      }
      double colRight(int i) => (i + 1 < xs.length ? xs[i + 1] : r) - 6;
      bool rightAligned(ColKind k) => k != ColKind.text;

      void header() {
        p.rect(l, y, r - l, 20, band);
        for (var i = 0; i < t.cols.length; i++) {
          final c = t.cols[i];
          rightAligned(c.kind)
              ? p.textRight(colRight(i), y + 14, c.title, font: PdfPage.bold, size: 8, rgb: muted)
              : p.text(xs[i] + 6, y + 14, c.title, font: PdfPage.bold, size: 8, rgb: muted);
        }
        y += 20;
      }

      void row(List<Object> cells, {bool bold = false}) {
        y += 15;
        for (var i = 0; i < cells.length; i++) {
          final c = t.cols[i];
          final font = bold ? PdfPage.bold : PdfPage.helvetica;
          var s = _pdfCell(cells[i], c.kind);
          final max = colRight(i) - xs[i] - 6;
          while (s.length > 1 && PdfPage.textWidth(s, font: font, size: 8.5) > max) {
            s = '${s.substring(0, s.length - 2)}…';
          }
          final neg = cells[i] is num && (cells[i] as num) < 0;
          final color = neg ? red : ink;
          rightAligned(c.kind)
              ? p.textRight(colRight(i), y, s, font: font, size: 8.5, rgb: color)
              : p.text(xs[i] + 6, y, s, font: font, size: 8.5, rgb: color);
        }
        y += 6;
        p.line(l, y, r, y, line, width: 0.5);
      }

      y += 20;
      ensure(60);
      p.text(l, y, t.title.toUpperCase(), font: PdfPage.bold, size: 8, rgb: muted);
      y += 8;
      header();
      if (t.rows.isEmpty) {
        y += 15;
        p.text(l + 6, y, 'Nothing in this period.', size: 8.5, rgb: muted);
        y += 6;
      }
      for (final cells in t.rows) {
        if (y + 21 > bottom) {
          newPage();
          p.text(l, y, '${t.title.toUpperCase()} (continued)', font: PdfPage.bold, size: 8, rgb: muted);
          y += 8;
          header();
        }
        row(cells);
      }
      final tot = t.totals;
      if (tot != null) {
        ensure(21);
        row(tot, bold: true);
      }
    }

    // Footer on every page, now that the page count is known.
    final issued = _issued;
    for (var i = 0; i < pages.length; i++) {
      final q = pages[i];
      const f = 842.0 - 50;
      q.line(l, f, r, f, line);
      q.text(l, f + 16, 'Red Ant Express Co., Ltd. · Phnom Penh, Cambodia', font: PdfPage.bold, size: 8, rgb: ink);
      q.text(l, f + 29, 'Issued $issued · Computer-generated report - valid without a signature.', size: 7.5, rgb: muted);
      q.textRight(r, f + 16, 'Page ${i + 1} of ${pages.length}', size: 8, rgb: muted);
    }
    return pdfDocument(pages, title: '$kind earnings report · $period');
  }
}

// ── Delivery rows ──────────────────────────────────────────────────
class _Trip {
  const _Trip(this.day, this.time, this.id, this.store, this.dropoff, this.km, this.cash, this.pay);
  _Trip.real(CompletedDelivery c) : this(c.day, c.time, c.id, c.store, c.dropoff, c.km, c.cash, c.total);
  final String day, time, id, store, dropoff;
  final double km, pay;
  final bool cash;
}

const _stores = ['Hera Co. Bakery', 'Lucky Supermarket', 'Brown Coffee', 'Aeon Mall 1', 'Kiwi Bakery', 'Pizza Company', 'Lucky Burger', 'Tous les Jours'];
const _areas = ['BKK1', 'BKK3', 'Toul Kork', 'Daun Penh', 'Sen Sok', 'Tuol Tumpung', 'Chamkarmon', '7 Makara'];

/// A day's deliveries: the real trips when the app has them (this week),
/// otherwise [n] rows that add up exactly to that day's [earnings]
/// (same numbers every time — seeded by the date).
List<_Trip> _tripsFor(String day, int n, double earnings, int onlineMin) {
  final real = DriverStore.instance.completed.where((c) => c.day == day).toList();
  if (real.isNotEmpty) return [for (final c in real.reversed) _Trip.real(c)];
  if (n <= 0) return const [];
  final seed = day.codeUnits.fold(7, (a, c) => (a * 31 + c) % 100003);
  final weights = [for (var i = 0; i < n; i++) 0.85 + ((seed + i * 37) % 31) / 100];
  final sum = weights.fold(0.0, (a, b) => a + b);
  final cents = [for (final w in weights) (w / sum * earnings * 100).floor()];
  cents[n - 1] += (earnings * 100).round() - cents.fold(0, (a, b) => a + b); // exact total
  final step = (onlineMin / n).clamp(12, 60).round();
  return [
    for (var i = 0; i < n; i++)
      () {
        final m = 7 * 60 + 30 + i * step;
        final k = (seed + i * 13) % 97;
        return _Trip(
          day,
          '${(m ~/ 60 % 24).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
          'RA-4${(6000 + (seed + i * 211) % 3999).toString()}',
          _stores[(seed + i) % _stores.length],
          _areas[(seed + i * 3) % _areas.length],
          1.2 + (k % 45) / 10,
          k % 4 == 0,
          cents[i] / 100,
        );
      }(),
  ];
}
