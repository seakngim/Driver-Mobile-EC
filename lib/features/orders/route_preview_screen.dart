import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/geo_map.dart';
import '../../data/driver_store.dart';
import '../../data/geo.dart';
import '../../data/models.dart';
import 'drive_sim.dart';
import 'orders_widgets.dart';

enum _Focus { all, toStore, toCustomer }

/// Full-screen route preview, opened from the map on O2 · Order details.
/// Pan / pinch to explore; the chips refit the camera to one leg.
class RoutePreviewScreen extends StatefulWidget {
  const RoutePreviewScreen({super.key, required this.jobId});
  final String jobId;

  @override
  State<RoutePreviewScreen> createState() => _RoutePreviewScreenState();
}

class _RoutePreviewScreenState extends State<RoutePreviewScreen> {
  _Focus _focus = _Focus.all;

  @override
  Widget build(BuildContext context) {
    final j = DriverStore.instance.job(widget.jobId);
    if (j == null) {
      return const Scaffold(
        appBar: AppTopBar('Route'),
        body: EmptyState(icon: Icons.map_outlined, title: 'No active order'),
      );
    }
    final toStore = Geo.approach(j.storeAt);
    final pickupMin = driveMin(j.pickupKm);
    final fit = switch (_focus) {
      _Focus.all => <LatLng>[...toStore, ...j.path],
      _Focus.toStore => toStore,
      _Focus.toCustomer => j.path,
    };
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: DriveSim.instance,
                    builder: (context, _) => GeoMap(
                      route: _focus == _Focus.toStore ? toStore : j.path,
                      approach: _focus == _Focus.toStore ? const [] : toStore,
                      // Live position while this order is being driven.
                      driver: (DriveSim.instance.isFor(j, JobStatus.toStore) || DriveSim.instance.isFor(j, JobStatus.delivering))
                          ? DriveSim.instance.position
                          : Geo.driver,
                      driverHeading: DriveSim.instance.heading,
                      fitTo: fit,
                      padding: const EdgeInsets.fromLTRB(56, 120, 56, 48),
                      pins: [
                        GeoPin(at: j.storeAt, icon: Icons.storefront_outlined, label: j.store, sub: tr(context, 'Pickup')),
                        GeoPin(
                          at: j.dropAt,
                          icon: Icons.home_outlined,
                          color: const Color(0xFF0F172A),
                          label: j.customer,
                          sub: tr(context, 'Drop-off'),
                          dark: true,
                        ),
                      ],
                    ),
                  ),
                ),
                MapTopBar(
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.bgCanvas,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 12, offset: Offset(0, 4))],
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.route_outlined, size: 18, color: AppColors.actionPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${tr(context, 'Route')} · #${j.id}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodyStrong.copyWith(fontSize: 15),
                          ),
                        ),
                        Text(km(j.totalKm), style: AppText.label.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Bottom card: legs + focus chips.
          Container(
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 24, offset: Offset(0, -6))],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        for (final (f, label) in const [(_Focus.all, 'Full route'), (_Focus.toStore, 'To store'), (_Focus.toCustomer, 'To customer')]) ...[
                          if (f != _Focus.all) const SizedBox(width: 8),
                          Expanded(
                            child: _FocusChip(label: label, selected: _focus == f, onTap: () => setState(() => _focus = f)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Leg(
                      icon: Icons.navigation_rounded,
                      fg: AppColors.info,
                      bg: AppColors.infoBg,
                      title: trn(context, 'You → {place}', {'place': j.store}),
                      sub: j.storeAddress,
                      km: j.pickupKm,
                      min: pickupMin,
                      active: _focus != _Focus.toCustomer,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 17),
                      child: Container(width: 2, height: 12, color: AppColors.borderDefault),
                    ),
                    _Leg(
                      icon: Icons.storefront_outlined,
                      fg: AppColors.actionPrimary,
                      bg: AppColors.actionPrimarySubtle,
                      title: trn(context, '{store} → {customer}', {'store': j.store, 'customer': j.customer}),
                      sub: j.dropoff,
                      km: j.dropoffKm,
                      min: j.etaMin,
                      active: _focus != _Focus.toStore,
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: AppColors.borderDefault),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: T('Total trip', style: AppText.bodyStrong.copyWith(fontSize: 15))),
                        Text(
                          '${km(j.totalKm)} · ${trn(context, '{m} min', {'m': pickupMin + j.etaMin})}',
                          style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    T('Pinch to zoom · drag to move the map', style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusChip extends StatelessWidget {
  const _FocusChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.bgEmphasis : AppColors.bgMuted,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: T(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: selected ? AppColors.bgCanvas : AppColors.textBody),
        ),
      ),
    ),
  );
}

class _Leg extends StatelessWidget {
  const _Leg({
    required this.icon,
    required this.fg,
    required this.bg,
    required this.title,
    required this.sub,
    required this.km,
    required this.min,
    required this.active,
  });
  final IconData icon;
  final Color fg, bg;
  final String title, sub;
  final double km;
  final int min;
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 160),
    opacity: active ? 1 : 0.45,
    child: Row(
      children: [
        IconTile(icon, fg: fg, bg: bg, size: 36, iconSize: 18, radius: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 14)),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${km.toStringAsFixed(1)} km',
              style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            Text(trn(context, '{m} min', {'m': min}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
          ],
        ),
      ],
    ),
  );
}
