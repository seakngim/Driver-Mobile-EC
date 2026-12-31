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
import '../home/shift_sheets.dart';
import '../shell/driver_shell.dart';
import 'available_orders_screen.dart';
import 'order_details_screen.dart';
import 'orders_sheets.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';
import 'proof_of_delivery_screen.dart';
import 'tracking_screens.dart';
import 'drive_sim.dart';

/// The current job, one step at a time:
/// O4 pickup at store → O5 delivering → T3 arrived → (O6 proof, pushed) → O7 done.
class ActiveJobScreen extends StatefulWidget {
  const ActiveJobScreen({super.key});

  @override
  State<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends State<ActiveJobScreen> {
  /// Keeps the finished job on screen while leaving O7 (current is cleared).
  DeliveryJob? _last;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([DriverStore.instance, OrdersState.instance]),
      builder: (context, _) {
        final cur = DriverStore.instance.current;
        if (cur != null) _last = cur;
        final j = cur ?? (_last?.status == JobStatus.delivered ? _last : null);
        if (j == null) {
          return Scaffold(
            backgroundColor: AppColors.bgMuted,
            appBar: const AppTopBar('Current order'),
            body: Center(
              child: EmptyState(
                icon: Icons.delivery_dining_outlined,
                title: 'No active order',
                body: 'Accept an order to start a delivery.',
                action: 'See available orders',
                onAction: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => const AvailableOrdersScreen())),
              ),
            ),
          );
        }
        OrdersState.instance.ensureAccepted(j.id);
        final body = switch (j.status) {
          JobStatus.toStore || JobStatus.atStore => _PickupStep(job: j),
          JobStatus.delivering => _DeliveringStep(job: j),
          JobStatus.arrived => _ArrivedStep(job: j),
          JobStatus.delivered => _DoneStep(job: j),
          _ => const SizedBox.shrink(),
        };
        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop && DriverStore.instance.current?.status == JobStatus.delivered) DriverStore.instance.clearCurrent();
          },
          child: Scaffold(
            backgroundColor: j.status == JobStatus.delivered ? const Color(0xFF0F172A) : AppColors.bgCanvas,
            body: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(key: ValueKey(j.status), child: body),
            ),
          ),
        );
      },
    );
  }
}

// ── Map side controls (T1 / T2 / T4 entry points) ─────────────────
class _MapSideControls extends StatelessWidget {
  const _MapSideControls({required this.job, required this.top});
  final DeliveryJob job;
  final double top;

  @override
  Widget build(BuildContext context) => Positioned(
    right: 16,
    top: top,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          MapControl(
            icon: Icons.my_location_rounded,
            tooltip: 'Live map',
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LiveMapScreen())),
          ),
          const SizedBox(height: 8),
          MapControl(
            icon: Icons.timeline_rounded,
            tooltip: 'Delivery status',
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DeliveryStatusScreen())),
          ),
          const SizedBox(height: 8),
          Material(
            color: AppColors.bgCanvas,
            elevation: 3,
            shadowColor: const Color(0x400F172A),
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 44,
              height: 44,
              child: PopupMenuButton<int>(
                tooltip: tr(context, 'More options'),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_vert_rounded, color: AppColors.textPrimary, size: 20),
                color: AppColors.bgCanvas,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                onSelected: (v) {
                  final page = switch (v) {
                    0 => OrderDetailsScreen(jobId: job.id),
                    1 => const GpsLostScreen(),
                    _ => null,
                  };
                  if (page != null) {
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
                  } else {
                    showReportIssueSheet(context);
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(value: 0, child: _MenuRow(Icons.receipt_long_outlined, 'Order details')),
                  PopupMenuItem(value: 2, child: _MenuRow(Icons.outlined_flag_rounded, 'Report issue')),
                  PopupMenuItem(value: 1, child: _MenuRow(Icons.gps_off_rounded, 'Simulate GPS lost')),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppColors.textSecondary),
      const SizedBox(width: 10),
      Flexible(
        child: T(label, style: AppText.body.copyWith(color: AppColors.textPrimary)),
      ),
    ],
  );
}

// ── O4 · Pickup at store ──────────────────────────────────────────
class _PickupStep extends StatelessWidget {
  const _PickupStep({required this.job});
  final DeliveryJob job;

