import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/driver_store.dart';
import '../../data/geo.dart';
import '../orders/drive_sim.dart';
import '../orders/orders_widgets.dart';
import '../profile/profile_widgets.dart' as pw show InfoAlert, AlertTone;

class _Zone {
  const _Zone(this.name, this.at, this.radius, this.color, this.demand, this.wait);
  final String name, demand;
  final LatLng at;

  /// Radius in metres.
  final double radius;
  final Color color;

  /// Typical wait for an order once you're in the zone (minutes).
  final int wait;

  /// Road route from the driver (real roads, see geo_routes.dart).
  List<LatLng> get route => Geo.toZone(at);
  double get km => pathKm(route);

  /// The driver is already inside this zone.
  bool get here => const Distance().as(LengthUnit.Meter, Geo.driver, at) <= radius;
}

// Heat colours (data, not surfaces): red › orange › amber › yellow.
const _zones = [
  _Zone('BKK1', Geo.zoneBkk1, 900, Color(0xFFDC2626), 'Very busy · +\$0.50 per trip', 2),
  _Zone('Toul Kork', Geo.zoneToulKork, 1100, Color(0xFFF97316), 'Busy · +\$0.30 per trip', 4),
  _Zone('Daun Penh', Geo.zoneDaunPenh, 900, Color(0xFFF59E0B), 'Busy', 5),
  _Zone('Sen Sok', Geo.zoneSenSok, 1300, Color(0xFFFACC15), 'Normal', 9),
];

/// HZ1 · Hot zones — demand heat map + list, "Navigate to BKK1".
class HotZonesScreen extends StatefulWidget {
  const HotZonesScreen({super.key});

  @override
  State<HotZonesScreen> createState() => _HotZonesScreenState();
}

class _HotZonesScreenState extends State<HotZonesScreen> {
  // Start on the busiest zone you're not already in.
  int _sel = _zones.indexWhere((z) => !z.here);

