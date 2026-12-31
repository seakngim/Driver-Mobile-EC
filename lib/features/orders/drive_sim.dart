import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/driver_store.dart';
import '../../data/geo.dart';
import '../../core/i18n/tr.dart';
import '../../data/models.dart';
import 'orders_widgets.dart';

/// Mock GPS while driving (front-end only). When the current job is
/// "to store" or "delivering", the driver's position moves along the road
/// route; screens listen to this to move the puck, grey out the driven part
/// and update the remaining km / minutes.
///
/// Speed model (real-world physics, then × [speedUp] for playback):
/// * pulls away from 0 (≈1.8 m/s²) and brakes smoothly (≈2.5 m/s²);
/// * cruises at 26–38 km/h, changing every ~200 m, with slow traffic
///   (14–22 km/h) on about a third of the blocks;
/// * slows to ~15 km/h for each turn (~22 km/h for a slight turn);
/// * stops at some junctions for a red light (6–25 s), also on straight roads;
/// * brakes to 0 km/h at the destination.
/// At 1× (default) the puck moves at exactly the speed shown, in real time.
class DriveSim extends ChangeNotifier {
  DriveSim._() {
    DriverStore.instance.addListener(_sync);
    _sync();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }
  static final instance = DriveSim._();

  static const _dist = Distance();
  static const turnKmh = 15.0, slightKmh = 22.0;
  static const _accel = 1.8, _brake = 2.5; // m/s²
  static const speeds = [1.0, 2.0, 5.0, 10.0];

  /// Playback multiplier (1 = real time, the default).
  double speedUp = 1;
  bool paused = false;

  /// Speed shown on the speedometer (real-world km/h, before [speedUp]).
  double get currentKmh => _v * 3.6;
  double _v = 0; // m/s

  /// Seconds left waiting at a red light (0 = moving).
  double _wait = 0;
  bool get stoppedAtLight => _wait > 0;

  late final Timer _timer;
  String? _jobId;
  JobStatus? _leg;
  List<LatLng> _path = const [];
  double _lengthM = 0;

  /// Manoeuvres on the leg: (metres from the start, direction) with
  /// direction -2 turn left, -1 slight left, 1 slight right, 2 turn right.
  List<(double, int)> _turns = const [];

  /// Red lights on the leg: (metres from the start, seconds to wait).
  List<(double, double)> _lights = const [];
  final Set<int> _stopped = {};

  /// Cruise speed per ~200 m block (km/h).
  List<double> _cruise = const [32];

  /// Per order: simulated (real-world) seconds on the road — red lights
  /// included — and metres driven, over both legs. Used for "Trip time".
  final Map<String, (double, double)> _trip = {};

  /// (seconds, metres) driven for order [id].
  (double, double) tripFor(String id) => _trip[id] ?? (0, 0);

  /// 0–1 along the current leg.
  double progress = 0;
  double get _pos => progress * _lengthM;

  /// Paused while the GPS-lost screen (T4) is open.
  bool gpsLost = false;

  /// Free drive with no order (e.g. HZ1 "Navigate to a hot zone"): its id.
  String? _freeId;
  String? get freeId => _freeId;

  bool get driving => _freeId != null || _leg == JobStatus.toStore || _leg == JobStatus.delivering;

  /// True when the free drive [id] is running.
  bool isFree(String id) => _freeId == id;

  /// Drive [path] with no order (hot-zone navigation). An order being
  /// driven always wins — this does nothing then.
  void startFree(String id, List<LatLng> path) {
    if (_leg == JobStatus.toStore || _leg == JobStatus.delivering) return;
    if (_freeId == id) return;
    _freeId = id;
    _path = path;
    paused = false;
    _prepare();
    notifyListeners();
  }

  void stopFree() {
    if (_freeId == null) return;
    _freeId = null;
    _path = const [];
    _prepare();
    notifyListeners();
  }
  bool get arrived => driving && progress >= 1;

  /// True when [j] is the job being driven and on the given leg.
  bool isFor(DeliveryJob j, JobStatus leg) => _jobId == j.id && _leg == leg;

