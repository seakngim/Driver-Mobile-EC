import 'dart:async';

import 'package:flutter/foundation.dart';

import 'driver_account.dart';
import 'geo.dart' show driveMin;
import 'mock_data.dart';
import 'models.dart';

export 'geo.dart' show avgCityKmh, driveMin;

/// App-wide mock state (front-end only). Screens listen with
/// `ListenableBuilder(listenable: DriverStore.instance, ...)`.
class DriverStore extends ChangeNotifier {
  DriverStore._() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }
  static final instance = DriverStore._();

  late final Timer _timer;

  // ── Shift / online (D0 off shift · D1 on shift · B1/B2 break · S1/S2 end) ──
  ShiftState shift = ShiftState.on;
  bool get online => shift == ShiftState.on;

  /// Mock "now" for the shift clock: shift started 2h 14m 36s ago (Figma D1).
  DateTime shiftStartedAt = DateTime.now().subtract(const Duration(hours: 2, minutes: 14, seconds: 36));
  static const shiftLength = Duration(hours: 8); // 07:00 – 15:00
  /// When the last shift ended (null while on shift / on a break).
  DateTime? shiftEndedAt;

  /// Time worked this shift, breaks excluded. Frozen once the shift ends, so
  /// the summary and Home show what was worked — never a reset 0m.
  Duration get shiftElapsed {
    final d = (shiftEndedAt ?? DateTime.now()).difference(shiftStartedAt) - _breakTotal - _breakRunning;
    return d.isNegative ? Duration.zero : d;
  }

  Duration get _breakRunning => _breakStartedAt == null ? Duration.zero : DateTime.now().difference(_breakStartedAt!);
  Duration get shiftLeft {
    final l = shiftLength - shiftElapsed;
    return l.isNegative ? Duration.zero : l;
  }

  Duration _breakTotal = Duration.zero;
  DateTime? breakEndsAt;
  DateTime? _breakStartedAt;
  int breakMinutes = 0;
  Duration get breakLeft {
    final e = breakEndsAt;
    if (e == null) return Duration.zero;
    final l = e.difference(DateTime.now());
    return l.isNegative ? Duration.zero : l;
  }

  void startShift() {
    shift = ShiftState.on;
    shiftStartedAt = DateTime.now();
    shiftEndedAt = null;
    _breakTotal = Duration.zero;
    notifyListeners();
  }

  void takeBreak(int minutes) {
    shift = ShiftState.onBreak;
    breakMinutes = minutes;
    _breakStartedAt = DateTime.now();
    breakEndsAt = DateTime.now().add(Duration(minutes: minutes));
    notifyListeners();
  }

  void endBreak() {
    if (_breakStartedAt != null) _breakTotal += DateTime.now().difference(_breakStartedAt!);
    _breakStartedAt = null;
    breakEndsAt = null;
    shift = ShiftState.on;
    notifyListeners();
  }

  void endShift() {
    if (shift == ShiftState.off) return;
    if (shift == ShiftState.onBreak) endBreak();
    shiftEndedAt = DateTime.now();
    shift = ShiftState.off;
    notifyListeners();
  }

  // ── Today (D1 / E1) — derived from today's completed trips so Home,
  // Earnings and the shift summary always agree.
  List<CompletedDelivery> get completedToday => completed.where((c) => c.day == Mock.today).toList();
  int get tripsToday => completedToday.length;
  double get deliveryFeesToday => completedToday.fold(0.0, (a, c) => a + c.fee);
  double get tipsToday => completedToday.fold(0.0, (a, c) => a + c.tip);
  double get bonusToday => completedToday.fold(0.0, (a, c) => a + c.bonus);
  double get earningsToday => deliveryFeesToday + tipsToday + bonusToday;
  double get kmToday => completedToday.fold(0.0, (a, c) => a + c.km);
  String onlineToday = '2h 14m';
  int acceptance = DriverAccounts.current.acceptance;
  double rating = DriverAccounts.current.rating;

  /// Signed-in driver's rating, acceptance and payout account.
  void applyAccount(DriverAccount a) {
    acceptance = a.acceptance;
    rating = a.rating;
    payoutAccount = 'ABA ${a.bankMasked}';
    notifyListeners();
  }

  /// Wallet (E5): available to cash out, cash in hand owed to Red Ant
  /// (Figma E1 / E5 / E11: $48.20).
  double walletBalance = 86.40;
  double cashHeld = 48.20;
  String payoutAccount = Mock.payoutAccount;

  // ── Jobs (AO1 · O1 → O7) ─────────────────────────────────────
  final available = [
    for (final j in Mock.available()) j..dueAt = DateTime.now().add(Duration(minutes: dueMinutes(j))),
  ];

  /// Minutes promised to the customer: ride to the store and on to them + 15.
  static int dueMinutes(DeliveryJob j) => driveMin(j.totalKm) + 15;

  /// Rain bonus window from the dispatch notice (n4).
  static const rainFrom = 14, rainTo = 19;
  static const rainBonus = 0.30;
  DeliveryJob? current;
  final completed = Mock.completed().toList();

  List<DeliveryJob> get offers => available.where((j) => j.status == JobStatus.offered).toList();
  DeliveryJob? job(String id) => available.where((j) => j.id == id).firstOrNull ?? (current?.id == id ? current : null);

  void accept(String id) {
    final j = job(id);
    if (j == null) return;
    j.status = JobStatus.toStore;
    j.isNew = false;
    j.dueAt = DateTime.now().add(Duration(minutes: dueMinutes(j)));
    current = j;
    acceptance = (acceptance + 1).clamp(0, 100);
    notifyListeners();
  }

  void reject(String id, String reason) {
    final j = job(id);
    if (j == null) return;
    j.status = JobStatus.rejected;
    j.rejectReason = reason;
    notifyListeners();
  }

  void arriveAtStore() => _setCurrent(JobStatus.atStore);
  void pickedUp() => _setCurrent(JobStatus.delivering);
  void arrivedAtCustomer() => _setCurrent(JobStatus.arrived);

  void setProofPhoto(bool v) {
    current?.proofPhoto = v;
    notifyListeners();
  }

  /// O7 — moves the job into today's completed list and adds the earnings.
  /// [minutes] = trip time from accept to hand-over (see tripMinutes in drive_sim).
  void completeDelivery({int? minutes}) {
    final j = current;
    if (j == null) return;
    final now = DateTime.now();
    j.rainBonus = now.hour >= rainFrom && now.hour < rainTo ? rainBonus : 0;
    j.status = JobStatus.delivered;
    walletBalance += j.earnings;
    if (j.cash) cashHeld += j.cashToCollect;
    completed.insert(
      0,
      CompletedDelivery(
        id: j.id,
        day: Mock.today,
        time: _hhmm(DateTime.now()),
        store: j.store,
        dropoff: j.dropoff,
        km: j.totalKm,
        minutes: minutes ?? driveMin(j.totalKm),
        fee: j.fee,
        tip: j.tip,
        bonus: j.peakBonus + j.rainBonus,
        cash: j.cash,
        kind: j.kind,
      ),
    );
    notifyListeners();
  }

  /// After O7 "Back to home" — clears the finished job.
  void clearCurrent() {
    current = null;
    notifyListeners();
  }

  void _setCurrent(JobStatus s) {
    final j = current;
    if (j == null) return;
    j.status = s;
    notifyListeners();
  }

  // ── Wallet actions (E9 cash out · E11 settle cash) ───────────
  void cashOut(double amount) {
    walletBalance = (walletBalance - amount).clamp(0, double.infinity);
    notifyListeners();
  }

  void settleCash() {
    cashHeld = 0;
    notifyListeners();
  }

  // ── Notifications (D2) ───────────────────────────────────────
  final notices = Mock.notices();
  int get unreadCount => notices.where((n) => n.unread).length;

  void markRead(String id) {
    for (final n in notices) {
      if (n.id == id) n.unread = false;
    }
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notices) {
      n.unread = false;
    }
    notifyListeners();
  }

  /// Lets screens refresh after editing a model in place.
  void touch() => notifyListeners();

  void _tick() {
    if (shift == ShiftState.onBreak && breakLeft == Duration.zero) {
      endBreak();
      return;
    }
    var changed = shift != ShiftState.off;
    for (final j in available) {
      if (j.status == JobStatus.offered && j.isNew && j.acceptWithin > 0 && online) {
        j.acceptWithin--;
        changed = true;
        if (j.acceptWithin == 0) _miss(j);
      }
    }
    if (changed) notifyListeners();
  }

  /// Seconds a new order request stays open (AO1 / O1 ring).
  static const offerSeconds = 25;

  /// Order whose request just ran out (the shell shows the toast once).
  final missedOffer = ValueNotifier<String?>(null);

  /// Countdown hit 0 → the request goes to another driver: the card leaves
  /// Available orders, acceptance drops by 1, and a few seconds later the
  /// next nearby order becomes the new request (while still online).
  void _miss(DeliveryJob j) {
    j.status = JobStatus.missed;
    j.isNew = false;
    acceptance = (acceptance - 1).clamp(0, 100);
    missedOffer.value = j.id;
    Timer(const Duration(seconds: 8), _nextOffer);
  }

  void _nextOffer() {
    if (!online || current != null) return;
    if (available.any((j) => j.status == JobStatus.offered && j.isNew)) return;
    final next = available.where((j) => j.status == JobStatus.offered).firstOrNull;
    if (next == null) return;
    next
      ..isNew = true
      ..acceptWithin = offerSeconds
      ..dueAt = DateTime.now().add(Duration(minutes: dueMinutes(next)));
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}

String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "$12.40", "$2,318.40"
String money(double v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${neg ? '−' : ''}\$$whole.${parts[1]}';
}

/// "157,850 KHR"
String khr(double usd) {
  final r = (usd * Mock.khrRate / 50).round() * 50;
  return '${r.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')} KHR';
}

/// 0:45 / 02:14:36
String mmss(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
String hhmmss(Duration d) =>
    '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// "5h 45m"
String hm(Duration d) => d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m' : '${d.inMinutes}m';

/// Road distance: "680 m" under 1 km, else "3.2 km".
String km(double v) => v < 0.995 ? '${(v * 100).round() * 10} m' : '${v.toStringAsFixed(1)} km';