  void _navigate(_Zone z) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => _ZoneNavScreen(zone: z)));

  @override
  Widget build(BuildContext context) {
    final z = _zones[_sel];
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: GeoMap(
                zones: [for (final x in _zones) (x.at, x.radius, x.color)],
                // Real road route to the selected zone's centre.
                route: z.here ? const [] : z.route,
                driver: Geo.driver,
                padding: const EdgeInsets.fromLTRB(40, 110, 40, 40),
                fitTo: [Geo.driver, for (final x in _zones) x.at],
                pins: [if (!z.here) GeoPin(at: z.route.last, icon: Icons.local_fire_department_rounded, color: z.color, dark: true)],
                markers: [
                  for (final (i, x) in _zones.indexed)
                    Marker(
                      point: x.at,
                      width: 120,
                      height: 26,
                      child: Center(
                        child: GestureDetector(onTap: () => setState(() => _sel = i), child: _ZoneLabel(zone: x)),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(children: [
                  SquareButton(icon: Icons.chevron_left, tooltip: 'Back', filled: false, onTap: () => Navigator.maybePop(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.bgCanvas,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: Row(children: [
                        Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.actionPrimary),
                        const SizedBox(width: 8),
                        Expanded(child: T('Hot zones · updated 1 min ago', style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 20, offset: Offset(0, -4))],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: T('Demand near you', style: AppText.h3.copyWith(fontWeight: FontWeight.w800))),
                  T('Low', style: AppText.caption.copyWith(fontSize: 11)),
                  const SizedBox(width: 4),
                  for (final c in _zones.reversed)
                    Container(width: 14, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: c.color, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 4),
                  T('High', style: AppText.caption.copyWith(fontSize: 11)),
                ]),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.borderDefault)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    for (final (i, x) in _zones.indexed)
                      Material(
                        color: i == _sel ? AppColors.bgSubtle : AppColors.bgCanvas,
                        child: InkWell(
                          onTap: () => setState(() => _sel = i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.borderDefault))),
                            child: Row(children: [
                              Container(width: 12, height: 12, decoration: BoxDecoration(color: x.color, shape: BoxShape.circle)),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(x.name, style: AppText.title.copyWith(fontWeight: FontWeight.w600)),
                                  T(
                                    x.demand,
                                    style: AppText.caption.copyWith(color: x.demand.contains('+') ? AppColors.success : AppColors.textSecondary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ]),
                              ),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                x.here
                                    ? T('You’re here', style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w700))
                                    : Text(trn(context, '{km} · {m} min', {'km': km(x.km), 'm': driveMin(x.km)}),
                                        style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                                Text(trn(context, '~{m} min wait', {'m': x.wait}), style: AppText.caption.copyWith(fontSize: 11)),
                              ]),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                if (z.here)
                  AppButton(
                    label: trn(context, 'You’re in {zone} · stay online', {'zone': z.name}),
                    icon: Icons.check_circle_outline_rounded,
                    type: ButtonType.success,
                    onPressed: () => Navigator.maybePop(context),
                  )
                else
                  AppButton(
                    label: trn(context, 'Navigate to {zone}', {'zone': z.name}),
                    subLabel: '${km(z.km)} · ${trn(context, '{m} min', {'m': driveMin(z.km)})}',
                    icon: Icons.navigation_outlined,
                    onPressed: () => _navigate(z),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ZoneLabel extends StatelessWidget {
  const _ZoneLabel({required this.zone});
  final _Zone zone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: zone.color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(zone.name, style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
        ]),
      );
}

/// HZ1 → turn-by-turn drive to a hot zone (mock GPS, same drive as orders:
/// DriveSim free mode). Back / End navigation stops it.
class _ZoneNavScreen extends StatefulWidget {
  const _ZoneNavScreen({required this.zone});
  final _Zone zone;

  @override
  State<_ZoneNavScreen> createState() => _ZoneNavScreenState();
}

class _ZoneNavScreenState extends State<_ZoneNavScreen> {
  String get _id => 'zone:${widget.zone.name}';
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    final sim = DriveSim.instance;
    sim.startFree(_id, widget.zone.route);
    // An order is being driven — it keeps the GPS drive.
    _blocked = !sim.isFree(_id);
  }

  @override
  void dispose() {
    final sim = DriveSim.instance;
    if (sim.isFree(_id)) sim.stopFree();
    super.dispose();
  }

  void _end() => Navigator.pop(context);

  @override
  Widget build(BuildContext context) {
    final z = widget.zone;
    final sim = DriveSim.instance;
    return ListenableBuilder(
      listenable: sim,
      builder: (context, _) {
        final live = sim.isFree(_id);
        final arrived = live && sim.arrived;
        final (m, dir) = sim.nextTurn;
        return Scaffold(
          body: MapSheetLayout(
            map: GeoMap(
              route: live ? sim.remaining : z.route,
              approach: live ? sim.driven : const [],
              fitTo: z.route,
              driver: live ? sim.position : Geo.driver,
              driverHeading: live ? sim.heading : 0,
              follow: live && !arrived,
              recenterBottom: 44,
              zones: [(z.at, z.radius, z.color)],
              pins: [GeoPin(at: z.route.last, icon: Icons.local_fire_department_rounded, color: z.color, label: z.name, sub: tr(context, 'Hot zone'), dark: true)],
            ),
            overlays: [
              MapTopBar(
                child: arrived
                    ? TurnBanner(distance: tr(context, 'Arrived'), instruction: trn(context, 'You’re in {zone}', {'zone': z.name}), icon: Icons.flag_rounded)
                    : TurnBanner(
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
                      ),
              ),
              Positioned(right: 16, bottom: 44, child: DriveControls(freeId: _id)),
            ],
            sheet: [
              Row(children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: z.color, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(arrived ? trn(context, 'You’re in {zone}', {'zone': z.name}) : trn(context, 'Heading to {zone}', {'zone': z.name}),
                        style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                    T(z.demand, style: AppText.caption.copyWith(color: z.demand.contains('+') ? AppColors.success : AppColors.textSecondary)),
                  ]),
                ),
                if (!arrived)
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(trn(context, '{m} min', {'m': live ? sim.remainingMin : driveMin(z.km)}), style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                    Text(km(live ? sim.remainingKm : z.km), style: AppText.caption),
                  ]),
              ]),
              const SizedBox(height: 12),
              if (_blocked)
                const pw.InfoAlert('You’re driving an order — finish it first, then navigate to a hot zone.')
              else if (arrived)
                pw.InfoAlert('Stay online here — orders in {zone} usually come within ~{m} min.', args: {'zone': z.name, 'm': z.wait}, tone: pw.AlertTone.success)
              else
                Text(
                  trn(context, 'Arrive by {t} · new orders still reach you on the way', {'t': arriveBy(live ? sim.remainingMin : driveMin(z.km))}),
                  style: AppText.caption,
                ),
              const SizedBox(height: 14),
              arrived
                  ? AppButton(label: 'Done', icon: Icons.check_rounded, type: ButtonType.success, onPressed: () => Navigator.popUntil(context, (r) => r.isFirst))
                  : AppButton(label: 'End navigation', icon: Icons.close_rounded, type: ButtonType.secondary, onPressed: _end),
            ],
          ),
        );
      },
    );
  }
}