  List<LatLng> get path => _path;
  LatLng get position => _path.isEmpty ? Geo.driver : alongPath(_path, progress);
  List<LatLng> get driven => _path.isEmpty ? const [] : splitPath(_path, progress).$1;
  List<LatLng> get remaining => _path.isEmpty ? const [] : splitPath(_path, progress).$2;

  /// Heading in radians (0 = north), for rotating the driver puck.
  double get heading {
    if (_path.length < 2) return 0;
    final a = alongPath(_path, math.max(0, progress - 0.002));
    final b = alongPath(_path, math.min(1, progress + 0.01));
    if (a == b) return 0;
    return _dist.bearing(a, b) * math.pi / 180;
  }

  /// Next manoeuvre on the remaining route: (metres to it, direction — see
  /// [_turns]), or (metres to the end, 0) when there are no more turns.
  (double, int) get nextTurn {
    final pos = _pos;
    for (final (at, dir) in _turns) {
      if (at > pos + 2) return (at - pos, dir);
    }
    return (math.max(0, _lengthM - pos), 0);
  }

  /// Exact road distance still to drive on this leg.
  double get remainingKm => math.max(0, _lengthM - _pos) / 1000;

  /// Minutes left at the average city speed (same rule as every ETA in the app).
  int get remainingMin => driveMin(remainingKm);

  void _sync() {
    final j = DriverStore.instance.current;
    final leg = j?.status;
    if (j?.id == _jobId && leg == _leg) return;
    _jobId = j?.id;
    _leg = leg;
    final orderLeg = leg == JobStatus.toStore || leg == JobStatus.delivering;
    if (!orderLeg && _freeId != null) return; // keep the hot-zone drive
    _freeId = null;
    _path = switch (leg) {
      JobStatus.toStore => Geo.approach(j!.storeAt),
      JobStatus.delivering => j!.path,
      _ => const [],
    };
    _prepare();
    notifyListeners();
  }

  /// Measure the leg, find its turns and pick the traffic for this trip
  /// (seeded by order + leg, so a replay drives the same way).
  void _prepare() {
    progress = 0;
    _v = 0;
    _wait = 0;
    _stopped.clear();
    final cum = <double>[0];
    for (var i = 1; i < _path.length; i++) {
      cum.add(cum.last + _dist.as(LengthUnit.Meter, _path[i - 1], _path[i]));
    }
    _lengthM = cum.last;
    final rnd = math.Random(Object.hash(_freeId ?? _jobId, _leg));
    final turns = <(double, int)>[];
    final lights = <(double, double)>[];
    double red() => 6 + rnd.nextDouble() * 19;
    // Road polylines bend over several points, so measure the heading change
    // across a window: ±30 m catches corners, ±80 m catches sweeping bends.
    LatLng at(double m) {
      m = m.clamp(0.0, _lengthM);
      for (var i = 1; i < _path.length; i++) {
        if (cum[i] >= m) {
          final f = cum[i] == cum[i - 1] ? 0.0 : (m - cum[i - 1]) / (cum[i] - cum[i - 1]);
          final a = _path[i - 1], b = _path[i];
          return LatLng(a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f);
        }
      }
      return _path.last;
    }

    double angle(double back, int i, double ahead) {
      final a = at(cum[i] - back), c = at(cum[i] + ahead);
      if (a == _path[i] || c == _path[i]) return 0;
      var d = (_dist.bearing(_path[i], c) - _dist.bearing(a, _path[i])) % 360;
      if (d > 180) d -= 360;
      if (d < -180) d += 360;
      return d;
    }

    final found = <(double, double)>[];
    for (var i = 1; i < _path.length - 1; i++) {
      if (cum[i] - cum[i - 1] <= 0) continue;
      final near = angle(30, i, 30), wide = angle(80, i, 80);
      final a = near.abs() >= 25 ? near : (wide.abs() >= 35 ? wide : 0.0);
      if (a == 0) continue;
      // One manoeuvre per junction: keep the sharpest point within 60 m.
      if (found.isNotEmpty && cum[i] - found.last.$1 < 60) {
        if (a.abs() > found.last.$2.abs()) found[found.length - 1] = (cum[i], a);
      } else {
        found.add((cum[i], a));
      }
    }
    for (final (m, a) in found) {
      turns.add((m, a.sign.toInt() * (a.abs() >= 55 ? 2 : 1)));
      if (rnd.nextDouble() < 0.3) lights.add((m, red()));
    }
    // Junctions on straight roads (every ~350–600 m).
    for (var m = 350 + rnd.nextDouble() * 250; m < _lengthM - 80; m += 350 + rnd.nextDouble() * 250) {
      if (rnd.nextDouble() < 0.35 && turns.every((t) => (t.$1 - m).abs() > 60)) lights.add((m, red()));
    }
    lights.sort((a, b) => a.$1.compareTo(b.$1));
    _turns = turns;
    _lights = lights;
    _cruise = [
      for (var m = 0.0; m <= _lengthM + 200; m += 200) rnd.nextDouble() < 0.33 ? 14 + rnd.nextDouble() * 8 : 26 + rnd.nextDouble() * 12,
    ];
  }