  @override
  Widget build(BuildContext context) {
    final j = job;
    final st = OrdersState.instance;
    final atStore = j.status == JobStatus.atStore;
    final checks = st.checked(j.id);
    final lines = [
      for (final it in j.items) '${it.qty}× ${it.name}${it.note.isEmpty ? '' : ' (${tr(context, it.note)})'}',
      tr(context, 'Bag sealed with Red Ant sticker'),
    ];
    final waited = st.at(j.id, Stage.atStore);
    return MapSheetLayout(
      // Heading to the store: live drive along driver → store (camera follows).
      // At the store: the next leg ahead.
      map: ListenableBuilder(
        listenable: DriveSim.instance,
        builder: (context, _) {
          final sim = DriveSim.instance;
          final live = !atStore && sim.isFor(j, JobStatus.toStore);
          return GeoMap(
            route: atStore ? j.path : (live ? sim.remaining : Geo.approach(j.storeAt)),
            approach: live ? sim.driven : const [],
            fitTo: atStore ? null : Geo.approach(j.storeAt),
            driver: atStore ? j.storeAt : (live ? sim.position : Geo.driver),
            driverHeading: live ? sim.heading : 0,
            follow: live,
            recenterBottom: 44,
            pins: [
              GeoPin(
                at: j.storeAt,
                icon: Icons.storefront_outlined,
                label: atStore ? null : j.store,
                sub: atStore ? null : km(live ? sim.remainingKm : j.pickupKm),
              ),
              if (atStore) GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A)),
            ],
          );
        },
      ),
      overlays: [
        const MapTopBar(),
        _MapSideControls(job: j, top: 64),
        if (!atStore) Positioned(right: 16, bottom: 44, child: DriveControls(job: j)),
        if (atStore)
          Positioned(
            left: 0,
            right: 0,
            bottom: 60,
            child: Center(child: MapChip(trn(context, 'Arrived · {d} away', {'d': '20 m'}), color: AppColors.success)),
          ),
      ],
      sheet: [
        const JobStepper(step: 2),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trn(context, atStore ? 'Arrived at {store}' : 'Heading to {store}', {'store': j.store}),
              style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 14, color: AppColors.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: atStore
                      ? Tick(
                          builder: (context) => Text(
                            trn(context, 'Waiting {m} min · {ready}', {
                              'm': waited == null ? 0 : DateTime.now().difference(waited).inMinutes,
                              'ready': tr(context, j.readyIn),
                            }),
                            style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                          ),
                        )
                      : Text(
                          '${j.storeAddress} · ${km(DriveSim.instance.isFor(j, JobStatus.toStore) ? DriveSim.instance.remainingKm : j.pickupKm)} · ${tr(context, j.readyIn)}',
                          style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                        ),
                ),
              ],
            ),
          ],
        ),
        if (atStore) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Overline('Show this code to staff', color: AppColors.sky300),
                      const SizedBox(height: 2),
                      Text(j.id, style: mono(24, color: Colors.white).copyWith(letterSpacing: 1)),
                    ],
                  ),
                ),
                Text(itemsText(context, j), style: AppText.label.copyWith(color: const Color(0xFFCBD5E1))),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderDefault),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < lines.length; i++)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => st.toggleCheck(j.id, i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          border: i == lines.length - 1 ? null : Border(bottom: BorderSide(color: AppColors.borderDefault)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: checks.contains(i) ? AppColors.success : AppColors.bgCanvas,
                                borderRadius: BorderRadius.circular(6),
                                border: checks.contains(i) ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
                              ),
                              child: checks.contains(i) ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                lines[i],
                                style: AppText.body.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: checks.contains(i) ? AppColors.textPrimary : AppColors.textBody,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: SoftButton(icon: Icons.call_outlined, label: 'Call store', onTap: () => callStore(context, j)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SoftButton(icon: Icons.chat_bubble_outline_rounded, label: 'Chat', onTap: () => openChat(context, j)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SoftButton(icon: Icons.outlined_flag_rounded, label: 'Report issue', onTap: () => showReportIssueSheet(context)),
            ),
          ],
        ),
        if (!atStore)
          AppButton(
            label: 'Navigate',
            type: ButtonType.dark,
            icon: Icons.navigation_outlined,
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LiveMapScreen())),
          ),
        SwipeToConfirm(
          key: ValueKey('swipe-${j.status}'),
          label: atStore ? 'Swipe to confirm pickup' : 'Swipe when you’ve arrived',
          onConfirm: () {
            if (!atStore) {
              st.mark(j.id, Stage.atStore);
              DriverStore.instance.arriveAtStore();
              return true;
            }
            if (checks.length < lines.length) {
              showToast(context, 'Tick every item before pickup', icon: Icons.checklist_rounded);
              return false;
            }
            st.mark(j.id, Stage.pickedUp);
            DriverStore.instance.pickedUp();
            showToast(context, 'Order picked up');
            return true;
          },
        ),
      ],
    );
  }
}

