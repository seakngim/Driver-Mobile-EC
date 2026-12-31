import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import 'new_order_screen.dart';
import 'order_details_screen.dart';
import 'orders_sheets.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';

/// AO1 · Home — Available orders.
class AvailableOrdersScreen extends StatelessWidget {
  const AvailableOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bgSubtle,
    appBar: const AppTopBar('Available orders'),
    body: const SafeArea(top: false, child: AvailableOrdersList(bottomPadding: 40)),
  );
}

/// Online banner + All/Food/Parcel/Mart chips + order cards. Shared by AO1
/// and the "Available" segment of the Orders tab.
class AvailableOrdersList extends StatefulWidget {
  const AvailableOrdersList({super.key, this.bottomPadding = 110});
  final double bottomPadding;

  @override
  State<AvailableOrdersList> createState() => _AvailableOrdersListState();
}

class _AvailableOrdersListState extends State<AvailableOrdersList> {
  int _filter = 0;
  static const _kinds = [null, OrderKind.food, OrderKind.parcel, OrderKind.mart];
  static const _labels = ['All', 'Food', 'Parcel', 'Mart'];

  Widget _card(BuildContext context, DeliveryJob j) => OrderCard(
        job: j,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => j.isNew ? NewOrderScreen(jobId: j.id) : OrderDetailsScreen(jobId: j.id),
          ),
        ),
        onAccept: () => acceptJob(context, j),
        onDecline: () => showRejectSheet(context, j),
      );

  @override
  Widget build(BuildContext context) {
    OrdersState.instance; // starts the "missed offer" watcher
    return ListenableBuilder(
      listenable: DriverStore.instance,
      builder: (context, _) {
        final store = DriverStore.instance;
        final offers = store.offers;
        final kind = _kinds[_filter];
        final shown = kind == null ? offers : offers.where((j) => j.kind == kind).toList();
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, widget.bottomPadding),
          children: [
            _StatusBanner(count: offers.length),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              // End padding so the last chip clears the edge.
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    _Chip(
                      text: '${tr(context, _labels[i])} · ${_kinds[i] == null ? offers.length : offers.where((j) => j.kind == _kinds[i]).length}',
                      selected: i == _filter,
                      onTap: () => setState(() => _filter = i),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (!store.online)
              const EmptyState(
                icon: Icons.pause_circle_outline_rounded,
                title: 'New orders are paused',
                body: 'Start your shift or end your break to receive orders.',
              )
            else if (shown.isEmpty)
              const EmptyState(icon: Icons.inbox_outlined, title: 'No orders right now', body: 'New orders nearby will show up here.')
            else
              // Phone: one column. Tablet (≥ 600 dp): two cards per row.
              for (var i = 0; i < shown.length; i += isTablet(context) ? 2 : 1) ...[
                if (!isTablet(context))
                  _card(context, shown[i])
                else
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _card(context, shown[i])),
                    const SizedBox(width: 14),
                    Expanded(child: i + 1 < shown.length ? _card(context, shown[i + 1]) : const SizedBox.shrink()),
                  ]),
                const SizedBox(height: 14),
              ],
          ],
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final store = DriverStore.instance;
    final (Color bg, Color dot, String text) = switch (store.shift) {
      ShiftState.on => (
        AppColors.successBg,
        AppColors.success,
        trn(context, 'You’re online in {zone} · {n} orders within 5 km', {'zone': Mock.zone, 'n': count}),
      ),
      ShiftState.onBreak => (AppColors.warningBg, AppColors.warning, tr(context, 'You’re on a break · new orders are paused')),
      ShiftState.off => (AppColors.bgMuted, AppColors.textDisabled, tr(context, 'You’re off shift · go online to get orders')),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.label)),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.selected, required this.onTap});
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.bgEmphasis : AppColors.bgMuted,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(text, style: AppText.label.copyWith(color: selected ? AppColors.bgCanvas : AppColors.textBody)),
      ),
    ),
  );
}
