import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import 'deliveries_screen.dart';
import 'earnings_data.dart';
import 'earnings_details.dart';
import 'earnings_sheets.dart';
import 'earnings_widgets.dart';
import 'wallet_screen.dart';

/// "{n} deliveries" with a singular form.
String deliveriesText(BuildContext context, int n) => n == 1 ? tr(context, '1 delivery') : trn(context, '{n} deliveries', {'n': n});

/// Earnings tab (E1 Daily · E2 Weekly · E3 Monthly).
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  int _mode = 0; // 0 day · 1 week · 2 month
  int _day = 0; // index into earningDays(), 0 = today
  int _week = defaultWeek;
  int _month = defaultMonth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      body: LoadingGate(
        id: 'earnings',
        skeleton: const EarningsSkeleton(),
        child: ListenableBuilder(
        listenable: earningsListenable,
        builder: (context, _) {
          final days = earningDays();
          if (_day >= days.length) _day = 0;
          // Tablet: hero full-bleed; the cards below are centred at ≤ 760 dp.
          final w = MediaQuery.sizeOf(context).width;
          final side = w > 792 ? (w - 760) / 2 : 16.0;
          return SingleChildScrollView(
            // ~96 dp + floating nav + safe area.
            padding: EdgeInsets.only(bottom: 120 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, days),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 16, side, 0),
                  child: switch (_mode) {
                    0 => _DayBody(days[_day]),
                    1 => _WeekBody(weeks[_week]),
                    _ => _MonthBody(months[_month]),
                  },
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                  child: AppCard(
                    radius: 14,
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const WalletScreen())),
                    child: Row(
                      children: [
                        IconTile(Icons.account_balance_wallet_outlined, fg: AppColors.actionPrimary, bg: AppColors.actionPrimarySubtle, size: 36, radius: 10),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              T('Payouts & payments', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                              Text(
                                trn(context, 'Next payout {amount} · {date}', {'amount': money(nextPayout), 'date': nextPayoutDate}),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      ),
    );
  }

  // ── Dark hero ───────────────────────────────────────────────────────────
  Widget _header(BuildContext context, List<DaySummary> days) {
    final (String period, String total, String sub, Widget? pill, bool canPrev, bool canNext, VoidCallback prev, VoidCallback next) = switch (_mode) {
      0 => () {
        final d = days[_day];
        return (
          d.isToday ? trn(context, 'Today · {date}', {'date': d.day}) : d.day,
          money(d.total),
          trn(context, '{deliveries} · {t} online', {'deliveries': deliveriesText(context, d.deliveries), 't': hmMin(d.onlineMin)}),
          d.lastWeekSameDay == 0
              ? null
              : ChangePill(trn(context, '{pct} vs last {day}', {'pct': signedPct(d.vsPct), 'day': tr(context, weekdayOf(d.day))}), up: d.vsPct >= 0) as Widget?,
          _day < days.length - 1,
          _day > 0,
          () => setState(() => _day++),
          () => setState(() => _day--),
        );
      }(),
      1 => () {
        final w = weeks[_week];
        final prevW = _week > 0 ? weeks[_week - 1] : null;
        final pct = prevW == null ? 0 : ((w.total / prevW.total - 1) * 100).round();
        return (
          w.label,
          money(w.total),
          trn(context, '{deliveries} · {t} online', {'deliveries': deliveriesText(context, w.deliveryCount), 't': hmMin(w.onlineMin)}),
          w.inProgress
              ? ChangePill(tr(context, 'In progress'), up: true, neutral: true) as Widget?
              : prevW == null
              ? null
              : ChangePill(trn(context, '{pct} vs prev. week', {'pct': signedPct(pct)}), up: pct >= 0),
          _week > 0,
          _week < weeks.length - 1,
          () => setState(() => _week--),
          () => setState(() => _week++),
        );
      }(),
      _ => () {
        final m = months[_month];
        final prevM = _month > 0 ? months[_month - 1] : null;
        final base = prevM?.totalUpTo(m.daysSoFar) ?? 0;
        final pct = base == 0 ? 0 : ((m.total / base - 1) * 100).round();
        return (
          m.label,
          money(m.total),
          trn(context, '{deliveries} · {d} days active', {'deliveries': deliveriesText(context, m.deliveryCount), 'd': m.activeDays}),
          prevM == null
              ? null
              : ChangePill(trn(context, '{pct} vs {month} 1–{d}', {'pct': signedPct(pct), 'month': tr(context, prevM.short), 'd': m.daysSoFar}), up: pct >= 0)
                    as Widget?,
          _month > 0,
          _month < months.length - 1,
          () => setState(() => _month--),
          () => setState(() => _month++),
        );
      }(),
    };

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        color: HC.bg,
        child: Stack(
          children: [
            const Positioned(right: -150, top: -170, child: Glow(size: 420, opacity: 0.8)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: T(
                            'Earnings',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.h1.copyWith(fontSize: 24, color: Colors.white),
                          ),
                        ),
                        HeroSquare(icon: Icons.download_rounded, tooltip: 'Download report', onTap: _download),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: _DarkSegmented(labels: const ['Day', 'Week', 'Month'], selected: _mode, onSelected: (i) => setState(() => _mode = i)),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Row(
                        children: [
                          HeroSquare(icon: Icons.chevron_left_rounded, size: 32, tooltip: 'Previous', onTap: canPrev ? prev : null),
                          Expanded(
                            child: Text(
                              period,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.bodyStrong.copyWith(color: HC.soft),
                            ),
                          ),
                          HeroSquare(icon: Icons.chevron_right_rounded, size: 32, tooltip: 'Next', onTap: canNext ? next : null),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(total, style: AppText.display.copyWith(fontSize: 44, color: Colors.white, letterSpacing: -1.4, height: 1.15)),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          sub,
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(fontSize: 13, color: HC.muted),
                        ),
                        ?pill,
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _download() async {
    switch (_mode) {
      case 0:
        await showDayReportSheet(context, earningDays()[_day]);
      case 1:
        await showWeekReportSheet(context, weeks[_week]);
      default:
        await showMonthReportSheet(context, months[_month]);
    }
  }
}

/// 40×40 (or 32×32) square on the dark hero; greyed when [onTap] is null.
class HeroSquare extends StatelessWidget {
  const HeroSquare({super.key, required this.icon, this.onTap, this.tooltip, this.size = 40});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip == null ? '' : tr(context, tooltip!),
    child: Material(
      color: HC.raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(size == 40 ? 12 : 10),
        side: size == 40 ? const BorderSide(color: HC.stroke) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(size == 40 ? 12 : 10),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size == 40 ? 20 : 18, color: onTap == null ? HC.stroke : Colors.white),
        ),
      ),
    ),
  );
}

class _DarkSegmented extends StatelessWidget {
  const _DarkSegmented({required this.labels, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: HC.raised, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: i == selected ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                  child: Text(
                    tr(context, labels[i]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: i == selected ? HC.bg : HC.muted),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

// ── E1 · Daily ────────────────────────────────────────────────────────────
class _DayBody extends StatelessWidget {
  const _DayBody(this.d);
  final DaySummary d;

  @override
  Widget build(BuildContext context) {
    final hourly = d.hourly;
    var peak = -1;
    for (var i = 0; i < hourly.length; i++) {
      if (hourly[i] > 0 && (peak < 0 || hourly[i] > hourly[peak])) peak = i;
    }
    String hh(int h) => '${h.toString().padLeft(2, '0')}:00';
    final first = d.firstHour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('By hour', trailing: peak < 0 ? null : trn(context, 'Peak {from}–{to}', {'from': hh(first + peak), 'to': hh(first + peak + 1)})),
              const SizedBox(height: 12),
              BarChart(values: hourly, labels: [for (var i = 0; i < 8; i++) '${first + i}'], highlight: peak, topLabels: [for (final v in hourly) money(v)]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatGrid([
          StatTile(
            icon: Icons.inventory_2_outlined,
            value: '${d.deliveries}',
            label: 'Deliveries',
            fg: AppColors.actionPrimary,
            bg: AppColors.actionPrimarySubtle,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CompletedDeliveriesScreen(day: d.isToday ? null : d.day))),
          ),
          StatTile(
            icon: Icons.schedule_rounded,
            value: hmMin(d.onlineMin),
            label: 'Online time',
            fg: AppColors.info,
            bg: AppColors.infoBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DayOnlineTimeScreen(day: d.day))),
          ),
          StatTile(
            icon: Icons.route_outlined,
            value: km(d.km),
            label: 'Distance',
            fg: AppColors.violet,
            bg: AppColors.violetBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DayDistanceScreen(day: d.day))),
          ),
          StatTile(
            icon: Icons.trending_up_rounded,
            value: money(d.perHour),
            label: 'Per online hour',
            fg: AppColors.success,
            bg: AppColors.successBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DayPerHourScreen(day: d.day))),
          ),
        ]),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CardTitle('Breakdown'),
              const SizedBox(height: 12),
              LineRow('Delivery fees', money(d.fees)),
              const SizedBox(height: 12),
              LineRow(trn(context, 'Tips ({n})', {'n': d.tipCount}), money(d.tips), labelRaw: true),
              const SizedBox(height: 12),
              LineRow('Peak & trip bonus', money(d.bonus), color: AppColors.success),
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.borderDefault),
              const SizedBox(height: 12),
              LineRow('Total earned', money(d.total), bold: true),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Icon(Icons.payments_outlined, size: 16, color: AppColors.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: T(
                        d.isToday ? 'Cash collected today' : 'Cash collected',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(color: AppColors.warning),
                      ),
                    ),
                    Text(
                      money(d.cash),
                      style: AppText.label.copyWith(color: AppColors.warning, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── E2 · Weekly ───────────────────────────────────────────────────────────
class _WeekBody extends StatelessWidget {
  const _WeekBody(this.w);
  final WeekData w;

  @override
  Widget build(BuildContext context) {
    final goal = EarningsState.instance.weeklyGoal;
    var best = 0;
    for (var i = 1; i < 7; i++) {
      if (w.earnings[i] > w.earnings[best]) best = i;
    }
    final short = goal - w.total;
    final more = (short / extraPerDelivery).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle(
                'Daily earnings',
                trailing: trn(context, 'Best: {day} {amount}', {'day': tr(context, weekdays[best]), 'amount': money(w.earnings[best])}),
              ),
              const SizedBox(height: 12),
              BarChart(
                values: w.earnings,
                labels: [for (final d in weekdays) tr(context, d)],
                highlight: best,
                topLabels: [for (final v in w.earnings) money(v)],
                height: 110,
                target: goal / 7,
                targetLabel: trn(context, 'Daily target {amount}', {'amount': money(goal / 7)}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('Weekly goal', action: 'Edit', onAction: () => showGoalSheet(context, w)),
              const SizedBox(height: 12),
              Row(
                children: [
                  GoalRing(fraction: w.total / goal),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trn(context, '{amount} of {goal}', {'amount': money(w.total), 'goal': money(goal)}), style: AppText.title),
                        const SizedBox(height: 2),
                        Text(
                          short <= 0
                              ? tr(context, 'Goal reached — nice work!')
                              : trn(context, '{amount} short — about {n} more deliveries', {'amount': money(short), 'n': more < 1 ? 1 : more}),
                          style: AppText.body.copyWith(color: short <= 0 ? AppColors.success : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatGrid([
          StatTile(
            icon: Icons.inventory_2_outlined,
            value: '${w.deliveryCount}',
            label: 'Deliveries',
            fg: AppColors.actionPrimary,
            bg: AppColors.actionPrimarySubtle,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => WeekDeliveriesScreen(week: w))),
          ),
          StatTile(
            icon: Icons.schedule_rounded,
            value: hmMin(w.onlineMin),
            label: 'Online time',
            fg: AppColors.info,
            bg: AppColors.infoBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => WeekOnlineTimeScreen(week: w))),
          ),
          StatTile(
            icon: Icons.trending_up_rounded,
            value: money(w.perHour),
            label: 'Per online hour',
            fg: AppColors.success,
            bg: AppColors.successBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => WeekPerHourScreen(week: w))),
          ),
          StatTile(
            icon: Icons.track_changes_rounded,
            value: '${w.onTimeRate}%',
            label: 'On-time rate',
            fg: AppColors.violet,
            bg: AppColors.violetBg,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => OnTimeRateScreen(week: w))),
          ),
        ]),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CardTitle('Breakdown'),
              const SizedBox(height: 12),
              LineRow('Delivery fees', money(w.fees)),
              const SizedBox(height: 12),
              LineRow(trn(context, 'Tips ({n})', {'n': w.tipCount}), money(w.tips), labelRaw: true),
              const SizedBox(height: 12),
              LineRow('Bonuses', money(w.bonuses), color: AppColors.success),
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.borderDefault),
              const SizedBox(height: 12),
              LineRow(
                w.paidOn != null ? trn(context, 'Paid out {date}', {'date': w.paidOn!}) : trn(context, 'Pays out {date}', {'date': nextPayoutDate}),
                money(w.total),
                bold: true,
                labelRaw: true,
                color: w.paidOn != null ? AppColors.success : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── E3 · Monthly ──────────────────────────────────────────────────────────
class _MonthBody extends StatelessWidget {
  const _MonthBody(this.m);
  final MonthData m;

  static const _levels = [0.16, 0.34, 0.55, 0.78, 1.0];

  int _level(double v) {
    if (v < 24) return 0;
    if (v < 28) return 1;
    if (v < 32) return 2;
    if (v < 37) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[for (var i = 0; i < m.firstWeekday; i++) const SizedBox(), for (var d = 1; d <= m.length; d++) _cell(context, d)];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox());
    }
    final off = m.offDays;
    final best = m.bestDay;
    final current = months[defaultMonth];
    final sixValues = [for (final p in pastMonthTotals) p.$2, months[0].total, current.total];
    final sixLabels = [for (final p in pastMonthTotals) tr(context, p.$1), tr(context, months[0].short), tr(context, current.short)];
    final hi = m == current ? 5 : 4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('Daily heatmap', trailing: tr(context, 'Tap a day for details')),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        weekdayInitial(context, i),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              for (var r = 0; r < cells.length; r += 7) ...[
                if (r > 0) const SizedBox(height: 7),
                Row(
                  children: [
                    for (var c = 0; c < 7; c++) ...[if (c > 0) const SizedBox(width: 7), Expanded(child: AspectRatio(aspectRatio: 1, child: cells[r + c]))],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  T('Less', style: AppText.caption.copyWith(fontSize: 11)),
                  const SizedBox(width: 6),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(3)),
                  ),
                  for (final l in _levels) ...[
                    const SizedBox(width: 4),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppColors.actionPrimary.withValues(alpha: l),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  T('More', style: AppText.caption.copyWith(fontSize: 11)),
                  const SizedBox(width: 8),
                  if (off.isNotEmpty)
                    Expanded(
                      child: Text(
                        trn(context, 'Off: {days}', {'days': '${off.join(', ')} ${m.short}'}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MiniStatRow([
          MiniStat(money(m.earnings[best - 1]), trn(context, 'Best day · {date}', {'date': '$best ${m.short}'})),
          MiniStat(money(m.avgPerActiveDay), 'Avg per active day'),
          MiniStat('${m.onTimeRate}%', 'On-time rate'),
        ]),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle('Last 6 months', trailing: m == current ? trn(context, '{month} so far', {'month': tr(context, current.short)}) : null),
              const SizedBox(height: 12),
              BarChart(
                values: sixValues,
                labels: sixLabels,
                highlight: hi,
                topLabels: [for (final v in sixValues) '\$${v.round()}'],
                showAllTopLabels: true,
                height: 90,
              ),
            ],
          ),
        ),
        if (m.daysSoFar < m.length) ...[
          const SizedBox(height: 14),
          InfoAlert(
            trn(context, 'On pace for about {amount} in {month} (avg per active day × 28 expected active days).', {
              'amount': '\$${m.pace.round()}',
              'month': tr(context, m.name),
            }),
          ),
        ],
      ],
    );
  }

  Widget _cell(BuildContext context, int d) {
    final future = d > m.daysSoFar;
    final v = future ? 0.0 : m.earnings[d - 1];
    final isToday = m.today == d;
    final Color bg;
    final Color fg;
    Border? border;
    if (future) {
      bg = AppColors.bgCanvas;
      fg = AppColors.textDisabled;
      border = Border.all(color: AppColors.borderDefault);
    } else if (v == 0) {
      bg = AppColors.bgMuted;
      fg = AppColors.textDisabled;
    } else {
      final a = _levels[_level(v)];
      bg = AppColors.actionPrimary.withValues(alpha: a);
      fg = a >= 0.55 ? Colors.white : AppColors.textPrimary;
    }
    if (isToday) border = Border.all(color: AppColors.textPrimary, width: 2);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: future ? null : () => _showDay(context, d),
        child: Ink(
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: border),
          child: Center(
            child: Text(
              '$d',
              style: AppText.label.copyWith(color: fg, fontWeight: v > 0 || isToday ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }

  void _showDay(BuildContext context, int d) {
    final wdName = weekdays[(m.firstWeekday + d - 1) % 7];
    final date = '$wdName $d ${m.short}';
    final v = m.earnings[d - 1];
    final hasList = DriverStore.instance.completed.any((c) => c.day == date);
    showCardSheet<void>(
      context,
      builder: (ctx) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(date, subtitle: v == 0 ? 'Day off — no deliveries.' : null),
            if (v > 0) ...[
              const SizedBox(height: 14),
              KVCard([
                KV('Earnings', money(v), bold: true),
                KV('Deliveries', '${m.deliveries[d - 1]}'),
                KV('Avg per delivery', money(m.deliveries[d - 1] == 0 ? 0 : v / m.deliveries[d - 1])),
              ]),
            ],
            const SizedBox(height: 16),
            if (hasList) ...[
              AppButton(
                label: 'See deliveries',
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => CompletedDeliveriesScreen(day: date == earningDays().first.day ? null : date)),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
            AppButton(label: 'Close', type: ButtonType.secondary, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    );
  }
}
