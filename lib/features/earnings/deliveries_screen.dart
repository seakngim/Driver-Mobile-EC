import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import 'earnings_data.dart';
import 'earnings_screen.dart' show deliveriesText;
import 'earnings_sheets.dart';
import 'earnings_widgets.dart';
import 'statement_screen.dart';
import 'payout_history_screen.dart';
import 'settle_cash_screens.dart';
import '../profile/help_center_screens.dart' show openSupportChat;

/// E4 · Completed deliveries (Today / This week / September / Cash), or one
/// day's list when [day] is set (E4 · Tue 22 Sep).
class CompletedDeliveriesScreen extends StatefulWidget {
  const CompletedDeliveriesScreen({super.key, this.day, this.initialTab = 0});
  final String? day;
  final int initialTab;

  @override
  State<CompletedDeliveriesScreen> createState() => _CompletedDeliveriesScreenState();
}

class _CompletedDeliveriesScreenState extends State<CompletedDeliveriesScreen> {
  late int _tab = widget.day == null ? widget.initialTab : -1;
  late String? _day = widget.day;
  DeliveryFilter _filter = const DeliveryFilter();
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<CompletedDelivery> get _all => DriverStore.instance.completed;

  bool _matches(CompletedDelivery d) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return d.id.toLowerCase().contains(q) || d.store.toLowerCase().contains(q) || d.dropoff.toLowerCase().contains(q);
  }

  Future<void> _openFilter() async {
    final r = await showDeliveryFilterSheet(context, _filter, (f) => f.apply(_dayTrips(_day ?? Mock.today)).length);
    if (r != null) setState(() => _filter = r);
  }

  List<CompletedDelivery> _dayTrips(String day) => _all.where((d) => d.day == day).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: AppTopBar(
        'Completed deliveries',
        actions: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SquareButton(icon: Icons.tune_rounded, tooltip: 'Filter & sort', onTap: _openFilter),
              if (!_filter.isDefault)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: earningsListenable,
        builder: (context, _) => Column(
          children: [
            Container(
              color: AppColors.bgCanvas,
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: tr(context, 'Search order ID, store or area'),
                        prefixIcon: Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: tr(context, 'Clear'),
                                icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                                onPressed: () => setState(_search.clear),
                              ),
                        fillColor: AppColors.bgMuted,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilterChips(
                    labels: const ['Today', 'This week', 'September', 'Cash'],
                    selected: _tab,
                    dark: true,
                    onSelected: (i) => setState(() {
                      _tab = i;
                      _day = null;
                    }),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: _search.text.trim().isNotEmpty ? _searchResults(context) : _content(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    if (_day != null) return _dayList(context, _day!);
    return switch (_tab) {
      1 => _weekList(context),
      2 => _monthList(context),
      3 => _cashList(context),
      _ => _dayList(context, Mock.today),
    };
  }

  // ── Search ──────────────────────────────────────────────────────────────
  List<Widget> _searchResults(BuildContext context) {
    final r = _all.where(_matches).toList();
    if (r.isEmpty) {
      return [const EmptyState(icon: Icons.search_off_rounded, title: 'No deliveries found', body: 'Try an order number, a store or an area.')];
    }
    return [
      Overline(trn(context, '{n} results', {'n': r.length}), padding: const EdgeInsets.fromLTRB(2, 0, 2, 8)),
      _listCard([for (final d in r) DeliveryRow(d, showDay: true)]),
    ];
  }

  // ── One day (Today / Tue 22 Sep…) ───────────────────────────────────────
  List<Widget> _dayList(BuildContext context, String day) {
    final trips = _filter.apply(_dayTrips(day));
    final all = _dayTrips(day);
    final total = all.fold(0.0, (a, d) => a + d.total);
    final kms = all.fold(0.0, (a, d) => a + d.km);
    final days = earningDays();
    final i = days.indexWhere((d) => d.day == day);
    final older = i >= 0 && i + 1 < days.length ? days[i + 1] : null;
    return [
      _SummaryCard(top: day, title: '${deliveriesText(context, all.length)} · ${km(kms)}', amount: money(total)),
      const SizedBox(height: 12),
      if (_filter.sort != 0) ...[
        AppCard(
          radius: 12,
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: T(
                  sortedByLabels[_filter.sort],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label.copyWith(color: AppColors.textBody),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _filter = const DeliveryFilter()),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      T(
                        'Clear',
                        style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.close_rounded, size: 16, color: AppColors.textLink),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (trips.isEmpty)
        EmptyState(
          icon: Icons.inventory_2_outlined,
          title: all.isEmpty ? 'No deliveries yet' : 'No deliveries match',
          body: all.isEmpty ? 'Completed deliveries show up here.' : 'Try another filter.',
          action: all.isEmpty ? null : 'Reset',
          onAction: () => setState(() => _filter = const DeliveryFilter()),
        )
      else
        _listCard([for (final d in trips) DeliveryRow(d)]),
      if (older != null) ...[
        const SizedBox(height: 12),
        AppCard(
          radius: 14,
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          onTap: () => setState(() {
            _day = older.day;
            _tab = -1;
          }),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${older.day} · ${deliveriesText(context, older.trips.length)} · ${money(older.trips.fold(0.0, (a, d) => a + d.total))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
            ],
          ),
        ),
      ],
    ];
  }

  // ── This week ───────────────────────────────────────────────────────────
  List<Widget> _weekList(BuildContext context) {
    final days = earningDays().where((d) => d.trips.isNotEmpty).toList();
    final trips = days.expand((d) => d.trips).toList();
    String noMonth(String d) => d.split(' ').take(2).join(' ');
    final range = days.isEmpty ? '' : '${noMonth(days.last.day)} – ${days.first.day}';
    return [
      _SummaryCard(
        top: range,
        title: '${deliveriesText(context, trips.length)} · ${km(trips.fold(0.0, (a, d) => a + d.km))}',
        amount: money(trips.fold(0.0, (a, d) => a + d.total)),
      ),
      const SizedBox(height: 12),
      _listCard([
        for (final d in days)
          _DateRow(
            top: tr(context, weekdayOf(d.day)).toUpperCase(),
            big: d.day.split(' ')[1],
            title: d.isToday
                ? trn(context, 'Today · {deliveries}', {'deliveries': deliveriesText(context, d.trips.length)})
                : deliveriesText(context, d.trips.length),
            sub: [
              km(d.km),
              if (d.cashOrders > 0) trn(context, '{n} cash', {'n': d.cashOrders}),
            ].join(' · '),
            pill: d.isToday ? Pill.info('IN PROGRESS') : null,
            amount: money(d.trips.fold(0.0, (a, t) => a + t.total)),
            onTap: () => setState(() {
              _day = d.day;
              _tab = d.isToday ? 0 : -1;
              if (d.isToday) _day = null;
            }),
          ),
      ]),
      const SizedBox(height: 12),
      InfoAlert(trn(context, 'This week’s earnings are paid on {date}.', {'date': nextPayoutDate})),
    ];
  }

  // ── September ───────────────────────────────────────────────────────────
  List<Widget> _monthList(BuildContext context) {
    final cur = earningDays().expand((d) => d.trips).toList();
    final curTotal = cur.fold(0.0, (a, d) => a + d.total);
    final curKm = cur.fold(0.0, (a, d) => a + d.km);
    final rows = <({int number, String range, String label, int deliveries, double total, double km, bool inProgress})>[
      (
        number: weeks[2].number,
        range: weeks[2].range,
        label: weeks[2].label.replaceAll(' 2026', ''),
        deliveries: cur.length,
        total: curTotal,
        km: curKm,
        inProgress: true,
      ),
      for (final w in weeks.reversed.skip(1))
        (number: w.number, range: w.range, label: w.label.replaceAll(' 2026', ''), deliveries: w.deliveryCount, total: w.total, km: w.km, inProgress: false),
      (number: week36.number, range: week36.range, label: week36.label, deliveries: week36.deliveries, total: week36.total, km: week36.km, inProgress: false),
    ];
    final total = rows.fold(0.0, (a, r) => a + r.total);
    final n = rows.fold(0, (a, r) => a + r.deliveries);
    final kms = rows.fold(0.0, (a, r) => a + r.km);
    return [
      _SummaryCard(top: '1 – 23 Sep 2026', title: '${deliveriesText(context, n)} · ${kms.round()} km', amount: money(total)),
      const SizedBox(height: 12),
      _listCard([
        for (final r in rows)
          _DateRow(
            top: tr(context, 'WEEK'),
            big: '${r.number}',
            title: r.label,
            sub: deliveriesText(context, r.deliveries),
            pill: r.inProgress ? Pill.info('IN PROGRESS') : Pill.success('PAID'),
            amount: money(r.total),
            onTap: () {
              if (r.inProgress) {
                setState(() => _tab = 1);
                return;
              }
              final p = EarningsState.instance.payouts.where((e) => e.kind == PayoutKind.weekly && e.period == r.range).firstOrNull;
              if (p != null) Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutDetailScreen(entry: p)));
            },
          ),
      ]),
      const SizedBox(height: 12),
      AppCard(
        radius: 14,
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const StatementScreen())),
        child: Row(
          children: [
            Expanded(
              child: T('Download monthly statement (PDF)', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
          ],
        ),
      ),
    ];
  }

  // ── Cash ────────────────────────────────────────────────────────────────
  List<Widget> _cashList(BuildContext context) {
    final cash = _dayTrips(Mock.today).where((d) => d.cash).toList();
    final collected = cash.fold(0.0, (a, d) => a + cashCollected(d));
    final fees = cash.fold(0.0, (a, d) => a + d.total);
    final held = DriverStore.instance.cashHeld > 0;
    final settled = EarningsState.instance.payouts.where((e) => e.kind == PayoutKind.settled).toList();
    return [
      _SummaryCard(
        top: tr(context, 'Cash orders · today'),
        title: trn(context, '{n} orders · {amount} collected', {'n': cash.length, 'amount': money(collected)}),
        amount: money(fees),
      ),
      const SizedBox(height: 12),
      if (held && cash.isNotEmpty)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trn(context, '{amount} cash on hand', {'amount': money(collected)}),
                      style: AppText.bodyStrong.copyWith(color: AppColors.dark ? AppColors.warningText : AppColors.textPrimary, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trn(context, 'Collected from {n} customers today · settle within 24 hours', {'n': cash.length}),
                      style: AppText.caption.copyWith(color: AppColors.dark ? AppColors.warningText : AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AppButton(
                label: 'Settle now',
                size: ButtonSize.medium,
                expand: false,
                onPressed: () => Navigator.push(context, flowRoute<void>(const SettleCashScreen())),
              ),
            ],
          ),
        )
      else
        InfoAlert(tr(context, 'All cash settled — nothing to return.'), tone: AlertTone.success, icon: Icons.check_circle_outline_rounded),
      const SizedBox(height: 12),
      if (cash.isEmpty)
        const EmptyState(icon: Icons.payments_outlined, title: 'No cash orders today')
      else
        _listCard([for (final d in cash) DeliveryRow(d, amount: cashCollected(d), amountColor: AppColors.warning)]),
      if (settled.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Overline('Settled earlier'),
        _listCard([
          for (final e in settled)
            _DateRow(
              top: tr(context, weekdayOf(e.date)).toUpperCase(),
              big: e.date.split(' ')[1],
              title: trn(context, 'Settled via {method}', {'method': e.paidWith.split(' · ').first}),
              sub: trn(context, '{n} orders · {period}', {'n': e.orders, 'period': e.period}),
              pill: Pill.success('SETTLED'),
              amount: money(e.amount),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PayoutDetailScreen(entry: e))),
            ),
        ]),
      ],
      const SizedBox(height: 12),
      Text(
        trn(context, 'Amounts shown are cash collected from customers. Your delivery fees for these orders total {amount}.', {'amount': money(fees)}),
        style: AppText.caption,
      ),
    ];
  }

  Widget _listCard(List<Widget> rows) => AppCard(
    padding: EdgeInsets.zero,
    radius: 16,
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[if (i > 0) Divider(height: 1, color: AppColors.borderDefault), r],
      ],
    ),
  );
}

