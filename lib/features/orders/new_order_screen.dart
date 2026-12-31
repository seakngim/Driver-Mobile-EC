import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/geo.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'order_details_screen.dart';
import 'orders_sheets.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';

/// O1 · Order — New order request (map, countdown, accept / reject).
class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key, required this.jobId});
  final String jobId;

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  late final DeliveryJob? _job = DriverStore.instance.job(widget.jobId);
  late final int _total = (_job?.acceptWithin ?? 25).clamp(1, 999);
  Timer? _own;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    OrdersState.instance; // watcher that marks expired offers as missed
    final j = _job;
    // The store only counts down "NEW" offers — count others down here.
    if (j != null && !j.isNew) {
      _own = Timer.periodic(const Duration(seconds: 1), (_) {
        if (j.status == JobStatus.offered && j.acceptWithin > 0) {
          j.acceptWithin--;
          DriverStore.instance.touch();
        }
      });
    }
    DriverStore.instance.addListener(_check);
  }

  @override
  void dispose() {
    _own?.cancel();
    DriverStore.instance.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final j = _job;
    if (j == null || _closed || !mounted) return;
    final missed = j.status == JobStatus.missed || (j.status == JobStatus.offered && j.acceptWithin <= 0);
    // Accepted / rejected from O2 or elsewhere, or timed out: leave quietly.
    if (!missed && j.status == JobStatus.offered) return;
    _closed = true;
    if (missed) showToast(context, 'Order missed · it went to another driver', icon: Icons.timer_off_outlined);
    final route = ModalRoute.of(context);
    if (route == null) return;
    if (route.isCurrent) {
      Navigator.maybePop(context);
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _job;
    if (j == null) {
      return const Scaffold(
        appBar: AppTopBar('New order'),
        body: Center(
          child: EmptyState(icon: Icons.inbox_outlined, title: 'This order is no longer available'),
        ),
      );
    }
    final minutes = j.etaMin + driveMin(j.pickupKm);
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      body: MapSheetLayout(
        map: GeoMap(
          route: j.path,
          approach: Geo.approach(j.storeAt),
          driver: Geo.driver,
          pins: [
            GeoPin(at: j.storeAt, icon: Icons.storefront_outlined, label: j.store, sub: km(j.pickupKm)),
            GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A), label: j.customer, sub: km(j.dropoffKm), dark: true),
          ],
        ),
        overlays: const [MapTopBar()],
        sheet: [
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => OrderDetailsScreen(jobId: j.id))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Overline('New order request', color: AppColors.textLink),
                      const SizedBox(height: 2),
                      Text(
                        [
                          tr(context, j.kindLabel),
                          itemsText(context, j),
                          km(j.totalKm),
                          trn(context, '~{m} min', {'m': minutes}),
                        ].join(' · '),
                        style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ListenableBuilder(
                  listenable: DriverStore.instance,
                  builder: (_, _) => CountdownRing(seconds: j.acceptWithin, total: _total),
                ),
              ],
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(money(j.earnings), style: AppText.display.copyWith(fontSize: 40, letterSpacing: -1.2, height: 1.1)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (j.peakBonus > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(999)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.local_fire_department_outlined, size: 12, color: AppColors.warning),
                          const SizedBox(width: 4),
                          Text(
                            trn(context, 'Includes {v} peak', {'v': money(j.peakBonus)}),
                            style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.warning),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  T('Est. earnings for this trip', style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                ],
              ),
            ],
          ),
          RouteTimeline(
            large: true,
            pickupTitle: j.store,
            pickupSub: [tr(context, 'Pickup'), km(j.pickupKm), tr(context, j.readyIn)].join(' · '),
            dropTitle: j.dropoff,
            dropSub: '${tr(context, 'Drop-off')} · ${trn(context, '{km} from pickup', {'km': km(j.dropoffKm)})}',
          ),
          j.cash
              ? AlertBox(trn(context, 'Cash order · collect {v} from customer', {'v': money(j.cashToCollect)}), tone: AlertTone.success, translate: false)
              : const AlertBox('Paid online · nothing to collect', tone: AlertTone.info, icon: Icons.account_balance_wallet_outlined),
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 56,
                child: OutlinedButton(
                  onPressed: () async {
                    final rejected = await showRejectSheet(context, j);
                    if (rejected && context.mounted) {
                      _closed = true;
                      Navigator.maybePop(context);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    side: BorderSide(color: AppColors.borderDefault, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Tooltip(
                    message: tr(context, 'Reject order'),
                    child: Icon(Icons.close_rounded, size: 22, color: AppColors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: AppColors.actionPrimary,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      acceptJob(context, j, replace: true);
                      _closed = j.status != JobStatus.offered;
                    },
                    child: SizedBox(
                      height: 54,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: T('Accept order', maxLines: 1, style: AppText.button.copyWith(color: Colors.white)),
                          ),
                          const SizedBox(width: 10),
                          const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