  /// Highest speed (m/s) allowed now so we can still brake in time for
  /// every turn / stop ahead and the destination.
  double _limit() {
    final pos = _pos;
    var lim = _cruise[math.min(_cruise.length - 1, (pos / 200).floor())] / 3.6;
    double cap(double dist, double vEnd) => math.sqrt(vEnd * vEnd + 2 * _brake * math.max(0, dist));
    for (final (at, dir) in _turns) {
      final ahead = at - pos;
      if (ahead < -5) continue;
      if (ahead > 250) break;
      lim = math.min(lim, cap(ahead, (dir.abs() == 2 ? turnKmh : slightKmh) / 3.6));
    }
    for (var i = 0; i < _lights.length; i++) {
      final ahead = _lights[i].$1 - pos;
      if (ahead < 0 || _stopped.contains(i)) continue;
      if (ahead > 250) break;
      lim = math.min(lim, cap(ahead - 2, 0));
    }
    return math.min(lim, cap(_lengthM - pos, 0));
  }

  void _tick() {
    if (!driving || gpsLost || paused || progress >= 1 || _lengthM <= 0) {
      if (_v != 0) {
        _v = 0;
        notifyListeners();
      }
      return;
    }
    // 0.5 s of real time × playback speed, in 0.1 s physics steps.
    var t = 0.5 * speedUp;
    final tripId = _freeId == null ? _jobId : null;
    final before = _pos;
    var secs = 0.0;
    while (t > 1e-6 && progress < 1) {
      final dt = math.min(0.1, t);
      t -= dt;
      secs += dt;
      if (_wait > 0) {
        _wait = math.max(0, _wait - dt);
        continue;
      }
      final target = _limit();
      _v = _v < target ? math.min(target, _v + _accel * dt) : math.max(target, _v - _brake * 1.6 * dt);
      var pos = _pos + _v * dt;
      // Red light: stop at the junction and wait.
      for (var i = 0; i < _lights.length; i++) {
        final (at, light) = _lights[i];
        if (!_stopped.contains(i) && pos >= at - 3 && _pos <= at) {
          _stopped.add(i);
          pos = math.min(pos, at - 2);
          _v = 0;
          _wait = light;
          break;
        }
      }
      if (_lengthM - pos < 0.5) {
        pos = _lengthM;
        _v = 0;
      }
      progress = (pos / _lengthM).clamp(0.0, 1.0);
    }
    if (tripId != null) {
      final (s0, m0) = tripFor(tripId);
      _trip[tripId] = (s0 + secs, m0 + (_pos - before));
    }
    notifyListeners();
  }

  /// Next playback speed: 1× → 2× → 5× → 10× → 1×.
  void cycleSpeed() {
    final i = speeds.indexOf(speedUp);
    speedUp = speeds[(i + 1) % speeds.length];
    notifyListeners();
  }

  void togglePause() {
    paused = !paused;
    notifyListeners();
  }

  /// Drive the current leg again from the start.
  void restart() {
    _prepare();
    paused = false;
    notifyListeners();
  }

