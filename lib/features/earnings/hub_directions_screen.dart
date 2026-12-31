import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/driver_store.dart';
import '../../data/geo.dart';
import '../orders/drive_sim.dart';
import '../orders/orders_widgets.dart';
import '../profile/profile_widgets.dart' as pw show InfoAlert, AlertTone;

/// A Red Ant cash hub where drivers settle cash (E13c).
class CashHub {
  const CashHub({required this.id, required this.name, required this.address, required this.route});
  final String id, name, address;

  /// Road route from the driver (real roads, see geo_routes.dart).
  final List<LatLng> route;

  LatLng get at => route.last;
  double get km => pathKm(route);
  int get minutes => driveMin(km);

  static const opensAt = 8, closesAt = 20;
  static bool get openNow {
    final h = DateTime.now().hour;
    return h >= opensAt && h < closesAt;
  }

  static final all = [
    CashHub(id: 'bkk1', name: 'BKK1 hub', address: 'St. 278, BKK1', route: Geo.hubBkk1Route),
    CashHub(id: 'tk', name: 'Tuol Kork hub', address: 'Off St. 315, Tuol Kork', route: Geo.hubToulKorkRoute),
  ];
}

/// E13d · Directions to a hub — route on the real map, turn-by-turn (mock
/// GPS, same drive as orders / hot zones), and on arrival the counter code to
/// show with the amount due.
class HubDirectionsScreen extends StatefulWidget {
  const HubDirectionsScreen({super.key, required this.hub, required this.code, required this.amount});
  final CashHub hub;

  /// "RA-CS 3390" — shown again on arrival.
  final String code;
  final double amount;

  @override
  State<HubDirectionsScreen> createState() => _HubDirectionsScreenState();
}

class _HubDirectionsScreenState extends State<HubDirectionsScreen> {
  String get _id => 'hub:${widget.hub.id}';

  /// Route overview first; "Start" begins the turn-by-turn drive.
  bool _started = false;
  bool _blocked = false;

  @override
  void dispose() {
    final sim = DriveSim.instance;
    if (sim.isFree(_id)) sim.stopFree();
    super.dispose();
  }

  void _start() {
    final sim = DriveSim.instance;
    sim.startFree(_id, widget.hub.route);
    setState(() {
      _started = true;
      // An order is being driven — it keeps the GPS drive.
      _blocked = !sim.isFree(_id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.hub;
    final sim = DriveSim.instance;
    return ListenableBuilder(
      listenable: sim,
      builder: (context, _) {
        final live = _started && sim.isFree(_id);
        final arrived = live && sim.arrived;
        final (m, dir) = sim.nextTurn;
        final mins = live ? sim.remainingMin : h.minutes;
        final dist = live ? sim.remainingKm : h.km;
        final open = CashHub.openNow;
        return Scaffold(
          body: MapSheetLayout(
            map: GeoMap(
              route: live ? sim.remaining : h.route,
              approach: live ? sim.driven : const [],
              fitTo: h.route,
              driver: live ? sim.position : Geo.driver,
              driverHeading: live ? sim.heading : 0,
              follow: live && !arrived,
              recenterBottom: 44,
              pins: [
                GeoPin(at: h.at, icon: Icons.storefront_rounded, color: AppColors.actionPrimary, label: tr(context, h.name), sub: tr(context, 'Cash hub'), dark: true),
              ],
            ),
            overlays: [
              MapTopBar(
                child: !live
                    ? TurnBanner(
                        distance: km(h.km),
                        instruction: trn(context, 'Route to {hub} · {m} min', {'hub': tr(context, h.name), 'm': h.minutes}),
                        icon: Icons.alt_route_rounded,
                      )
                    : arrived
                        ? TurnBanner(distance: tr(context, 'Arrived'), instruction: trn(context, 'You’re at {hub}', {'hub': tr(context, h.name)}), icon: Icons.flag_rounded)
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
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.actionPrimarySubtle, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.storefront_rounded, size: 22, color: AppColors.actionPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      arrived ? trn(context, 'You’re at {hub}', {'hub': tr(context, h.name)}) : tr(context, h.name),
                      style: AppText.h3.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(tr(context, h.address), style: AppText.caption),
                    Text(
                      open
                          ? trn(context, 'Open now · {from}:00–{to}:00', {'from': CashHub.opensAt, 'to': CashHub.closesAt})
                          : trn(context, 'Closed · opens {from}:00', {'from': CashHub.opensAt}),
                      style: AppText.caption.copyWith(color: open ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w600),
                    ),
                  ]),
                ),
                if (!arrived)
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(trn(context, '{m} min', {'m': mins}), style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                    Text(km(dist), style: AppText.caption),
                  ]),
              ]),
              const SizedBox(height: 12),
              if (_blocked)
                const pw.InfoAlert('You’re driving an order — finish it first, then get directions to the hub.')
              else if (arrived)
                _CounterCode(code: widget.code, amount: widget.amount)
              else if (!open)
                pw.InfoAlert('This hub is closed now. It opens at {t}:00 — the code stays valid until it expires.',
                    args: {'t': CashHub.opensAt}, tone: pw.AlertTone.warning)
              else
                Text(trn(context, 'Arrive by {t} · bring {amount} in cash (USD or KHR)', {'t': arriveBy(mins), 'amount': money(widget.amount)}),
                    style: AppText.caption),
              const SizedBox(height: 14),
              if (arrived)
                AppButton(label: 'Done', icon: Icons.check_rounded, type: ButtonType.success, onPressed: () => Navigator.pop(context))
              else if (!live)
                AppButton(label: 'Start', icon: Icons.navigation_rounded, onPressed: _blocked ? null : _start)
              else
                AppButton(label: 'End navigation', icon: Icons.close_rounded, type: ButtonType.secondary, onPressed: () => Navigator.pop(context)),
            ],
          ),
        );
      },
    );
  }
}

/// On arrival: the code to show at the counter and the amount to pay.
class _CounterCode extends StatelessWidget {
  const _CounterCode({required this.code, required this.amount});
  final String code;
  final double amount;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          T('SHOW THIS AT THE COUNTER', style: AppText.overline.copyWith(color: const Color(0xFF7DD3FC), letterSpacing: 0.6)),
          const SizedBox(height: 2),
          Text(code, style: AppText.h1.copyWith(color: Colors.white, letterSpacing: 1)),
          Text(trn(context, 'Pay {amount} in cash · receipt comes to Inbox', {'amount': money(amount)}),
              textAlign: TextAlign.center, style: AppText.caption.copyWith(color: const Color(0xFF94A3B8))),
        ]),
      );
}