// ── O5 · Delivering to customer ───────────────────────────────────
class _DeliveringStep extends StatelessWidget {
  const _DeliveringStep({required this.job});
  final DeliveryJob job;

  @override
  Widget build(BuildContext context) {
    final j = job;
    final min = remainingMin(j);
    return MapSheetLayout(
      topFade: false,
      // Live drive to the customer: driven part dashed grey, rest red, camera follows.
      map: ListenableBuilder(
        listenable: DriveSim.instance,
        builder: (context, _) {
          final sim = DriveSim.instance;
          final live = sim.isFor(j, JobStatus.delivering);
          return GeoMap(
            route: live ? sim.remaining : j.path,
            approach: live ? sim.driven : const [],
            fitTo: j.path,
            driver: live ? sim.position : j.storeAt,
            driverHeading: live ? sim.heading : 0,
            follow: live,
            recenterBottom: 44,
            pins: [GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A))],
          );
        },
      ),
      overlays: [
        MapTopBar(
          child: LiveTurnBanner(
            job: j,
            fallbackDistance: '350 m',
            fallbackInstruction: trn(context, 'Turn right onto {street}', {'street': 'St. 63'}),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LiveMapScreen())),
          ),
        ),
        _MapSideControls(job: j, top: 90),
        Positioned(right: 16, bottom: 44, child: DriveControls(job: j)),
        Positioned(
          left: 0,
          right: 24,
          bottom: 90,
          child: Align(
            alignment: Alignment.centerRight,
            child: MapChip(trn(context, '{m} min', {'m': min}), sub: km(remainingKm(j))),
          ),
        ),
      ],
      sheet: [
        const JobStepper(step: 3),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  T('Heading to customer', style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    trn(context, 'Arrive by {t} · on time', {'t': arriveBy(min)}),
                    style: AppText.label.copyWith(color: AppColors.success, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            Text(trn(context, '{m} min', {'m': min}), style: AppText.h2),
          ],
        ),
        CustomerCard(job: j),
        if (j.customerNote.isNotEmpty) AlertBox('“${tr(context, j.customerNote)}”', translate: false),
        if (j.cash)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            decoration: BoxDecoration(color: AppColors.successBg, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.payments_outlined, size: 18, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(
                  child: T('Collect cash', style: AppText.label.copyWith(color: AppColors.success)),
                ),
                Text(
                  money(j.cashToCollect),
                  style: AppText.title.copyWith(color: AppColors.success, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        SwipeToConfirm(
          key: const ValueKey('swipe-arrived'),
          label: 'Swipe when you’ve arrived',
          onConfirm: () {
            OrdersState.instance.mark(j.id, Stage.arrived);
            DriverStore.instance.arrivedAtCustomer();
            return true;
          },
        ),
      ],
    );
  }
}

// ── T3 · Arrived at customer (geofence) ───────────────────────────
class _ArrivedStep extends StatelessWidget {
  const _ArrivedStep({required this.job});
  final DeliveryJob job;

  static const _freeWait = Duration(minutes: 5);

