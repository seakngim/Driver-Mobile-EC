import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../shell/driver_shell.dart';
import 'active_job_screen.dart';
import 'available_orders_screen.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';

/// Orders tab (no dedicated Figma frame): Available (AO1 list) · Active
/// (current job) · Completed (today's trips, newest first).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int _seg = 0;

  @override
  Widget build(BuildContext context) {
    OrdersState.instance; // starts the "missed offer" watcher
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: AppTopBar(
        'Orders',
        onBack: () => DriverShell.backToHome(context),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ListenableBuilder(
              listenable: DriverStore.instance,
              builder: (context, _) {
                // Live counts: offers, current job, today's completed trips.
                final s = DriverStore.instance;
                final active = s.current != null && s.current!.active ? 1 : 0;
                final today = s.completed.where((c) => c.day == Mock.today).length;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _Segmented(
                      labels: ['Available', 'Active', 'Completed'],
                      counts: [s.offers.length, active, today],
                      selected: _seg,
                      onSelected: (i) => setState(() => _seg = i),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
      body: LoadingGate(
        id: 'orders',
        skeleton: const OrdersSkeleton(),
        child: switch (_seg) {
        0 => const AvailableOrdersList(),
        1 => const _ActiveTab(),
        _ => const _CompletedTab(),
      },
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.labels, required this.counts, required this.selected, required this.onSelected});
  final List<String> labels;
  final List<int> counts;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == selected,
              button: true,
              child: GestureDetector(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? AppColors.bgCanvas : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: i == selected ? const [BoxShadow(color: Color(0x140F172A), blurRadius: 6, offset: Offset(0, 2))] : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          tr(context, labels[i]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label.copyWith(color: i == selected ? AppColors.textPrimary : AppColors.textSecondary),
                        ),
                      ),
                      if (counts[i] > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: i == selected ? AppColors.actionPrimary : AppColors.borderDefault,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            counts[i] > 99 ? '99+' : '${counts[i]}',
                            maxLines: 1,
                            style: AppText.overline.copyWith(letterSpacing: 0, color: i == selected ? Colors.white : AppColors.textBody),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// ── Active ────────────────────────────────────────────────────────
class _ActiveTab extends StatelessWidget {
  const _ActiveTab();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: DriverStore.instance,
    builder: (context, _) {
      final j = DriverStore.instance.current;
      if (j == null || !j.active) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
          children: const [
            EmptyState(icon: Icons.delivery_dining_outlined, title: 'No active order', body: 'Accept an order from the Available list to start a delivery.'),
          ],
        );
      }
      final (String step, Color fg, Color bg) = switch (j.status) {
        JobStatus.toStore => ('Heading to store', AppColors.infoText, AppColors.infoBg),
        JobStatus.atStore => ('At the store', AppColors.warning, AppColors.warningBg),
        JobStatus.delivering => ('Delivering', AppColors.infoText, AppColors.infoBg),
        _ => ('At drop-off', AppColors.success, AppColors.successBg),
      };
      void open() => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ActiveJobScreen()));
      final w = MediaQuery.sizeOf(context).width;
      // Tablet: the single active card is centred at ≤ 640 dp.
      final side = w > 672 ? (w - 640) / 2 : 16.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 16, side, 110),
        children: [
          AppCard(
            radius: 20,
            onTap: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Pill(step, fg: fg, bg: bg, dot: true)),
                    const SizedBox(width: 6),
                    Tag(tr(context, j.kindLabel), fg: AppColors.textBody, bg: AppColors.bgMuted),
                    const Spacer(),
                    const SizedBox(width: 8),
                    Text('#${j.id}', maxLines: 1, style: mono(12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 12),
                RouteTimeline(
                  pickupTitle: j.store,
                  pickupSub: '${tr(context, 'Pickup')} · ${j.storeAddress}',
                  dropTitle: j.dropoff,
                  dropSub: '${tr(context, 'Drop-off')} · ${j.customer}',
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.borderDefault)),
                  ),
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      MetaItem(Icons.inventory_2_outlined, itemsText(context, j)),
                      j.cash
                          ? MetaItem(Icons.payments_outlined, trn(context, 'Cash {v}', {'v': money(j.cashToCollect)}))
                          : MetaItem(Icons.account_balance_wallet_outlined, tr(context, 'Paid online')),
                      MetaItem(Icons.attach_money_rounded, trn(context, 'You earn {v}', {'v': money(j.earnings)})),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppButton(label: 'Continue delivery', trailingIcon: Icons.arrow_forward_rounded, onPressed: open),
              ],
            ),
          ),
        ],
      );
    },
  );
}

