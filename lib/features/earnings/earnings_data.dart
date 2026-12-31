import 'package:flutter/material.dart';

import '../../data/driver_account.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';

/// Earnings module mock data (numbers from the Figma E-frames) + a small
/// ChangeNotifier for state that only this module owns (weekly goal, payout
/// methods, payout history additions).

// ── Day (E1) ─────────────────────────────────────────────────────────────────

/// Extra per-day numbers that CompletedDelivery doesn't carry.
class _DayExtra {
  const _DayExtra({
    required this.onlineMin,
    required this.lastWeekSameDay,
    required this.toPickupsKm,
    required this.onlineFrom,
    this.breakMin = 0,
    this.breakAt = '',
  });
  final int onlineMin;
  final double lastWeekSameDay;
  final double toPickupsKm;
  final String onlineFrom; // "07:12"
  final int breakMin;
  final String breakAt; // "08:50"
}

const _dayExtras = <String, _DayExtra>{
  'Wed 23 Sep': _DayExtra(onlineMin: 154, lastWeekSameDay: 33.77, toPickupsKm: 9.2, onlineFrom: '07:12', breakMin: 15, breakAt: '08:50'),
  'Tue 22 Sep': _DayExtra(onlineMin: 85, lastWeekSameDay: 30.69, toPickupsKm: 5.1, onlineFrom: '10:00'),
  'Mon 21 Sep': _DayExtra(onlineMin: 170, lastWeekSameDay: 28.40, toPickupsKm: 3.0, onlineFrom: '12:00', breakMin: 20, breakAt: '14:10'),
};

/// Parses "2h 14m" / "45m" into minutes.
int parseHm(String s) {
  final h = RegExp(r'(\d+)h').firstMatch(s);
  final m = RegExp(r'(\d+)m').firstMatch(s);
  return (h == null ? 0 : int.parse(h.group(1)!)) * 60 + (m == null ? 0 : int.parse(m.group(1)!));
}

String hmMin(int minutes) => hm(Duration(minutes: minutes));

/// Weekday of a "Wed 23 Sep" label → "Wed".
String weekdayOf(String day) => day.split(' ').first;

/// One day of earnings, built from DriverStore (today) or the completed list.
class DaySummary {
  DaySummary(this.day, this.trips, {required this.isToday});
  final String day;
  final List<CompletedDelivery> trips; // newest first
  final bool isToday;

  DriverStore get _s => DriverStore.instance;
  _DayExtra? get _x => _dayExtras[day];

  double get fees => isToday ? _s.deliveryFeesToday : trips.fold(0.0, (a, t) => a + t.fee);
  double get tips => isToday ? _s.tipsToday : trips.fold(0.0, (a, t) => a + t.tip);
  double get bonus => isToday ? _s.bonusToday : trips.fold(0.0, (a, t) => a + t.bonus);
  double get total => fees + tips + bonus;
  int get deliveries => isToday ? _s.tripsToday : trips.length;
  int get tipCount => trips.where((t) => t.tip > 0).length;
  int get onlineMin => isToday ? parseHm(_s.onlineToday) : (_x?.onlineMin ?? trips.fold(0, (a, t) => a + t.minutes + 8));
  double get km => trips.fold(0.0, (a, t) => a + t.km);
  double get toPickupsKm => _x?.toPickupsKm ?? trips.length * 1.3;
  double get perHour => onlineMin == 0 ? 0 : total / (onlineMin / 60);
  double get lastWeekSameDay => _x?.lastWeekSameDay ?? 0;
  int get vsPct => lastWeekSameDay == 0 ? 0 : ((total / lastWeekSameDay - 1) * 100).round();
  int get breakMin => _x?.breakMin ?? 0;
  String get breakAt => _x?.breakAt ?? '';
  String get onlineFrom => _x?.onlineFrom ?? (trips.isEmpty ? '07:00' : trips.last.time);
  String get onlineTo => trips.isEmpty ? onlineFrom : trips.first.time;

  /// Cash collected from customers (today: what the driver still holds).
  double get cash => isToday ? _s.cashHeld : trips.where((t) => t.cash).fold(0.0, (a, t) => a + cashCollected(t));
  int get cashOrders => trips.where((t) => t.cash).length;

