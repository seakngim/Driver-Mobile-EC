import 'package:flutter/foundation.dart';

import '../../data/driver_store.dart';
import '../../data/models.dart';
import '../../data/mock_data.dart';

/// Snapshot of a finished shift (S2 · Shift summary, D0 "worked · ended").
class ShiftSummary {
  const ShiftSummary({
    required this.startedAt,
    required this.endedAt,
    required this.worked,
    required this.trips,
    required this.fees,
    required this.tips,
    required this.bonus,
    required this.distanceKm,
    required this.acceptance,
    required this.cashHeld,
    required this.cashOrders,
    this.reason,
  });
  final DateTime startedAt, endedAt;
  final Duration worked;
  final int trips, acceptance, cashOrders;
  final double fees, tips, bonus, distanceKm, cashHeld;
  final String? reason;
  double get total => fees + tips + bonus;
}

/// Home-only UI state that the shared [DriverStore] doesn't keep:
/// today's break allowance, break preferences and the last shift summary.
class HomeState extends ChangeNotifier {
  HomeState._();
  static final instance = HomeState._();

  /// B1 · "Break allowance today · X of 60 min".
  static const breakAllowance = 60;
  int breakUsed = 0;
  int get breakLeftToday => (breakAllowance - breakUsed).clamp(0, breakAllowance);

  bool remindBeforeEnd = true;
  bool autoOnline = true;

  ShiftSummary? lastShift;

  void setRemind(bool v) {
    remindBeforeEnd = v;
    notifyListeners();
  }

  void setAutoOnline(bool v) {
    autoOnline = v;
    notifyListeners();
  }

  /// B1 → B2.
  void startBreak(int minutes) {
    breakUsed = (breakUsed + minutes).clamp(0, breakAllowance);
    DriverStore.instance.takeBreak(minutes);
    notifyListeners();
  }

  /// B2 "End break & go online": unused minutes go back to the allowance.
  void endBreakEarly() {
    final s = DriverStore.instance;
    final unused = s.breakLeft.inMinutes;
    breakUsed = (breakUsed - unused).clamp(0, breakAllowance);
    s.endBreak();
    notifyListeners();
  }

  /// S1 → S2: snapshot today's numbers, then end the shift in the store.
  ShiftSummary endShift({String? reason}) {
    final s = DriverStore.instance;
    // Already ended (e.g. a second End shift sheet): keep the real summary.
    final prev = lastShift;
    if (s.shift == ShiftState.off && prev != null) return prev;
    final today = s.completed.where((c) => c.day == Mock.today);
    final summary = ShiftSummary(
      startedAt: s.shiftStartedAt,
      endedAt: DateTime.now(),
      worked: s.shiftElapsed,
      trips: s.tripsToday,
      fees: s.deliveryFeesToday,
      tips: s.tipsToday,
      bonus: s.bonusToday,
      distanceKm: today.fold(0.0, (a, c) => a + c.km),
      acceptance: s.acceptance,
      cashHeld: s.cashHeld,
      cashOrders: today.where((c) => c.cash).length,
      reason: reason,
    );
    lastShift = summary;
    s.endShift();
    notifyListeners();
    return summary;
  }

  /// D0 "Start shift".
  void startShift() {
    breakUsed = 0;
    DriverStore.instance.startShift();
    notifyListeners();
  }
}

/// "09:45"
String clock(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "02:15" (hours:minutes of a duration).
String hhmm(Duration d) => '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}';
