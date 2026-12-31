import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import 'deliveries_screen.dart';
import 'earnings_data.dart';
import 'earnings_screen.dart' show deliveriesText;
import 'earnings_widgets.dart';

/// Stat-tile detail screens: E1d distance · E1t online time · E1h per online
/// hour (one day) and E2d deliveries · E2t online time · E2h per hour · E2o
/// on-time rate (one week).

// ── Shared layout ──────────────────────────────────────────────────────────
class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bgMuted,
    appBar: AppTopBar(title),
    body: ListenableBuilder(
      listenable: earningsListenable,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 14), c],
        ],
      ),
    ),
  );
}

/// Top card: icon tile + period (+ change pill), big value + unit, sub line.
class _MetricHero extends StatelessWidget {
  const _MetricHero({
    required this.icon,
    required this.fg,
    required this.bg,
    required this.period,
    required this.value,
    required this.sub,
    this.unit,
    this.pill,
  });
  final IconData icon;
  final Color fg, bg;
  final String period, value, sub;
  final String? unit;
  final Widget? pill;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconTile(icon, fg: fg, bg: bg, size: 40, iconSize: 22, radius: 12),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                period,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(color: AppColors.textSecondary),
              ),
            ),
            ?pill,
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: AppText.display.copyWith(fontSize: 42, letterSpacing: -1.2)),
              ),
            ),
            if (unit != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  unit!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.h3.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(sub, style: AppText.caption.copyWith(fontSize: 13)),
      ],
    ),
  );
}

String _dayPeriod(BuildContext context, DaySummary d) => d.isToday ? trn(context, 'Today · {date}', {'date': d.day}) : d.day;

DaySummary _findDay(String day) => earningDays().firstWhere((d) => d.day == day, orElse: () => earningDays().first);

// ── E1d · Distance ─────────────────────────────────────────────────────────
class DayDistanceScreen extends StatelessWidget {
  const DayDistanceScreen({super.key, required this.day});
  final String day;

  @override
  Widget build(BuildContext context) => _DetailScaffold(title: 'Distance', children: _children(context));

  List<Widget> _children(BuildContext context) {
    final d = _findDay(day);
    final trips = d.trips.reversed.toList(); // oldest first
    final longest = trips.isEmpty ? 0.0 : trips.map((t) => t.km).reduce((a, b) => a > b ? a : b);
    final ridden = d.km + d.toPickupsKm;
    final litres = ridden * 0.0296;
    return [
      _MetricHero(
        icon: Icons.route_outlined,
        fg: AppColors.violet,
        bg: AppColors.violetBg,
        period: _dayPeriod(context, d),
        value: d.km.toStringAsFixed(1),
        unit: 'km',
        sub: trn(context, 'Delivery distance across {n} deliveries (pickup → drop-off).', {'n': trips.length}),
      ),
      MiniStatRow([
        MiniStat(km(trips.isEmpty ? 0 : d.km / trips.length), 'Avg / delivery'),
        MiniStat(km(longest), 'Longest'),
        MiniStat(km(d.toPickupsKm), 'To pickups'),
      ]),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Overline('By delivery', padding: EdgeInsets.fromLTRB(2, 0, 2, 8)),
          AppCard(
            child: Column(
              children: [
                for (final (i, t) in trips.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(t.time, style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('${t.store} → ${t.dropoff}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label),
                      ),
                      const SizedBox(width: 8),
                      Text(km(t.km), style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  HBar(fraction: longest == 0 ? 0 : t.km / longest, color: t.km == longest ? AppColors.actionPrimary : AppColors.textSecondary),
                ],
              ],
            ),
          ),
        ],
      ),
      KVCard([
        KV('Delivery distance', km(d.km)),
        KV('Riding to pickups', km(d.toPickupsKm)),
        KV(d.isToday ? 'Total ridden today' : 'Total ridden', km(ridden), bold: true),
        KV('Fuel estimate', '≈ ${litres.toStringAsFixed(1)} L · ${money(litres * 1.29)}'),
      ]),
    ];
  }
}

