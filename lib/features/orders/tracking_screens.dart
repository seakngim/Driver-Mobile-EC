import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/geo.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'order_details_screen.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';
import 'drive_sim.dart';

bool _pickedUp(DeliveryJob j) => j.status == JobStatus.delivering || j.status == JobStatus.arrived || j.status == JobStatus.delivered;

Widget _noJob() => const Scaffold(
  appBar: AppTopBar('Live map'),
  body: Center(
    child: EmptyState(icon: Icons.map_outlined, title: 'No active order'),
  ),
);

// ── T1 · Tracking — Live map ──────────────────────────────────────
class LiveMapScreen extends StatelessWidget {
  const LiveMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: DriverStore.instance,
      builder: (context, _) {
        final j = DriverStore.instance.current;
        if (j == null) return _noJob();
        final picked = _pickedUp(j);
        final st = OrdersState.instance;
        final sim = DriveSim.instance;
        final toStoreLive = !picked && sim.isFor(j, JobStatus.toStore);
        final min = picked ? remainingMin(j) : (toStoreLive ? sim.remainingMin : driveMin(j.pickupKm));
        final dist = picked ? remainingKm(j) : (toStoreLive ? sim.remainingKm : j.pickupKm);
        final startedAt = st.at(j.id, picked ? Stage.pickedUp : Stage.accepted);
        return Scaffold(
          body: MapSheetLayout(
            // T1 live map: follows the moving driver (DriveSim) on either leg.
            map: ListenableBuilder(
              listenable: sim,
              builder: (context, _) {
                final live = sim.isFor(j, picked ? JobStatus.delivering : JobStatus.toStore);
                final leg = picked ? j.path : Geo.approach(j.storeAt);
                return GeoMap(
                  route: live ? sim.remaining : leg,
                  approach: live ? sim.driven : const [],
                  fitTo: leg,
                  driver: live ? sim.position : (picked ? j.storeAt : Geo.driver),
                  driverHeading: live ? sim.heading : 0,
                  follow: live,
                  recenterBottom: 44,
                  pins: [
                    if (picked) GeoPin(at: j.storeAt, icon: Icons.check_rounded, color: const Color(0xFF16A34A)),
                    GeoPin(
                      at: picked ? j.dropAt : j.storeAt,
                      icon: picked ? Icons.home_outlined : Icons.storefront_outlined,
                      color: picked ? const Color(0xFF0F172A) : null,
                      label: picked ? j.customer : j.store,
                      sub: tr(context, picked ? 'Drop-off' : 'Pickup'),
                      dark: picked,
                    ),
                  ],
                );
              },
            ),
            overlays: [
              MapTopBar(
                child: LiveTurnBanner(job: j, fallbackDistance: '120 m', fallbackInstruction: trn(context, 'Turn right onto {street}', {'street': 'Mao Tse Toung Blvd'})),
              ),
              Positioned(right: 16, bottom: 44, child: DriveControls(job: j)),
              Positioned(
                left: 16,
                top: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 92),
                    child: Material(
                      color: AppColors.bgCanvas,
                      elevation: 3,
                      shadowColor: const Color(0x330F172A),
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const GpsLostScreen())),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                trn(context, 'GPS strong · ±{m} m', {'m': 4}),
                                style: AppText.caption.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                top: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 150),
                    child: Column(
                      children: [
                        MapControl(
                          icon: Icons.layers_outlined,
                          tooltip: 'Map layers',
                          onTap: () => showToast(context, 'Traffic layer on', icon: Icons.layers_outlined),
                        ),
                        const SizedBox(height: 8),
                        MapControl(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Recenter',
                          dark: true,
                          onTap: () => showToast(context, 'Map recentred', icon: Icons.my_location_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 140,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.star),
                    ),
                    child: Text(
                      trn(context, 'Slow traffic · +{m} min', {'m': 2}),
                      style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.warning),
                    ),
                  ),
                ),
              ),
            ],
            sheet: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      children: [
                        Text(trn(context, '{m} min', {'m': min}), style: AppText.display.copyWith(letterSpacing: -0.8)),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '${km(dist)} · ${trn(context, 'arrive {t}', {'t': arriveBy(min)})}',
                            style: AppText.body.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                    decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: AppColors.info, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Overline(picked ? 'On the way' : 'To store', color: AppColors.info),
                      ],
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: 0.3, minHeight: 8, color: AppColors.actionPrimary, backgroundColor: AppColors.borderDefault),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          trn(context, picked ? 'Picked up {t}' : 'Accepted {t}', {'t': startedAt == null ? '—' : hhmmOf(startedAt)}),
                          style: AppText.caption,
                        ),
                      ),
                      Text(
                        j.deliverBy.isEmpty ? tr(context, 'On time') : trn(context, 'On time · due {t}', {'t': j.deliverBy}),
                        style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
              AlertBox(trn(context, '{name} can see your live location until drop-off', {'name': customerFirst(j)}), tone: AlertTone.neutral, translate: false),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(icon: Icons.chat_bubble_outline_rounded, label: 'Message', height: 46, onTap: () => openChat(context, j)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftButton(icon: Icons.call_outlined, label: 'Call', height: 46, onTap: () => callCustomer(context, j)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftButton(
                      icon: Icons.expand_less_rounded,
                      label: 'Details',
                      height: 46,
                      dark: true,
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => OrderDetailsScreen(jobId: j.id))),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── T2 · Tracking — Delivery status ───────────────────────────────
class DeliveryStatusScreen extends StatelessWidget {
  const DeliveryStatusScreen({super.key});

  static const _quick = ['On my way', 'Stuck in traffic', '5 min late', 'At the gate'];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([DriverStore.instance, OrdersState.instance]),
      builder: (context, _) {
        final j = DriverStore.instance.current;
        if (j == null) return _noJob();
        final st = OrdersState.instance;
        String t(Stage s) {
          final d = st.at(j.id, s);
          return d == null ? '—' : hhmmOf(d);
        }

        final current = switch (j.status) {
          JobStatus.toStore => 1,
          JobStatus.atStore => 2,
          JobStatus.delivering => 3,
          JobStatus.arrived => 4,
          _ => 6,
        };
        final waitedMin = () {
          final a = st.at(j.id, Stage.atStore), p = st.at(j.id, Stage.pickedUp);
          if (a == null) return 0;
          return (p ?? DateTime.now()).difference(a).inMinutes;
        }();
        final steps = <(String, String)>[
          (tr(context, 'Order accepted'), '${t(Stage.accepted)} · ${trn(context, '{km} to pickup', {'km': km(j.pickupKm)})}'),
          (
            trn(context, 'Arrived at {store}', {'store': j.store}),
            current <= 1
                ? trn(context, 'Heading there · {km}', {'km': km(j.pickupKm)})
                : '${t(Stage.atStore)} · ${trn(context, 'waited {m} min', {'m': waitedMin})}',
          ),
          (
            tr(context, 'Order picked up'),
            current <= 2 ? tr(context, 'Check items, seal the bag') : '${t(Stage.pickedUp)} · ${itemsText(context, j)}, ${tr(context, 'bag sealed')}',
          ),
          (tr(context, 'On the way to customer'), trn(context, '{km} left · customer notified', {'km': km(remainingKm(j))})),
          (
            tr(context, 'Arriving'),
            current == 4 ? '${t(Stage.arrived)} · ${tr(context, 'waiting at the door')}' : tr(context, 'Customer gets an alert at 300 m'),
          ),
          (tr(context, 'Delivered'), tr(context, 'Proof: PIN or photo')),
        ];
        final min = _pickedUp(j) ? remainingMin(j) : j.etaMin;
        return Scaffold(
          body: MapSheetLayout(
            topFade: false,
            map: ListenableBuilder(
              listenable: DriveSim.instance,
              builder: (context, _) {
                final sim = DriveSim.instance;
                final picked = _pickedUp(j);
                final live = sim.isFor(j, picked ? JobStatus.delivering : JobStatus.toStore);
                final whole = [...Geo.approach(j.storeAt), ...j.path.skip(1)];
                return GeoMap(
                  route: live ? [...sim.remaining, if (!picked) ...j.path.skip(1)] : (picked ? j.path : whole),
                  approach: live ? sim.driven : const [],
                  fitTo: whole,
                  driver: live ? sim.position : (picked ? j.storeAt : Geo.driver),
                  driverHeading: live ? sim.heading : 0,
                  pins: [
                    GeoPin(at: j.storeAt, icon: picked ? Icons.check_rounded : Icons.storefront_outlined, color: picked ? const Color(0xFF16A34A) : null),
                    GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A)),
                  ],
                );
              },
            ),
            overlays: const [MapTopBar()],
            sheet: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        T('Delivery status', style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          '#${j.id} · ${j.customer} · ${j.dropoff.split(', ').last}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        trn(context, '{m} min', {'m': min}),
                        style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textLink),
                      ),
                      Text(trn(context, 'ETA {t}', {'t': arriveBy(min)}), style: AppText.caption),
                    ],
                  ),
                ],
              ),
              Column(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    _TimelineRow(title: steps[i].$1, sub: steps[i].$2, state: i < current ? 0 : (i == current ? 1 : 2), last: i == steps.length - 1),
                ],
              ),
              Overline('Quick update to customer'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in _quick)
                    ActionChip(
                      label: T(q, style: AppText.label.copyWith(color: AppColors.textBody)),
                      backgroundColor: AppColors.bgCanvas,
                      side: BorderSide(color: AppColors.borderDefault),
                      shape: const StadiumBorder(),
                      onPressed: () {
                        st.send(j, q, translate: true);
                        showToast(context, trn(context, 'Sent to {name}', {'name': customerFirst(j)}), icon: Icons.send_rounded);
                      },
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.title, required this.sub, required this.state, required this.last});
  final String title, sub;

  /// 0 done · 1 live · 2 upcoming
  final int state;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final dot = switch (state) {
      0 => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
      ),
      1 => Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.actionPrimary, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x40DC2626), spreadRadius: 4)],
        ),
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
        ),
      ),
      _ => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.borderStrong, width: 1.5),
        ),
      ),
    };
    final faded = state == 2;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              dot,
              if (!last) Expanded(child: Container(width: 2, color: state == 0 ? AppColors.success : AppColors.borderDefault)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(title, style: AppText.title.copyWith(fontSize: 15, color: faded ? AppColors.textDisabled : AppColors.textPrimary)),
                      if (state == 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.actionPrimary, borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            tr(context, 'Live').toUpperCase(),
                            style: AppText.overline.copyWith(color: Colors.white, letterSpacing: 0.8, fontWeight: FontWeight.w800),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: AppText.caption.copyWith(fontWeight: FontWeight.w400, color: faded ? AppColors.textDisabled : AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── T4 · Tracking — GPS signal lost ───────────────────────────────
class GpsLostScreen extends StatefulWidget {
  const GpsLostScreen({super.key});

  @override
  State<GpsLostScreen> createState() => _GpsLostScreenState();
}

class _GpsLostScreenState extends State<GpsLostScreen> {
  final _since = DateTime.now().subtract(const Duration(seconds: 40));
  bool _retrying = false;

  // The mock drive pauses while GPS is "lost" and resumes when this closes.
  @override
  void initState() {
    super.initState();
    DriveSim.instance.setGpsLost(true);
  }

  @override
  void dispose() {
    DriveSim.instance.setGpsLost(false);
    super.dispose();
  }

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    showToast(context, 'GPS signal restored', icon: Icons.gps_fixed_rounded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final j = DriverStore.instance.current;
    const amber = Color(0xFFF59E0B);
    Widget fix(IconData icon, String title, String sub, {bool last = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: AppColors.borderDefault)),
      ),
      child: Row(
        children: [
          IconTile(icon, fg: AppColors.warning, bg: AppColors.warningBg, size: 36, iconSize: 18, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                T(title, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                T(sub, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      body: MapSheetLayout(
        topFade: false,
        map: GeoMap(route: j == null ? const [] : j.path, fitTo: j == null ? const [Geo.driver] : j.path, gpsLost: true),
        overlays: [
          MapTopBar(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: amber, width: 1.5),
                boxShadow: const [BoxShadow(color: Color(0x4D0F172A), blurRadius: 24, offset: Offset(0, 8))],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: amber, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.location_disabled_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        T(
                          'GPS signal lost',
                          style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        T(
                          _retrying ? 'Reconnecting…' : 'Reconnecting… navigation paused',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(color: const Color(0xFFFBBF24), fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.slate400.withValues(alpha: 0.6), shape: BoxShape.circle),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.slate400,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: const Icon(Icons.navigation_rounded, size: 15, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 4),
                Tick(
                  builder: (context) =>
                      MapChip(trn(context, 'Last seen {s} s ago', {'s': DateTime.now().difference(_since).inSeconds}), color: AppColors.slate700),
                ),
              ],
            ),
          ),
        ],
        sheet: [
          T('We can’t see your location', style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(
            trn(context, '{name} sees “Updating location…” and your last ETA. Try these while we reconnect:', {
              'name': j == null ? tr(context, 'The customer') : customerFirst(j),
            }),
            style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.45),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderDefault),
            ),
            child: Column(
              children: [
                fix(Icons.wb_sunny_outlined, 'Move to an open area', 'Tall buildings and underpasses block GPS'),
                fix(Icons.place_outlined, 'Location set to “Precise”', 'Settings › Red Ant › Location › Always'),
                fix(Icons.smartphone_rounded, 'Keep Red Ant open', 'Battery saver can pause location in the background', last: true),
              ],
            ),
          ),
          AppButton(label: 'Retry GPS', type: ButtonType.dark, icon: Icons.refresh_rounded, loading: _retrying, onPressed: _retry),
          AppButton(
            label: 'Open location settings',
            type: ButtonType.ghost,
            icon: Icons.tune_rounded,
            onPressed: _retrying ? null : () => showToast(context, 'Location settings opened', icon: Icons.tune_rounded),
          ),
          if (j != null)
            Center(
              child: TextButton.icon(
                onPressed: () => callCustomer(context, j),
                icon: Icon(Icons.call_outlined, size: 16, color: AppColors.textLink),
                label: Text(trn(context, 'Call {name} to update them', {'name': customerFirst(j)}), style: AppText.label.copyWith(color: AppColors.textLink)),
              ),
            ),
        ],
      ),
    );
  }
}