  /// 8 hourly buckets (earnings) starting at [firstHour].
  int get firstHour {
    if (trips.isEmpty) return 7;
    final h = trips.map((t) => int.parse(t.time.split(':').first)).reduce((a, b) => a < b ? a : b);
    return h.clamp(0, 16);
  }

  List<double> get hourly {
    final out = List<double>.filled(8, 0);
    for (final t in trips) {
      final i = int.parse(t.time.split(':').first) - firstHour;
      if (i >= 0 && i < 8) out[i] += t.total;
    }
    return out;
  }
}

/// Days that have completed deliveries, newest first (today always first).
List<DaySummary> earningDays() {
  final s = DriverStore.instance;
  final days = <String>[Mock.today];
  for (final c in s.completed) {
    if (!days.contains(c.day)) days.add(c.day);
  }
  return [for (final d in days) DaySummary(d, s.completed.where((c) => c.day == d).toList(), isToday: d == Mock.today)];
}

// ── Delivery extras (E4 / E4d) ───────────────────────────────────────────────
const _cashCollected = <String, double>{'RA-48213': 6.50, 'RA-48066': 5.50, 'RA-47988': 11.25, 'RA-47881': 8.75, 'RA-47795': 9.40};

/// Cash the driver collected from the customer on a cash order.
double cashCollected(CompletedDelivery d) {
  if (!d.cash) return 0;
  return _cashCollected[d.id] ?? DriverStore.instance.job(d.id)?.cashToCollect ?? d.total * 2;
}

int itemCountOf(CompletedDelivery d) => DriverStore.instance.job(d.id)?.itemCount ?? (d.id.codeUnits.fold(0, (a, c) => a + c) % 7) + 2;

/// Online payment method shown on E4d (cash orders say "Cash on delivery").
String payMethodOf(CompletedDelivery d) => const ['ABA Pay', 'KHQR', 'Wing'][d.id.codeUnits.last % 3];