// ── Completed ─────────────────────────────────────────────────────
class _CompletedTab extends StatelessWidget {
  const _CompletedTab();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: DriverStore.instance,
    builder: (context, _) {
      final s = DriverStore.instance;
      final today = s.completed.where((c) => c.day == Mock.today).toList();
      if (today.isEmpty) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
          children: const [EmptyState(icon: Icons.task_alt_rounded, title: 'No trips yet today', body: 'Finished deliveries will show up here.')],
        );
      }
      final total = today.fold<double>(0, (a, c) => a + c.total);
      final distance = today.fold<double>(0, (a, c) => a + c.km);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          Row(
            children: [
              _Stat(value: '${today.length}', label: tr(context, 'Trips')),
              const SizedBox(width: 8),
              _Stat(value: money(total), label: tr(context, 'Earned')),
              const SizedBox(width: 8),
              _Stat(value: km(distance), label: tr(context, 'Distance')),
            ],
          ),
          const SizedBox(height: 16),
          SectionHead(trn(context, 'Today · {day}', {'day': Mock.today})),
          const SizedBox(height: 10),
          // Phone: one column. Tablet (≥ 600 dp): two cards per row.
          for (var i = 0; i < today.length; i += isTablet(context) ? 2 : 1) ...[
            if (!isTablet(context))
              _CompletedCard(c: today[i])
            else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _CompletedCard(c: today[i])),
                const SizedBox(width: 10),
                Expanded(child: i + 1 < today.length ? _CompletedCard(c: today[i + 1]) : const SizedBox.shrink()),
              ]),
            const SizedBox(height: 10),
          ],
        ],
      );
    },
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 11)),
        ],
      ),
    ),
  );
}

class _CompletedCard extends StatelessWidget {
  const _CompletedCard({required this.c});
  final CompletedDelivery c;

  String get _kind => switch (c.kind) {
    OrderKind.food => 'Food',
    OrderKind.parcel => 'Parcel',
    OrderKind.mart => 'Mart',
  };

  @override
  Widget build(BuildContext context) => AppCard(
    radius: 20,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    onTap: () => _details(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Tag(tr(context, _kind), fg: AppColors.textBody, bg: AppColors.bgMuted),
            const SizedBox(width: 6),
            if (c.cash) Tag(tr(context, 'Cash'), fg: AppColors.success, bg: AppColors.successBg),
            const Spacer(),
            Text(money(c.total), style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 10),
        RouteTimeline(
          pickupTitle: c.store,
          pickupSub: '${tr(context, 'Pickup')} · #${c.id}',
          dropTitle: c.dropoff,
          dropSub: [
            trn(context, 'Delivered {t}', {'t': c.time}),
            km(c.km),
            trn(context, '{m} min', {'m': c.minutes}),
          ].join(' · '),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var s = 1; s <= 5; s++)
              Icon(s <= c.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: s <= c.rating ? AppColors.star : AppColors.borderStrong),
            const Spacer(),
            if (c.tip > 0) Pill.success(trn(context, 'Tip {v}', {'v': money(c.tip)})),
          ],
        ),
      ],
    ),
  );

  void _details(BuildContext context) => showCardSheet<void>(
    context,
    builder: (ctx) {
      Widget line(String l, String v, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(l, style: strong ? AppText.bodyStrong : AppText.body.copyWith(color: AppColors.textSecondary)),
            ),
            Text(v, style: strong ? AppText.title : AppText.bodyStrong),
          ],
        ),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(
            trn(ctx, 'Trip #{id}', {'id': c.id}),
            subtitle: '${c.day} · ${c.time} · ${c.store} → ${c.dropoff}',
            icon: Icons.receipt_long_outlined,
            inline: true,
          ),
          const SizedBox(height: 14),
          line(tr(ctx, 'Delivery fee'), money(c.fee)),
          if (c.bonus > 0) line(tr(ctx, 'Bonuses'), money(c.bonus)),
          if (c.tip > 0) line(tr(ctx, 'Tip'), money(c.tip)),
          Divider(color: AppColors.borderDefault),
          line(tr(ctx, 'You earned'), money(c.total), strong: true),
          line(tr(ctx, 'Distance'), km(c.km)),
          line(tr(ctx, 'Trip time'), trn(ctx, '{m} min', {'m': c.minutes})),
          if (c.cash) line(tr(ctx, 'Payment'), tr(ctx, 'Cash')),
          const SizedBox(height: 12),
          AppButton(label: 'Close', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
        ],
      );
    },
  );
}