// ── E1t · Online time ──────────────────────────────────────────────────────
class DayOnlineTimeScreen extends StatelessWidget {
  const DayOnlineTimeScreen({super.key, required this.day});
  final String day;

  /// Timeline pattern from Figma E1t: (kind, share of the online span).
  /// kind 0 delivering · 1 waiting · 2 at pickup · 3 break.
  static const _pattern = [(1, 0.05), (0, 0.23), (3, 0.035), (0, 0.13), (1, 0.045), (0, 0.235), (2, 0.02), (0, 0.2), (1, 0.055)];

  @override
  Widget build(BuildContext context) => _DetailScaffold(title: 'Online time', children: _children(context));

  List<Widget> _children(BuildContext context) {
    final d = _findDay(day);
    final total = d.onlineMin;
    final delivering = (total * 0.77).round();
    final waiting = (total * 0.155).round();
    final pickup = total - delivering - waiting;
    final pct = total == 0 ? 0 : (delivering / total * 100).round();
    final colors = [AppColors.success, AppColors.warning, AppColors.info, AppColors.borderStrong];
    final startH = int.parse(d.onlineFrom.split(':').first);
    final endH = int.parse(d.onlineTo.split(':').first) + 1;
    final hours = [for (var h = startH; h <= endH; h++) h];
    final segs = [
      for (final p in _pattern)
        if (p.$1 == 3 && d.breakMin == 0) (0, p.$2) else p,
    ];
    return [
      _MetricHero(
        icon: Icons.schedule_rounded,
        fg: AppColors.info,
        bg: AppColors.infoBg,
        period: _dayPeriod(context, d),
        value: hmMin(total),
        sub: d.breakMin > 0
            ? trn(context, 'Online {from} – {to}, plus a {n}-min break at {at}.', {'from': d.onlineFrom, 'to': d.onlineTo, 'n': d.breakMin, 'at': d.breakAt})
            : trn(context, 'Online {from} – {to}.', {'from': d.onlineFrom, 'to': d.onlineTo}),
      ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardTitle(d.isToday ? 'Today’s timeline' : 'Timeline'),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 18,
                child: Row(
                  children: [
                    for (final (i, s) in segs.indexed) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: (s.$2 * 1000).round(),
                        child: ColoredBox(color: colors[s.$1]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final h in hours.length > 5 ? [hours.first, hours[hours.length ~/ 2], hours.last] : hours)
                  Text('${h.toString().padLeft(2, '0')}:00', style: AppText.caption.copyWith(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final (i, l) in const ['Delivering', 'Waiting', 'At pickup', 'Break'].indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: colors[i], shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      T(l, style: AppText.caption.copyWith(color: AppColors.textBody)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
      KVCard([
        KV('Delivering', '${hmMin(delivering)} · $pct%', color: AppColors.success),
        KV('Waiting for orders', hmMin(waiting)),
        KV('At pickup', hmMin(pickup)),
        KV('Online total', hmMin(total), bold: true),
        KV('Break (not counted)', d.breakMin == 0 ? '—' : hmMin(d.breakMin), color: AppColors.textSecondary),
      ]),
      InfoAlert(
        trn(
          context,
          pct >= 65
              ? '{pct}% of your online time was spent delivering — above the 65% average in BKK1.'
              : '{pct}% of your online time was spent delivering — below the 65% average in BKK1.',
          {'pct': pct},
        ),
      ),
    ];
  }
}

// ── E1h · Earnings per hour ────────────────────────────────────────────────
class DayPerHourScreen extends StatelessWidget {
  const DayPerHourScreen({super.key, required this.day});
  final String day;

  @override
  Widget build(BuildContext context) => _DetailScaffold(title: 'Earnings per hour', children: _children(context));

  List<Widget> _children(BuildContext context) {
    final d = _findDay(day);
    final lastWeek = d.onlineMin == 0 ? 0.0 : d.lastWeekSameDay / (d.onlineMin / 60);
    final thisWeek = weeks[2].perHour;
    // Best day over this week and last week.
    var best = (label: '', v: 0.0);
    for (final w in [weeks[1], weeks[2]]) {
      for (var i = 0; i < 7; i++) {
        if (w.perHourOn(i) > best.v) best = (label: w.dayLabel(i), v: w.perHourOn(i));
      }
    }
    final rows = [
      (tr(context, d.isToday ? 'Today' : 'This day'), d.perHour, AppColors.actionPrimary),
      (trn(context, 'Last {day}', {'day': tr(context, weekdayOf(d.day))}), lastWeek, AppColors.textSecondary),
      (tr(context, 'This week avg'), thisWeek, AppColors.textSecondary),
      (trn(context, 'Best day · {date}', {'date': best.label}), best.v, AppColors.success),
    ];
    final maxV = rows.map((r) => r.$2).reduce((a, b) => a > b ? a : b);
    return [
      _MetricHero(
        icon: Icons.arrow_forward_rounded,
        fg: AppColors.success,
        bg: AppColors.successBg,
        period: _dayPeriod(context, d),
        pill: d.lastWeekSameDay == 0
            ? null
            : ChangePill(
                trn(context, '{pct} vs last {day}', {'pct': signedPct(d.vsPct), 'day': tr(context, weekdayOf(d.day))}),
                up: d.vsPct >= 0,
                onDark: false,
              ),
        value: money(d.perHour),
        unit: tr(context, '/ hour'),
        sub: trn(context, '{amount} earned ÷ {t} online.', {'amount': money(d.total), 't': hmMin(d.onlineMin)}),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Overline('Compare', padding: EdgeInsets.fromLTRB(2, 0, 2, 8)),
          AppCard(
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(r.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label),
                      ),
                      Text(money(r.$2), style: AppText.label.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  HBar(fraction: maxV == 0 ? 0 : r.$2 / maxV * 0.95, color: r.$3, height: 7),
                ],
              ],
            ),
          ),
        ],
      ),
      KVCard([
        KV('Delivery fees', money(d.fees)),
        KV('Tips', money(d.tips)),
        KV('Bonuses', money(d.bonus), color: AppColors.success),
        KV(d.isToday ? 'Earned today' : 'Earned', money(d.total), bold: true),
        KV('Online time', hmMin(d.onlineMin)),
        KV('Per online hour', money(d.perHour), color: AppColors.success, bold: true),
      ]),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Overline('Earn more per hour', padding: EdgeInsets.fromLTRB(2, 0, 2, 8)),
          AppCard(
            child: Column(
              children: [
                for (final (i, t) in const [
                  (Icons.local_fire_department_outlined, 'Lunch peak 11:00–13:00 pays about \$18/h in BKK1.'),
                  (Icons.location_on_outlined, 'Stay near Hot zones between trips to cut waiting time.'),
                  (Icons.emoji_events_outlined, 'Finish 4 trips 11:30–14:00 for a +\$1.50 bonus.'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    children: [
                      IconTile(t.$1, fg: AppColors.actionPrimary, bg: AppColors.actionPrimarySubtle, size: 34, iconSize: 18, radius: 10),
                      const SizedBox(width: 12),
                      Expanded(
                        child: T(t.$2, style: AppText.body.copyWith(color: AppColors.textPrimary)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ];
  }
}

// ── E2d · Deliveries this week ─────────────────────────────────────────────
WeekData? _prevWeek(WeekData w) {
  final i = weeks.indexOf(w);
  return i > 0 ? weeks[i - 1] : null;
}

int _best(List<num> v) {
  var b = 0;
  for (var i = 1; i < v.length; i++) {
    if (v[i] > v[b]) b = i;
  }
  return b;
}

String _hShort(int m) => '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';

class WeekDeliveriesScreen extends StatelessWidget {
  const WeekDeliveriesScreen({super.key, required this.week});
  final WeekData week;

  @override
  Widget build(BuildContext context) {
    final w = week;
    final prev = _prevWeek(w);
    final diff = prev == null ? null : w.deliveryCount - prev.deliveryCount;
    final best = _best(w.deliveries);
    final days = w.inProgress ? w.activeDays : 7;
    return _DetailScaffold(
      title: 'Deliveries',
      children: [
        _MetricHero(
          icon: Icons.inventory_2_outlined,
          fg: AppColors.actionPrimary,
          bg: AppColors.actionPrimarySubtle,
          period: w.label,
          pill: diff == null
              ? null
              : ChangePill(trn(context, '{n} vs prev. week', {'n': diff >= 0 ? '+$diff' : '−${diff.abs()}'}), up: diff >= 0, onDark: false),
          value: '${w.deliveryCount}',
          unit: tr(context, 'deliveries'),
          sub: trn(context, '{from} – {to} · {avg} per day on average.', {
            'from': w.dayLabel(0).split(' ').take(2).join(' '),
            'to': w.dayLabel(6),
            'avg': (w.deliveryCount / (days == 0 ? 1 : days)).toStringAsFixed(1),
          }),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('By day', trailing: trn(context, 'Best: {day} · {n}', {'day': tr(context, weekdays[best]), 'n': w.deliveries[best]})),
              const SizedBox(height: 12),
              BarChart(
                values: [for (final v in w.deliveries) v.toDouble()],
                labels: [for (final d in weekdays) tr(context, d)],
                highlight: best,
                topLabels: [for (final v in w.deliveries) '$v'],
                showAllTopLabels: true,
                height: 70,
              ),
            ],
          ),
        ),
        MiniStatRow([MiniStat('${w.food}', 'Food'), MiniStat('${w.mart}', 'Mart'), MiniStat('${w.parcels}', 'Parcels')]),
        KVCard([
          KV('Paid online', trn(context, '{n} orders', {'n': w.paidOnline})),
          KV(
            'Cash on delivery',
            trn(context, '{n} orders · {amount} collected', {'n': w.cashOrders, 'amount': money(w.cashCollected)}),
            color: AppColors.warning,
          ),
          if (w.cancelled > 0) KV('Cancelled by customer', trn(context, '{n} · paid {amount}', {'n': w.cancelled, 'amount': money(w.cancelledPaid)})),
        ]),
        AppButton(
          label: 'See all deliveries',
          type: ButtonType.secondary,
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CompletedDeliveriesScreen(initialTab: w.inProgress ? 1 : 2))),
        ),
      ],
    );
  }
}

// ── E2t · Online time this week ────────────────────────────────────────────
class WeekOnlineTimeScreen extends StatelessWidget {
  const WeekOnlineTimeScreen({super.key, required this.week});
  final WeekData week;

  @override
  Widget build(BuildContext context) {
    final w = week;
    final best = _best(w.minutes);
    final pct = w.onlineMin == 0 ? 0 : (w.delivering / w.onlineMin * 100).round();
    return _DetailScaffold(
      title: 'Online time',
      children: [
        _MetricHero(
          icon: Icons.schedule_rounded,
          fg: AppColors.info,
          bg: AppColors.infoBg,
          period: w.label,
          value: hmMin(w.onlineMin),
          sub: trn(context, '{n} days online · {t} per day on average.', {'n': w.activeDays, 't': hmMin(w.activeDays == 0 ? 0 : w.onlineMin ~/ w.activeDays)}),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('Hours by day', trailing: trn(context, 'Best: {day} · {n}', {'day': tr(context, weekdays[best]), 'n': hmMin(w.minutes[best])})),
              const SizedBox(height: 12),
              BarChart(
                values: [for (final v in w.minutes) v.toDouble()],
                labels: [for (final d in weekdays) tr(context, d)],
                highlight: best,
                topLabels: [for (final v in w.minutes) _hShort(v)],
                showAllTopLabels: true,
                height: 70,
              ),
            ],
          ),
        ),
        KVCard([
          KV('Delivering', '${hmMin(w.delivering)} · $pct%', color: AppColors.success),
          KV('Waiting for orders', hmMin(w.waiting)),
          KV('At pickup', hmMin(w.atPickup)),
          KV('Online total', hmMin(w.onlineMin), bold: true),
          KV('Breaks (not counted)', hmMin(w.breaks), color: AppColors.textSecondary),
        ]),
        InfoAlert(tr(context, 'Your busiest hours were 11:00–13:00 and 17:00–19:00. Being online then cuts waiting time.')),
      ],
    );
  }
}

// ── E2h · Per online hour this week ────────────────────────────────────────
class WeekPerHourScreen extends StatelessWidget {
  const WeekPerHourScreen({super.key, required this.week});
  final WeekData week;

  @override
  Widget build(BuildContext context) {
    final w = week;
    final prev = _prevWeek(w);
    final pct = prev == null ? null : ((w.perHour / prev.perHour - 1) * 100).round();
    final per = [for (var i = 0; i < 7; i++) w.perHourOn(i)];
    final best = _best(per);
    return _DetailScaffold(
      title: 'Earnings per hour',
      children: [
        _MetricHero(
          icon: Icons.arrow_forward_rounded,
          fg: AppColors.success,
          bg: AppColors.successBg,
          period: w.label,
          pill: pct == null ? null : ChangePill(trn(context, '{pct} vs prev. week', {'pct': signedPct(pct)}), up: pct >= 0, onDark: false),
          value: money(w.perHour),
          unit: tr(context, '/ hour'),
          sub: trn(context, '{amount} earned ÷ {t} online.', {'amount': money(w.total), 't': hmMin(w.onlineMin)}),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('By day', trailing: trn(context, 'Best: {day} · {n}', {'day': tr(context, weekdays[best]), 'n': money(per[best])})),
              const SizedBox(height: 12),
              BarChart(
                values: per,
                labels: [for (final d in weekdays) tr(context, d)],
                highlight: best,
                topLabels: [for (final v in per) money(v)],
                showAllTopLabels: true,
                height: 70,
              ),
            ],
          ),
        ),
        KVCard([
          KV('This week', money(w.perHour), color: AppColors.success, bold: true),
          if (prev != null) KV('Previous week', money(prev.perHour)),
          KV('Last 4 weeks avg', money(w.avg4wPerHour)),
          KV('BKK1 drivers avg', money(w.zonePerHour)),
        ]),
      ],
    );
  }
}

// ── E2o · On-time rate ─────────────────────────────────────────────────────
class OnTimeRateScreen extends StatelessWidget {
  const OnTimeRateScreen({super.key, required this.week});
  final WeekData week;

  @override
  Widget build(BuildContext context) {
    final w = week;
    return _DetailScaffold(
      title: 'On-time rate',
      children: [
        _MetricHero(
          icon: Icons.track_changes_rounded,
          fg: AppColors.violet,
          bg: AppColors.violetBg,
          period: w.label,
          value: '${w.onTimeRate}%',
          sub: trn(context, '{a} of {b} deliveries arrived by the promised time.', {'a': w.onTime, 'b': w.deliveryCount}),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle(trn(context, 'Late deliveries ({n})', {'n': w.late.length})),
              const SizedBox(height: 10),
              if (w.late.isEmpty)
                T('No late deliveries this week — great work!', style: AppText.body.copyWith(color: AppColors.success))
              else
                for (final (i, l) in w.late.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.schedule_rounded, size: 18, color: AppColors.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.route, style: AppText.bodyStrong.copyWith(color: AppColors.dark ? AppColors.warningText : AppColors.textPrimary)),
                              Text(
                                '${l.when} · ${tr(context, l.reason)}',
                                style: AppText.caption.copyWith(color: AppColors.dark ? AppColors.warningText : AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ),
        KVCard([
          KV('Target', '95% or higher', translateValue: true),
          KV('Your 4-week rate', '${w.onTime4w}%'),
          KV('Current on-time streak', deliveriesText(context, w.streak), color: AppColors.success),
        ]),
        InfoAlert(
          tr(context, 'Late pickups caused by the store don’t count against you — they’re marked automatically.'),
          tone: AlertTone.success,
          icon: Icons.shield_outlined,
        ),
      ],
    );
  }
}
