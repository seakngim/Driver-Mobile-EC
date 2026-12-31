import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/geo.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'orders_sheets.dart';
import 'orders_widgets.dart';
import 'route_preview_screen.dart';

/// O2 · Order — Order details (route preview, pickup, drop-off, items,
/// payment & earnings). Offers show Reject / Accept with the countdown.
class OrderDetailsScreen extends StatelessWidget {
  const OrderDetailsScreen({super.key, required this.jobId});
  final String jobId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: DriverStore.instance,
      builder: (context, _) {
        final j = DriverStore.instance.job(jobId);
        if (j == null) {
          return const Scaffold(
            appBar: AppTopBar('Order details'),
            body: Center(
              child: EmptyState(icon: Icons.inbox_outlined, title: 'This order is no longer available'),
            ),
          );
        }
        final offered = j.status == JobStatus.offered;
        return Scaffold(
          backgroundColor: AppColors.bgMuted,
          appBar: AppTopBar(
            'Order details',
            subtitle: '#${j.id}',
            actions: [
              if (offered && j.isNew)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.actionPrimarySubtle, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 14, color: AppColors.textLink),
                        const SizedBox(width: 4),
                        Text(
                          mmss(j.acceptWithin),
                          style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox(width: 40),
            ],
          ),
          body: LoadingGate(
            id: 'order-details',
            skeleton: const OrderDetailsSkeleton(),
            child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 120,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: GeoMap(
                          route: j.path,
                          approach: Geo.approach(j.storeAt),
                          interactive: false,
                          // Room for the 46 px pins above their points.
                          padding: const EdgeInsets.fromLTRB(28, 50, 28, 14),
                          pins: [
                            GeoPin(at: j.storeAt, icon: Icons.storefront_outlined),
                            GeoPin(at: j.dropAt, icon: Icons.home_outlined, color: const Color(0xFF0F172A)),
                          ],
                        ),
                      ),
                      // Tap anywhere on the preview → full-screen route map.
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RoutePreviewScreen(jobId: j.id))),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: IgnorePointer(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.bgCanvas,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 8, offset: Offset(0, 2))],
                            ),
                            child: Icon(Icons.open_in_full_rounded, size: 16, color: AppColors.textPrimary),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.route_outlined, size: 14, color: AppColors.sky300),
                                const SizedBox(width: 6),
                                Text(
                                  '${km(j.totalKm)} · ${trn(context, '{m} min', {'m': j.etaMin + driveMin(j.pickupKm)})}',
                                  style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _Section(
                title: 'Pickup',
                trailing: Text(
                  _cap(tr(context, j.readyIn)),
                  style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w700),
                ),
                child: Row(
                  children: [
                    IconTile(Icons.storefront_outlined, size: 40, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(j.store, style: AppText.title.copyWith(fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(
                            '${j.storeAddress} · ${km(j.pickupKm)}',
                            style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    RoundAction(icon: Icons.call_outlined, size: 36, tooltip: 'Call store', onTap: () => callStore(context, j)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _Section(
                title: 'Drop-off',
                trailing: Text(
                  km(j.dropoffKm),
                  style: AppText.caption.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w700),
                ),
                child: Column(
                  children: [
                    CustomerCard(job: j, bordered: false),
                    if (j.customerNote.isNotEmpty) ...[const SizedBox(height: 8), AlertBox('“${tr(context, j.customerNote)}”', translate: false)],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _Section(
                title: 'Items',
                titleArgs: j.itemCount,
                trailing: T(
                  j.kind == OrderKind.parcel ? 'Parcel' : 'Sealed bag',
                  style: AppText.caption.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w700),
                ),
                child: Column(
                  children: [
                    for (final it in j.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${it.qty}×',
                              style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                it.name,
                                style: AppText.label.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w500),
                              ),
                            ),
                            if (it.note.isNotEmpty) Text(tr(context, it.note), style: AppText.caption),
                          ],
                        ),
                      ),
                    if (j.weight.isNotEmpty) _Line(tr(context, 'Weight'), j.weight),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _Section(
                title: 'Payment & earnings',
                child: Column(
                  children: [
                    _Line(tr(context, j.cash ? 'Customer pays (cash)' : 'Customer paid online'), j.cash ? money(j.cashToCollect) : '—'),
                    _Line(tr(context, 'Delivery fee'), money(j.fee)),
                    if (j.peakBonus > 0) _Line(tr(context, j.bonusLabel.contains('BUSY') ? 'Busy zone bonus' : 'Peak bonus'), money(j.peakBonus)),
                    if (j.tip > 0) _Line(tr(context, 'Tip'), money(j.tip)),
                    Divider(height: 14, color: AppColors.borderDefault),
                    _Line(tr(context, 'You earn'), money(j.earnings), strong: true),
                  ],
                ),
              ),
            ],
          ),
          ),
          bottomNavigationBar: offered
              ? Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgCanvas,
                    border: Border(top: BorderSide(color: AppColors.borderDefault)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: AppButton(
                              label: 'Reject',
                              type: ButtonType.ghost,
                              onPressed: () async {
                                final ok = await showRejectSheet(context, j);
                                if (ok && context.mounted) Navigator.maybePop(context);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppButton(
                              label: trn(context, 'Accept · {v}', {'v': money(j.earnings)}),
                              onPressed: () => acceptJob(context, j, replace: true),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing, this.titleArgs});
  final String title;
  final Widget child;
  final Widget? trailing;
  final int? titleArgs;

  @override
  Widget build(BuildContext context) => AppCard(
    radius: 16,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: titleArgs == null ? Overline(title) : Overline('{t} · {n}', args: {'t': tr(context, title), 'n': titleArgs!})),
            ?trailing,
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.strong = false});
  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppText.label.copyWith(
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              color: strong ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
        Text(value, style: AppText.label.copyWith(fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
      ],
    ),
  );
}