  @override
  Widget build(BuildContext context) {
    final j = job;
    final arrived = OrdersState.instance.at(j.id, Stage.arrived) ?? DateTime.now();
    return MapSheetLayout(
      topFade: false,
      map: GeoMap(
        route: splitPath(j.path, 0.97).$2,
        driver: alongPath(j.path, 0.97),
        zones: [(j.dropAt, 60, AppColors.success)],
        maxZoom: 18,
        pins: [GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A), label: j.customer, sub: tr(context, '18 m away'), dark: true)],
      ),
      overlays: [
        MapTopBar(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0x5916A34A), blurRadius: 24, spreadRadius: -4, offset: Offset(0, 8))],
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.check_rounded, color: Color(0xFF16A34A), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      T(
                        'You’ve arrived',
                        style: AppText.h3.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        trn(context, '{name} was notified at {t}', {'name': customerFirst(j), 't': hhmmOf(arrived)}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(color: const Color(0xFFDCFCE7), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      sheet: [
        Tick(
          builder: (context) {
            final waited = DateTime.now().difference(arrived);
            final left = _freeWait - waited;
            final over = left.isNegative;
            final f = (waited.inSeconds / _freeWait.inSeconds).clamp(0.0, 1.0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Overline('Waiting for customer', color: AppColors.textSecondary),
                          const SizedBox(height: 2),
                          Text(
                            '${waited.inMinutes.toString().padLeft(2, '0')}:${(waited.inSeconds % 60).toString().padLeft(2, '0')}',
                            style: AppText.display.copyWith(fontSize: 30, letterSpacing: -0.6),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        T('Free wait', style: AppText.caption),
                        Text(
                          over ? tr(context, 'Paid wait') : trn(context, '{t} left', {'t': mmss(left.inSeconds)}),
                          style: AppText.bodyStrong.copyWith(color: over ? AppColors.warning : AppColors.success, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: f,
                    minHeight: 8,
                    color: over ? AppColors.warning : AppColors.success,
                    backgroundColor: AppColors.borderDefault,
                  ),
                ),
                const SizedBox(height: 14),
                T(
                  'After 5 min you can mark “Customer not available” — waiting time is paid.',
                  style: AppText.caption.copyWith(fontWeight: FontWeight.w400, height: 1.4),
                ),
                const SizedBox(height: 14),
                CustomerCard(job: j, sub: j.dropoffDetail.isEmpty ? j.dropoff : j.dropoffDetail),
                const SizedBox(height: 14),
                AppButton(
                  label: 'Hand over order',
                  icon: Icons.inventory_2_outlined,
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ProofOfDeliveryScreen())),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton.icon(
                    onPressed: over ? () => _notAvailable(context) : null,
                    icon: Icon(Icons.person_off_outlined, size: 16, color: over ? AppColors.textLink : AppColors.textDisabled),
                    label: Text(
                      over ? tr(context, 'Customer not available') : trn(context, 'Customer not available (in {t})', {'t': mmss(left.inSeconds)}),
                      style: AppText.label.copyWith(color: over ? AppColors.textLink : AppColors.textDisabled),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _notAvailable(BuildContext context) async {
    final ok = await showCardSheet<bool>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHeader(
            'Customer not available?',
            subtitle: 'Support will call the customer once more. If there is no answer, you’ll be told where to return the order.',
            icon: Icons.person_off_outlined,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(label: 'Keep waiting', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(label: 'Contact support', type: ButtonType.dark, onPressed: () => Navigator.pop(ctx, true)),
              ),
            ],
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) showToast(context, 'Support has been notified');
  }
}

// ── O7 · Delivery complete (dark in both modes) ───────────────────
class _DoneStep extends StatelessWidget {
  const _DoneStep({required this.job});
  final DeliveryJob job;

  static const _bg = Color(0xFF0F172A);
  static const _raised = Color(0xFF1E293B);
  static const _line = Color(0xFF334155);
  static const _muted = Color(0xFF94A3B8);
  static const _green = Color(0xFF50CD89);
  static const _amber = Color(0xFFFBBF24);

  @override
  Widget build(BuildContext context) {
    final j = job;
    final st = OrdersState.instance;
    final store = DriverStore.instance;
    final started = st.at(j.id, Stage.accepted);
    final done = st.at(j.id, Stage.delivered) ?? DateTime.now();
    // Real-world trip time (playback speed doesn't shorten it) — see tripMinutes.
    final tripMin = started == null ? j.etaMin : tripMinutes(j);
    final due = j.dueAt;
    final onTime = due == null || !done.isAfter(due);
    final lateMin = due == null ? 0 : done.difference(due).inMinutes;
    final trips = store.tripsToday;
    const goal = 10;
    final rating = st.rating(j.id);
    final first = customerFirst(j);

    Widget line(String l, String v) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l,
              style: AppText.label.copyWith(color: _muted, fontWeight: FontWeight.w500),
            ),
          ),
          Text(v, style: AppText.label.copyWith(color: Colors.white)),
        ],
      ),
    );
    Widget stat(String v, String l, {Color color = Colors.white}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: _raised, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.title.copyWith(color: color, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              l,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: _muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(child: Container(color: _bg)),
        const Positioned(right: -120, top: -100, child: _Glow(color: Color(0xFF16A34A), size: 380)),
        const Positioned(left: -200, top: 380, child: _Glow(color: Color(0xFFDC2626), size: 360)),
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
            children: [
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x8016A34A), blurRadius: 28, spreadRadius: -6, offset: Offset(0, 10))],
                    ),
                    child: const Icon(Icons.check_rounded, size: 36, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 13),
              T(
                'Delivery complete!',
                textAlign: TextAlign.center,
                style: AppText.h1.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                trn(context, '#{id} · delivered to {name} at {t}', {'id': j.id, 'name': j.customer, 't': hhmmOf(done)}),
                textAlign: TextAlign.center,
                style: AppText.label.copyWith(color: _muted, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  color: _raised,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Overline('You earned', color: AppColors.sky300),
                              Text('+${money(j.earnings)}', style: AppText.display.copyWith(color: _green, fontSize: 36, letterSpacing: -1)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            T('Tip', style: AppText.caption.copyWith(color: _muted)),
                            Text(
                              j.tip > 0 ? money(j.tip) : tr(context, 'Pending · 1 h'),
                              style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ),
                    line(tr(context, 'Delivery fee'), money(j.fee)),
                    if (j.peakBonus > 0) line(tr(context, 'Peak bonus'), money(j.peakBonus)),
                    if (j.rainBonus > 0) line(tr(context, 'Rain bonus'), money(j.rainBonus)),
                    if (j.cash) line(tr(context, 'Cash collected'), trn(context, '{v} → settle weekly', {'v': money(j.cashToCollect)})),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  stat(km(j.totalKm), tr(context, 'Distance')),
                  const SizedBox(width: 8),
                  stat(trn(context, '{m} min', {'m': tripMin}), tr(context, 'Trip time')),
                  const SizedBox(width: 8),
                  onTime
                      ? stat(tr(context, 'On time'), due == null ? tr(context, 'Before deadline') : trn(context, 'Due {t}', {'t': j.deliverBy}), color: _green)
                      : stat(trn(context, '{m} min late', {'m': lateMin.clamp(1, 999)}), trn(context, 'Due {t}', {'t': j.deliverBy}), color: _amber),
                ],
              ),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: _raised,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.card_giftcard_rounded, size: 18, color: _amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            trn(context, '{n} of {goal} trips', {'n': trips.clamp(0, goal), 'goal': goal}),
                            style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          trn(context, '+{v} bonus', {'v': money(5)}),
                          style: AppText.label.copyWith(color: _amber, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: (trips / goal).clamp(0.0, 1.0), minHeight: 8, color: _amber, backgroundColor: _line),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      trips >= goal ? tr(context, 'Bonus unlocked!') : trn(context, '{n} more today to unlock', {'n': goal - trips}),
                      style: AppText.caption.copyWith(color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Text(
                trn(context, 'How was {name}?', {'name': first}),
                textAlign: TextAlign.center,
                style: AppText.label.copyWith(color: const Color(0xFFCBD5E1)),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var s = 1; s <= 5; s++)
                    IconButton(
                      tooltip: trn(context, '{n} stars', {'n': s}),
                      onPressed: () {
                        st.rate(j.id, s);
                        showToast(context, 'Thanks for your rating');
                      },
                      icon: Icon(s <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 34, color: s <= rating ? AppColors.star : _line),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              AppButton(label: 'Find next order', icon: Icons.search_rounded, onPressed: () => _leave(context, 1)),
              const SizedBox(height: 13),
              Material(
                color: _raised,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: _line),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    final nav = Navigator.of(context, rootNavigator: true);
                    _leave(context, 0);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (nav.mounted) showTakeBreakSheet(nav.context);
                    });
                  },
                  child: SizedBox(
                    height: 50,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.coffee_outlined, size: 18, color: Colors.white),
                        const SizedBox(width: 10),
                        T(
                          'Take a break',
                          style: AppText.bodyStrong.copyWith(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => _leave(context, 0),
                  child: T('Back to home', style: AppText.label.copyWith(color: _muted)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// O7 exit: switch tab (pops this screen) and clear the finished job.
void _leave(BuildContext context, int tab) {
  DriverShell.go(context, tab);
  DriverStore.instance.clearCurrent();
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)]),
      ),
    ),
  );
}