String pickupTimeOf(CompletedDelivery d) {
  final p = d.time.split(':');
  var m = int.parse(p[0]) * 60 + int.parse(p[1]) - d.minutes;
  if (m < 0) m += 24 * 60;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

const baseFare = 1.50;

// ── Week (E2) ───────────────────────────────────────────────────────────────
class LateDelivery {
  const LateDelivery(this.route, this.when, this.reason);
  final String route, when, reason;
}

class WeekData {
  const WeekData({
    required this.label,
    required this.range,
    required this.number,
    required this.earnings,
    required this.deliveries,
    required this.minutes,
    required this.fees,
    required this.tips,
    required this.tipCount,
    required this.bonuses,
    required this.paidOn,
    required this.inProgress,
    required this.food,
    required this.mart,
    required this.parcels,
    required this.cashOrders,
    required this.cashCollected,
    required this.cancelled,
    required this.cancelledPaid,
    required this.delivering,
    required this.waiting,
    required this.atPickup,
    required this.breaks,
    required this.avg4wPerHour,
    required this.zonePerHour,
    required this.onTime,
    required this.late,
    required this.onTime4w,
    required this.streak,
    required this.km,
  });

  final String label; // "14 – 20 Sep 2026"
  final String range; // "14–20 Sep"
  final int number; // ISO week 38
  final List<double> earnings; // Mon..Sun
  final List<int> deliveries, minutes;
  final double fees, tips, bonuses;
  final int tipCount;
  final String? paidOn; // "Tue 22 Sep"
  final bool inProgress;
  final int food, mart, parcels, cashOrders, cancelled;
  final double cashCollected, cancelledPaid;
  final int delivering, waiting, atPickup, breaks; // minutes
  final double avg4wPerHour, zonePerHour;
  final int onTime, onTime4w, streak;
  final List<LateDelivery> late;
  final double km;

  double get total => earnings.fold(0.0, (a, b) => a + b);
  int get deliveryCount => deliveries.fold(0, (a, b) => a + b);
  int get onlineMin => minutes.fold(0, (a, b) => a + b);
  int get activeDays => minutes.where((m) => m > 0).length;
  double get perHour => onlineMin == 0 ? 0 : total / (onlineMin / 60);
  double perHourOn(int i) => minutes[i] == 0 ? 0 : earnings[i] / (minutes[i] / 60);
  int get paidOnline => deliveryCount - cashOrders;
  int get onTimeRate => deliveryCount == 0 ? 100 : (onTime / deliveryCount * 100).round();
  double get avgPerDelivery => deliveryCount == 0 ? 0 : total / deliveryCount;

  int get _start => int.parse(label.split(' ').first);
  String get monthShort => label.split(' ')[3];

  /// "Mon 14 Sep" for weekday [i].
  String dayLabel(int i) => '${weekdays[i]} ${_start + i} $monthShort';
}

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Oldest first. Index 1 (14 – 20 Sep) is what E2 opens on.
const weeks = <WeekData>[
  WeekData(
    label: '7 – 13 Sep 2026',
    range: '7–13 Sep',
    number: 37,
    earnings: [26.10, 29.40, 24.80, 28.30, 35.60, 30.20, 0],
    deliveries: [6, 7, 6, 7, 8, 7, 0],
    minutes: [150, 165, 140, 160, 190, 170, 0],
    fees: 135.30,
    tips: 34.10,
    tipCount: 17,
    bonuses: 5.00,
    paidOn: 'Tue 15 Sep',
    inProgress: false,
    food: 30,
    mart: 8,
    parcels: 3,
    cashOrders: 10,
    cashCollected: 98.40,
    cancelled: 0,
    cancelledPaid: 0,
    delivering: 720,
    waiting: 170,
    atPickup: 85,
    breaks: 90,
    avg4wPerHour: 10.70,
    zonePerHour: 10.20,
    onTime: 39,
    late: [
      LateDelivery('Kiwi Bakery → Toul Kork', 'Wed 9 Sep · 12:31 · +5 min', 'long wait at pickup'),
      LateDelivery('Pizza Company → BKK3', 'Fri 11 Sep · 19:02 · +3 min', 'heavy traffic'),
    ],
    onTime4w: 95,
    streak: 14,
    km: 171.2,
  ),
  WeekData(
    label: '14 – 20 Sep 2026',
    range: '14–20 Sep',
    number: 38,
    earnings: [28.40, 30.69, 27.51, 33.60, 38.90, 31.30, 24.20],
    deliveries: [7, 8, 7, 8, 9, 7, 6],
    minutes: [160, 170, 155, 175, 190, 150, 120],
    fees: 171.40,
    tips: 26.70,
    tipCount: 19,
    bonuses: 16.50,
    paidOn: 'Tue 22 Sep',
    inProgress: false,
    food: 38,
    mart: 11,
    parcels: 3,
    cashOrders: 14,
    cashCollected: 146.20,
    cancelled: 1,
    cancelledPaid: 1.50,
    delivering: 830,
    waiting: 200,
    atPickup: 90,
    breaks: 105,
    avg4wPerHour: 10.90,
    zonePerHour: 10.20,
    onTime: 50,
    late: [
      LateDelivery('Aeon Mall 1 → Sen Sok', 'Thu 17 Sep · 12:48 · +6 min', 'long wait at pickup'),
      LateDelivery('Lucky Burger → BKK3', 'Sat 19 Sep · 18:22 · +4 min', 'heavy traffic'),
    ],
    onTime4w: 96,
    streak: 23,
    km: 225.0,
  ),
  WeekData(
    label: '21 – 27 Sep 2026',
    range: '21–27 Sep',
    number: 39,
    earnings: [45.35, 17.25, 41.75, 0, 0, 0, 0],
    deliveries: [7, 4, 7, 0, 0, 0, 0],
    minutes: [170, 85, 154, 0, 0, 0, 0],
    fees: 86.60,
    tips: 11.25,
    tipCount: 8,
    bonuses: 6.50,
    paidOn: null,
    inProgress: true,
    food: 13,
    mart: 3,
    parcels: 2,
    cashOrders: 4,
    cashCollected: 48.20,
    cancelled: 0,
    cancelledPaid: 0,
    delivering: 312,
    waiting: 66,
    atPickup: 31,
    breaks: 35,
    avg4wPerHour: 11.05,
    zonePerHour: 10.20,
    onTime: 18,
    late: [],
    onTime4w: 96,
    streak: 41,
    km: 79.8,
  ),
];

const defaultWeek = 1;

/// Payday for a week that is still in progress.
const nextPayoutDate = 'Tue 29 Sep';

// ── Month (E3) ──────────────────────────────────────────────────────────────
class MonthData {
  const MonthData({
    required this.name,
    required this.label,
    required this.year,
    required this.firstWeekday,
    required this.length,
    required this.daysSoFar,
    required this.earnings,
    required this.deliveries,
    required this.onTimeRate,
    required this.today,
  });
  final String name; // "September"
  final String label; // "September 2026 · 1–23 Sep"
  final int year;
  final int firstWeekday; // 0 = Mon
  final int length; // days in month
  final int daysSoFar; // 23 (month to date) or length
  final List<double> earnings; // index 0 = day 1, length == daysSoFar
  final List<int> deliveries;
  final int onTimeRate;
  final int? today; // highlighted day

  double get total => earnings.fold(0.0, (a, b) => a + b);
  int get deliveryCount => deliveries.fold(0, (a, b) => a + b);
  int get activeDays => earnings.where((e) => e > 0).length;
  double get avgPerActiveDay => activeDays == 0 ? 0 : total / activeDays;
  List<int> get offDays => [
    for (var i = 0; i < earnings.length; i++)
      if (earnings[i] == 0) i + 1,
  ];
  int get bestDay {
    var b = 0;
    for (var i = 1; i < earnings.length; i++) {
      if (earnings[i] > earnings[b]) b = i;
    }
    return b + 1;
  }

  /// "On pace for about $X" — avg per active day × expected active days, rounded to $5.
  double get pace => (avgPerActiveDay * 28 / 5).round() * 5.0;
  double totalUpTo(int day) => earnings.take(day).fold(0.0, (a, b) => a + b);
  String get short => name.substring(0, 3);
}

List<double> _augEarnings() {
  const sundays = {2, 9, 16, 23, 30};
  final raw = [for (var d = 1; d <= 31; d++) sundays.contains(d) ? 0.0 : 22 + ((d * 37) % 13).toDouble()];
  final sum = raw.fold(0.0, (a, b) => a + b);
  return [for (final r in raw) (r * 701 / sum * 100).roundToDouble() / 100];
}

final months = <MonthData>[
  MonthData(
    name: 'August',
    label: 'August 2026',
    year: 2026,
    firstWeekday: 5, // 1 Aug 2026 is a Saturday
    length: 31,
    daysSoFar: 31,
    earnings: _augEarnings(),
    deliveries: [for (final e in _augEarnings()) (e / 4.1).round()],
    onTimeRate: 95,
    today: null,
  ),
  MonthData(
    name: 'September',
    label: 'September 2026 · 1–23 Sep',
    year: 2026,
    firstWeekday: 1, // 1 Sep 2026 is a Tuesday
    length: 30,
    daysSoFar: 23,
    earnings: [
      27.50, 31.80, 29.40, 36.90, 26.40, 0, // 1–6
      ...weeks[0].earnings, // 7–13
      ...weeks[1].earnings, // 14–20
      ...weeks[2].earnings.take(3), // 21–23
    ],
    deliveries: [6, 7, 7, 8, 6, 0, ...weeks[0].deliveries, ...weeks[1].deliveries, ...weeks[2].deliveries.take(3)],
    onTimeRate: 96,
    today: 23,
  ),
];

const defaultMonth = 1;

/// Last 6 months bars (E3); the current month comes from [months].
const pastMonthTotals = <(String, double)>[('Apr', 512), ('May', 588), ('Jun', 641), ('Jul', 690)];

// ── Payouts (E5 / E14 / E17) ─────────────────────────────────────────────────
enum PayoutKind { weekly, cashOut, settled }

class PayoutEntry {
  const PayoutEntry({
    required this.kind,
    required this.date,
    required this.time,
    required this.group,
    required this.amount,
    required String ref,
    String method = 'ABA Bank ••• 4821',
    this.period = '',
    this.deliveries = 0,
    this.fees = 0,
    this.tips = 0,
    this.bonuses = 0,
    this.cash = 0,
    this.requested = '',
    this.fee = 0,
    this.orders = 0,
    this.paidWith = '',
  })  : _ref = ref,
        _method = method;
  final PayoutKind kind;
  final String date, time; // "Tue 22 Sep", "09:02"
  final String group; // "SEPTEMBER 2026"
  final double amount; // settled entries are positive here, shown as −
  final String _ref, _method;

  /// The history is written for account ••• 4821; payouts go to the signed-in
  /// driver's own bank account, so references and method use its last digits.
  static String _acct(String s) => s.replaceAll('4821', DriverAccounts.current.bankMasked.replaceAll(RegExp(r'\D'), ''));
  String get ref => _acct(_ref);
  String get method => _acct(_method);
  // weekly
  final String period;
  final int deliveries;
  final double fees, tips, bonuses, cash;
  // cash-out
  final String requested;
  final double fee;
  // settled
  final int orders;
  final String paidWith;

  double get signed => kind == PayoutKind.settled ? -amount : amount;
}

const _payouts = <PayoutEntry>[
  PayoutEntry(
    kind: PayoutKind.weekly,
    date: 'Tue 22 Sep',
    time: '09:02',
    group: 'SEPTEMBER 2026',
    amount: 214.60,
    ref: 'PO-2026-0922-4821',
    period: '14–20 Sep',
    deliveries: 52,
    fees: 171.60,
    tips: 33.00,
    bonuses: 10.00,
  ),
  PayoutEntry(
    kind: PayoutKind.cashOut,
    date: 'Thu 18 Sep',
    time: '18:41',
    group: 'SEPTEMBER 2026',
    amount: 30.00,
    ref: 'CO-2026-0918-0112',
    requested: '18:39',
    fee: 0.50,
  ),
  PayoutEntry(
    kind: PayoutKind.weekly,
    date: 'Tue 15 Sep',
    time: '09:05',
    group: 'SEPTEMBER 2026',
    amount: 174.40,
    ref: 'PO-2026-0915-4821',
    period: '7–13 Sep',
    deliveries: 41,
    fees: 135.30,
    tips: 34.10,
    bonuses: 5.00,
  ),
  PayoutEntry(
    kind: PayoutKind.settled,
    date: 'Sat 13 Sep',
    time: '20:12',
    group: 'SEPTEMBER 2026',
    amount: 36.50,
    ref: 'CS-2026-0913-0077',
    period: '11–13 Sep',
    orders: 2,
    paidWith: 'KHQR · ABA Mobile',
  ),
  PayoutEntry(
    kind: PayoutKind.weekly,
    date: 'Tue 8 Sep',
    time: '09:01',
    group: 'SEPTEMBER 2026',
    amount: 152.00,
    ref: 'PO-2026-0908-4821',
    period: '1–6 Sep',
    deliveries: 34,
    fees: 112.20,
    tips: 34.80,
    bonuses: 5.00,
  ),
  PayoutEntry(
    kind: PayoutKind.weekly,
    date: 'Tue 1 Sep',
    time: '09:03',
    group: 'AUGUST 2026',
    amount: 198.30,
    ref: 'PO-2026-0901-4821',
    period: '25–31 Aug',
    deliveries: 49,
    fees: 161.70,
    tips: 26.60,
    bonuses: 10.00,
  ),
  PayoutEntry(
    kind: PayoutKind.weekly,
    date: 'Tue 25 Aug',
    time: '09:04',
    group: 'AUGUST 2026',
    amount: 181.75,
    ref: 'PO-2026-0825-4821',
    period: '18–24 Aug',
    deliveries: 45,
    fees: 148.50,
    tips: 23.25,
    bonuses: 10.00,
  ),
];

/// Totals for 2026 shown on E14 (most of the year's payouts aren't listed).
const yearTotals = <PayoutKind?, (double, int)>{
  null: (5842.10, 38),
  PayoutKind.weekly: (5781.60, 35),
  PayoutKind.cashOut: (30.00, 1),
  PayoutKind.settled: (36.50, 1),
};

// ── Payout methods (E5 / E6 / E7 / E8) ───────────────────────────────────────
class BankOption {
  const BankOption({
    required this.code,
    required this.name,
    required this.sub,
    required this.color,
    this.wallet = false,
    this.instant = false,
    this.isNew = false,
  });
  final String code, name, sub;
  final Color color;
  final bool wallet, instant, isNew;

  /// "ACLEDA ••• 6789" style prefix for the hero chip.
  String get shortName => name.split(' ').first.toUpperCase();
}

const bankOptions = <BankOption>[
  BankOption(code: 'ABA', name: 'ABA Bank', sub: 'Instant · free', color: Color(0xFF0B5C6B), instant: true),
  BankOption(code: 'AC', name: 'ACLEDA Bank', sub: 'Instant · free', color: Color(0xFF123B87), instant: true),
  BankOption(code: 'CNB', name: 'Canadia Bank', sub: '1 business day', color: Color(0xFFC8102E)),
  BankOption(code: 'PB', name: 'Prince Bank', sub: '1 business day', color: Color(0xFF3B2A7A)),
  BankOption(code: 'W', name: 'Wing Money', sub: 'Instant · free', color: Color(0xFF7CB342), wallet: true, instant: true),
  BankOption(code: 'TM', name: 'TrueMoney', sub: 'Instant · \$0.10 fee', color: Color(0xFFF26522), wallet: true, instant: true),
  BankOption(code: 'KHQR', name: 'Bakong (KHQR)', sub: 'Any Bakong-linked account', color: Color(0xFFE1251B), wallet: true, instant: true, isNew: true),
];

BankOption bankByName(String name) => bankOptions.firstWhere((b) => b.name == name);

class PayoutMethod {
  const PayoutMethod({required this.bank, required this.masked, this.holder = '', this.currency = 'USD', this.phone = false});
  final BankOption bank;
  final String masked; // "••• 4821" / "+855 12 ••• 678"
  final String holder;
  final String currency;
  final bool phone;

  String get name => bank.name;

  /// "Savings ••• 4821 · Sokha Chan"
  String get sub => phone ? masked : (holder.isEmpty ? 'Savings $masked' : 'Savings $masked · $holder');

  /// "ABA ••• 4821" — hero chip / DriverStore.payoutAccount.
  String get short => '${bank.shortName} ${masked.replaceAll(RegExp(r'^.*?•••'), '•••')}';

  /// "ABA Bank ••• 4821"
  String get long => '${bank.name} ${masked.replaceAll(RegExp(r'^.*?•••'), '•••')}';
}

/// Masks an account number to its last 4 digits: "••• 6789".
String maskAccount(String digits) {
  final d = digits.replaceAll(RegExp(r'\D'), '');
  return '••• ${d.length <= 4 ? d : d.substring(d.length - 4)}';
}

// ── Module state ─────────────────────────────────────────────────────────────
class EarningsState extends ChangeNotifier {
  EarningsState._();
  static final instance = EarningsState._();

  // Weekly goal (E2 / E2e)
  double weeklyGoal = 250;
  bool goalReminder = true;

  void setGoal(double goal, {required bool remind}) {
    weeklyGoal = goal;
    goalReminder = remind;
    notifyListeners();
  }

  // Payout methods (E5)
  final methods = _methodsFor(DriverAccounts.current);

  static List<PayoutMethod> _methodsFor(DriverAccount a) => [
        PayoutMethod(bank: bankByName('ABA Bank'), masked: a.bankMasked, holder: a.name),
        PayoutMethod(bank: bankByName('Wing Money'), masked: a.walletMasked, phone: true),
      ];

  /// Signed-in driver's payout methods (ABA default + Wing on their phone).
  void applyAccount(DriverAccount a) {
    methods
      ..clear()
      ..addAll(_methodsFor(a));
    defaultMethod = 0;
    notifyListeners();
  }
  int defaultMethod = 0;
  PayoutMethod get payoutMethod => methods[defaultMethod];

  bool isAdded(BankOption b) => methods.any((m) => m.bank.name == b.name);

  void addMethod(PayoutMethod m, {required bool makeDefault}) {
    methods.insert(0, m);
    defaultMethod = makeDefault ? 0 : defaultMethod + 1;
    _syncStore();
  }

  void setDefault(int i) {
    defaultMethod = i;
    _syncStore();
  }

  void _syncStore() {
    DriverStore.instance.payoutAccount = payoutMethod.short;
    DriverStore.instance.touch();
    notifyListeners();
  }

  // Payout history (E14)
  final List<PayoutEntry> payouts = [..._payouts];
  int _seq = 417;

  String nextRef(String prefix) => '$prefix-230926-${(_seq++).toString().padLeft(4, '0')}';

  void addPayout(PayoutEntry e) {
    payouts.insert(0, e);
    notifyListeners();
  }

  (double, int) totalsFor(PayoutKind? kind) {
    final base = yearTotals[kind]!;
    final added = payouts.take(payouts.length - _payouts.length).where((e) => kind == null ? e.kind != PayoutKind.settled : e.kind == kind);
    return (base.$1 + added.fold(0.0, (a, e) => a + e.amount), base.$2 + added.length);
  }

  // Hub code issued (E13c) — cash still to be paid at the counter.
  bool hubCodeIssued = false;
  void issueHubCode() {
    hubCodeIssued = true;
    notifyListeners();
  }
}

// ── Wallet helpers ───────────────────────────────────────────────────────────
const instantFee = 0.50;

/// E5: next payout = earnings not yet paid out − cash the driver owes Red Ant.
double get nextPayout {
  final s = DriverStore.instance;
  final v = s.walletBalance - s.cashHeld;
  return v < 0 ? 0 : v;
}

String nowHm([int addMinutes = 0]) {
  final t = DateTime.now().add(Duration(minutes: addMinutes));
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// Notifies only when DriverStore values that Earnings shows change (the store
/// itself ticks every second while on shift).
class StoreSignal extends ChangeNotifier {
  StoreSignal._() {
    _sig = _compute();
    DriverStore.instance.addListener(_check);
  }
  static final instance = StoreSignal._();
  late String _sig;

  static String _compute() {
    final s = DriverStore.instance;
    return [s.earningsToday, s.tripsToday, s.onlineToday, s.walletBalance, s.cashHeld, s.payoutAccount, s.completed.length].join('|');
  }

  void _check() {
    final n = _compute();
    if (n != _sig) {
      _sig = n;
      notifyListeners();
    }
  }
}

/// Listen to this in Earnings screens.
final earningsListenable = Listenable.merge([StoreSignal.instance, EarningsState.instance]);

/// Figma E2/E2e "about N more deliveries" works out at ~\$7 per extra delivery.
const extraPerDelivery = 7.0;

// ── Completed deliveries filter (E4 / E4f) ───────────────────────────────────
/// Tip can still be added for 24 h: today's untipped deliveries after 10:00.
bool isTipPending(CompletedDelivery d) => d.tip == 0 && d.day == Mock.today && d.time.compareTo('10:00') >= 0;

class DeliveryFilter {
  const DeliveryFilter({this.sort = 0, this.payment = 0, this.only = const {}});
  final int sort; // 0 newest · 1 highest earnings · 2 longest distance
  final int payment; // 0 all · 1 cash · 2 online
  final Set<int> only; // 0 with tip · 1 peak hour · 2 tip pending

  bool get isDefault => sort == 0 && payment == 0 && only.isEmpty;

  List<CompletedDelivery> apply(Iterable<CompletedDelivery> list) {
    final out = list.where((d) {
      if (payment == 1 && !d.cash) return false;
      if (payment == 2 && d.cash) return false;
      if (only.contains(0) && d.tip <= 0) return false;
      if (only.contains(1) && d.bonus <= 0) return false;
      if (only.contains(2) && !isTipPending(d)) return false;
      return true;
    }).toList();
    if (sort == 1) out.sort((a, b) => b.total.compareTo(a.total));
    if (sort == 2) out.sort((a, b) => b.km.compareTo(a.km));
    return out;
  }
}

const sortLabels = ['Newest first', 'Highest earnings', 'Longest distance'];
const sortSubs = ['Latest delivery at the top', 'Biggest payout first', 'Most kilometres first'];
const sortedByLabels = ['', 'Sorted by highest earnings', 'Sorted by longest distance'];

/// Week 36 (1 – 6 Sep) — only shown as a row on E4 · September.
const week36 = (label: '1 – 6 Sep', range: '1–6 Sep', number: 36, deliveries: 34, total: 152.00, km: 138.0);