  void setGpsLost(bool v) {
    if (gpsLost == v) return;
    gpsLost = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}

/// Trip time for [j] in minutes, as a real driver would see it: the
/// simulated time on the road (at any playback speed, so 10× still counts
/// real-world minutes), plus the average-speed time for any part the driver
/// skipped by confirming arrival early.
int tripMinutes(DeliveryJob j) {
  final (secs, metres) = DriveSim.instance.tripFor(j.id);
  final skipped = math.max(0.0, j.totalKm * 1000 - metres);
  final total = secs + skipped / (avgCityKmh / 3.6);
  return math.max(1, (total / 60).round());
}

/// "120 m" / "1.4 km" (turn banner).
String distanceLabel(double m) => m < 995 ? '${math.max(10, (m / 10).round() * 10)} m' : '${(m / 1000).toStringAsFixed(1)} km';

/// Turn-by-turn banner that follows the live drive. Falls back to the given
/// static text when this job isn't being driven.
class LiveTurnBanner extends StatelessWidget {
  const LiveTurnBanner({super.key, required this.job, required this.fallbackDistance, required this.fallbackInstruction, this.onTap});
  final DeliveryJob job;
  final String fallbackDistance, fallbackInstruction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: DriveSim.instance,
        builder: (context, _) {
          final s = DriveSim.instance;
          final live = s.isFor(job, JobStatus.toStore) || s.isFor(job, JobStatus.delivering);
          if (!live) return TurnBanner(distance: fallbackDistance, instruction: fallbackInstruction, onTap: onTap);
          if (s.arrived) {
            return TurnBanner(
              distance: tr(context, 'Arrived'),
              instruction: tr(context, 'Swipe to confirm you’ve arrived'),
              icon: Icons.flag_rounded,
              onTap: onTap,
            );
          }
          final (m, dir) = s.nextTurn;
          return TurnBanner(
            distance: distanceLabel(m),
            instruction: tr(context, switch (dir) {
              -2 => 'Turn left',
              -1 => 'Slight left',
              1 => 'Slight right',
              2 => 'Turn right',
              _ => 'Continue to destination',
            }),
            icon: switch (dir) {
              -2 => Icons.turn_left_rounded,
              -1 => Icons.turn_slight_left_rounded,
              1 => Icons.turn_slight_right_rounded,
              2 => Icons.turn_right_rounded,
              _ => Icons.straight_rounded,
            },
            onTap: onTap,
          );
        },
      );
}

/// Speedometer + playback controls for the mock drive (bottom-right of the
/// map): "28 km/h", pause / play, 1× / 2× / 5× / 10×, and replay at the end.
class DriveControls extends StatelessWidget {
  const DriveControls({super.key, this.job, this.freeId});
  final DeliveryJob? job;

  /// Show for a free drive (hot-zone navigation) instead of an order.
  final String? freeId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: DriveSim.instance,
        builder: (context, _) {
          final s = DriveSim.instance;
          final j = job;
          final mine = freeId != null ? s.isFree(freeId!) : (j != null && (s.isFor(j, JobStatus.toStore) || s.isFor(j, JobStatus.delivering)));
          if (!mine) return const SizedBox.shrink();
          const bg = Color(0xFF0F172A);
          Widget btn(IconData icon, String tip, VoidCallback onTap) => Tooltip(
                message: tr(context, tip),
                child: InkResponse(
                  onTap: onTap,
                  radius: 20,
                  child: SizedBox(width: 34, height: 34, child: Icon(icon, size: 20, color: Colors.white)),
                ),
              );
          return Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [BoxShadow(color: Color(0x4D0F172A), blurRadius: 14, offset: Offset(0, 4))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (s.stoppedAtLight) ...[
                Tooltip(
                  message: tr(context, 'Stopped at a red light'),
                  child: const Icon(Icons.traffic_rounded, size: 18, color: Color(0xFFF87171)),
                ),
                const SizedBox(width: 6),
              ],
              // Speedometer
              Text('${s.currentKmh.round()}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1)),
              const SizedBox(width: 3),
              const Text('km/h', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Container(width: 1, height: 20, color: const Color(0xFF334155)),
              const SizedBox(width: 2),
              if (s.arrived)
                btn(Icons.replay_rounded, 'Drive again', s.restart)
              else
                btn(s.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, s.paused ? 'Resume drive' : 'Pause drive', s.togglePause),
              Tooltip(
                message: tr(context, 'Playback speed'),
                child: Material(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: s.cycleSpeed,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Text('${s.speedUp.round()}×',
                          style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 13, fontWeight: FontWeight.w800, height: 1)),
                    ),
                  ),
                ),
              ),
            ]),
          );
        },
      );
}
