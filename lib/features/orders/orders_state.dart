import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'orders_widgets.dart';

/// One chat bubble (C1). [text] is an English template that is translated
/// with [args] when [translate] is true (seeded / quick-reply messages);
/// typed messages are shown as written.
class ChatMsg {
  ChatMsg(this.text, {required this.mine, required this.time, this.args = const {}, this.translate = true, this.read = false});
  final String text;
  final bool mine;
  final String time;
  final Map<String, Object> args;
  final bool translate;
  bool read;
}

/// Delivery milestones recorded for the status timeline (T2).
enum Stage { accepted, atStore, pickedUp, arrived, delivered }

/// Local state of the Orders module (front-end only): milestone times,
/// pickup checklist, chat threads, ratings. Also turns offers whose
/// countdown reached 0 into "missed".
class OrdersState extends ChangeNotifier {
  OrdersState._() {
    DriverStore.instance.addListener(_onStore);
  }
  static final instance = OrdersState._();

  final _times = <String, Map<Stage, DateTime>>{};
  final _checked = <String, Set<int>>{};
  final _chats = <String, List<ChatMsg>>{};
  final _ratings = <String, int>{};

  /// Jobs that ran out of time in the last moments (for the O1 toast).
  final missed = <String>{};

  // ── Milestones ────────────────────────────────────────────────
  void mark(String id, Stage s) {
    (_times[id] ??= {})[s] = DateTime.now();
    notifyListeners();
  }

  DateTime? at(String id, Stage s) => _times[id]?[s];

  /// Records "accepted" the first time an active job is seen (jobs can be
  /// accepted from other modules too).
  void ensureAccepted(String id) {
    final m = _times[id] ??= {};
    m.putIfAbsent(Stage.accepted, DateTime.now);
  }

  // ── Pickup checklist (O4) ─────────────────────────────────────
  Set<int> checked(String id) => _checked[id] ??= {};
  void toggleCheck(String id, int i) {
    final s = checked(id);
    s.contains(i) ? s.remove(i) : s.add(i);
    notifyListeners();
  }

  // ── Chat (C1) ─────────────────────────────────────────────────
  List<ChatMsg> chat(DeliveryJob j) => _chats[j.id] ??= _seed(j);

  List<ChatMsg> _seed(DeliveryJob j) {
    final first = j.customer.split(' ').first;
    final picked = j.status == JobStatus.delivering || j.status == JobStatus.arrived || j.status == JobStatus.delivered;
    return [
      ChatMsg('Hi! I’m at home — the blue gate next to the pharmacy.', mine: false, time: '09:52'),
      if (picked) ...[
        ChatMsg(
          'Hi {name}, I’ve picked up your order. About {min} minutes away.',
          mine: true,
          time: '09:53',
          args: {'name': first, 'min': remainingMin(j)},
          read: true,
        ),
        ChatMsg('Great, please call me when you arrive.', mine: false, time: '09:54'),
        ChatMsg('Sure, see you soon!', mine: true, time: '09:54', read: true),
      ],
    ];
  }

  /// Sends a message; the mock customer reads it and answers 2 s later.
  void send(DeliveryJob j, String text, {bool translate = false}) {
    final list = chat(j);
    final msg = ChatMsg(text, mine: true, time: hhmm(DateTime.now()), translate: translate);
    list.add(msg);
    notifyListeners();
    Timer(const Duration(seconds: 2), () {
      msg.read = true;
      list.add(ChatMsg('Okay, thank you!', mine: false, time: hhmm(DateTime.now())));
      notifyListeners();
    });
  }

  // ── Rating (O7) ───────────────────────────────────────────────
  int rating(String id) => _ratings[id] ?? 0;
  void rate(String id, int stars) {
    _ratings[id] = stars;
    notifyListeners();
  }

  // ── Missed offers ─────────────────────────────────────────────
  void _onStore() {
    final expired = DriverStore.instance.available.where((j) => j.status == JobStatus.offered && j.acceptWithin <= 0).toList();
    if (expired.isEmpty) return;
    scheduleMicrotask(() {
      for (final j in expired) {
        if (j.status != JobStatus.offered) continue;
        j.status = JobStatus.missed;
        j.isNew = false;
        missed.add(j.id);
      }
      DriverStore.instance.touch();
      notifyListeners();
    });
  }
}

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