/// Dark summary bar ("Wed 23 Sep / 7 deliveries · 31.4 km ........ $41.75").
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.top, required this.title, required this.amount});
  final String top, title, amount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(color: HC.bg, borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                top,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: HC.muted),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(amount, style: AppText.h2.copyWith(color: HC.green)),
      ],
    ),
  );
}

/// Row with a date block on the left ("WED / 23", "WEEK / 39").
class _DateRow extends StatelessWidget {
  const _DateRow({required this.top, required this.big, required this.title, required this.sub, required this.amount, this.pill, this.onTap});
  final String top, big, title, sub, amount;
  final Widget? pill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(
                  top,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                Text(big, style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(sub, style: AppText.caption),
                    ?pill,
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(amount, style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
          Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
        ],
      ),
    ),
  );
}

/// Tags for a delivery row / detail ("+$2.00 TIP", "PEAK", "CASH", "TIP PENDING").
List<Widget> deliveryTags(BuildContext context, CompletedDelivery d) => [
  if (isTipPending(d)) TagPill(tr(context, 'TIP PENDING'), fg: AppColors.textSecondary, bg: AppColors.bgMuted),
  if (d.tip > 0) TagPill(trn(context, '+{amount} TIP', {'amount': money(d.tip)}), fg: AppColors.success, bg: AppColors.successBg),
  if (d.bonus > 0) TagPill(tr(context, 'PEAK'), fg: AppColors.danger, bg: AppColors.dangerBg),
  if (d.cash) TagPill(tr(context, 'CASH'), fg: AppColors.warning, bg: AppColors.warningBg),
];

/// One completed delivery (E4 list row) → E4d.
class DeliveryRow extends StatelessWidget {
  const DeliveryRow(this.d, {super.key, this.amount, this.amountColor, this.showDay = false});
  final CompletedDelivery d;
  final double? amount;
  final Color? amountColor;
  final bool showDay;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DeliveryDetailScreen(delivery: d))),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.time, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                Text(d.id.replaceAll('RA-', ''), style: mono(11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.store} → ${d.dropoff}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(showDay ? '${d.day} · ${km(d.km)}' : km(d.km), style: AppText.caption),
                    ...deliveryTags(context, d),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            money(amount ?? d.total),
            style: AppText.title.copyWith(fontWeight: FontWeight.w800, color: amountColor),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
        ],
      ),
    ),
  );
}

// ── E4d · Delivery details ─────────────────────────────────────────────────
class DeliveryDetailScreen extends StatelessWidget {
  const DeliveryDetailScreen({super.key, required this.delivery});
  final CompletedDelivery delivery;

  @override
  Widget build(BuildContext context) {
    final d = delivery;
    final pending = isTipPending(d);
    final collected = cashCollected(d);
    final items = itemCountOf(d);
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Delivery details'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Pill.success('DELIVERED', icon: Icons.check_rounded),
                    const Spacer(),
                    Text(
                      d.id,
                      style: mono(13, color: AppColors.textSecondary, weight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(money(d.total), style: AppText.display.copyWith(fontSize: 36)),
                const SizedBox(height: 2),
                Text(trn(context, 'You earned · {day}, delivered {time}', {'day': d.day, 'time': d.time}), style: AppText.caption.copyWith(fontSize: 13)),
                if (deliveryTags(context, d).isNotEmpty) ...[const SizedBox(height: 10), Wrap(spacing: 6, runSpacing: 6, children: deliveryTags(context, d))],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RouteStop(
                  color: AppColors.actionPrimary,
                  title: d.store,
                  sub: trn(context, 'Pickup · collected {time}', {'time': pickupTimeOf(d)}),
                  line: true,
                ),
                _RouteStop(color: AppColors.success, title: d.dropoff, sub: trn(context, 'Drop-off · delivered {time} · photo proof', {'time': d.time})),
                const SizedBox(height: 10),
                Divider(height: 1, color: AppColors.borderDefault),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    _Meta(Icons.route_outlined, km(d.km)),
                    _Meta(Icons.schedule_rounded, trn(context, '{n} min', {'n': d.minutes})),
                    _Meta(Icons.inventory_2_outlined, trn(context, '{n} items', {'n': items})),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Overline('Earnings'),
          KVCard([
            KV('Base fare', money(baseFare)),
            KV(trn(context, 'Distance & time · {km}', {'km': km(d.km)}), money(d.fee - baseFare), labelRaw: true),
            if (d.bonus > 0) KV('Peak-hour bonus', '+${money(d.bonus)}', color: AppColors.success),
            KV(
              'Customer tip',
              pending ? tr(context, 'Pending') : (d.tip > 0 ? '+${money(d.tip)}' : '—'),
              color: pending ? AppColors.textSecondary : (d.tip > 0 ? AppColors.success : AppColors.textSecondary),
            ),
            KV('Total', money(d.total), bold: true),
          ]),
          if (pending) ...[
            const SizedBox(height: 12),
            InfoAlert(trn(context, 'The customer can still add a tip until {time} tomorrow. It will appear in your next payout.', {'time': d.time})),
          ],
          const SizedBox(height: 16),
          const Overline('Payment'),
          AppCard(
            child: Row(
              children: [
                d.cash
                    ? IconTile(Icons.payments_outlined, fg: AppColors.warning, bg: AppColors.warningBg, size: 40)
                    : IconTile(Icons.credit_card_rounded, fg: AppColors.info, bg: AppColors.infoBg, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.cash ? tr(context, 'Cash on delivery') : trn(context, 'Paid online · {method}', {'method': payMethodOf(d)}), style: AppText.title),
                      const SizedBox(height: 2),
                      Text(
                        d.cash
                            ? trn(
                                context,
                                d.day == Mock.today
                                    ? 'You collected {amount} from the customer. Settle it within 24 hours.'
                                    : 'You collected {amount} from the customer. Settled with your cash balance.',
                                {'amount': money(collected)},
                              )
                            : tr(context, 'Nothing to collect. Your earnings go to your weekly payout.'),
                        style: AppText.caption.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (d.cash) ...[
                  const SizedBox(width: 10),
                  Text(
                    money(collected),
                    style: AppText.title.copyWith(color: AppColors.warning, fontWeight: FontWeight.w800),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Overline('Customer rating'),
          AppCard(
            child: Row(
              children: [
                for (var i = 0; i < 5; i++) Icon(i < d.rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.star, size: 24),
                const SizedBox(width: 10),
                Text('${d.rating}.0', style: AppText.title),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    textAlign: TextAlign.end,
                    d.rating >= 5 ? tr(context, 'Great job!') : tr(context, 'Good'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            label: 'Report a problem',
            type: ButtonType.secondary,
            icon: Icons.flag_outlined,
            onPressed: () => openSupportChat(context, topic: 'Orders & delivery'),
          ),
        ],
      ),
    );
  }
}

class _RouteStop extends StatelessWidget {
  const _RouteStop({required this.color, required this.title, required this.sub, this.line = false});
  final Color color;
  final String title, sub;
  final bool line;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 14,
          child: Column(
            children: [
              const SizedBox(height: 4),
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              if (line) Expanded(child: Container(width: 2, color: AppColors.borderStrong)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: line ? 16 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
                Text(sub, style: AppText.caption),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: AppColors.textSecondary),
      const SizedBox(width: 5),
      Text(text, style: AppText.body.copyWith(color: AppColors.textBody)),
    ],
  );
}
