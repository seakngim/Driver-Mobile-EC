import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'orders_widgets.dart';

/// O3 · Reject with reason. Returns true when the order was rejected.
Future<bool> showRejectSheet(BuildContext context, DeliveryJob job) async {
  final ok = await showCardSheet<bool>(context, scroll: true, builder: (_) => _RejectSheet(job: job));
  if (ok == true && context.mounted) showToast(context, 'Order rejected', icon: Icons.block_rounded);
  return ok == true;
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.job});
  final DeliveryJob job;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  static const _reasons = ['Pickup is too far', 'Delivery fee is too low', 'My vehicle can’t carry it', 'I’m about to go offline', 'Other'];
  String? _reason;
  final _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  bool get _valid => _reason != null && (_reason != 'Other' || _other.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final acc = DriverStore.instance.acceptance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        T('Why are you rejecting this order?', style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        T(
          'Your answer helps us send you better orders. It isn’t shared with the store.',
          style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),
        for (final r in _reasons) OptionTile(label: r, selected: _reason == r, onTap: () => setState(() => _reason = r)),
        if (_reason == 'Other') ...[
          const SizedBox(height: 4),
          AppTextField(label: 'Tell us more', hint: 'Type your reason', controller: _other, onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        AlertBox(
          trn(context, 'Acceptance rate will drop from {a}% to {b}%. Stay above 80% to keep priority orders.', {'a': acc, 'b': (acc - 1).clamp(0, 100)}),
          translate: false,
          icon: Icons.error_outline_rounded,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            SizedBox(
              width: 130,
              child: AppButton(label: 'Keep order', type: ButtonType.ghost, onPressed: () => Navigator.pop(context, false)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: 'Reject order',
                type: ButtonType.dark,
                onPressed: _valid
                    ? () {
                        final reason = _reason == 'Other' ? _other.text.trim() : _reason!;
                        DriverStore.instance.reject(widget.job.id, reason);
                        Navigator.pop(context, true);
                      }
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// O6h · Proof of delivery help.
Future<void> showProofHelpSheet(BuildContext context, DeliveryJob job) => showCardSheet<void>(
  context,
  scroll: true,
  builder: (ctx) {
    final first = customerFirst(job);
    Widget step(IconData icon, Color fg, Color bg, String title, String body, {bool top = false}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: top ? Border(top: BorderSide(color: AppColors.borderDefault)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, fg: fg, bg: bg, size: 36, iconSize: 18, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                T(title, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                const SizedBox(height: 3),
                T(
                  body,
                  style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(
          'Proof of delivery',
          subtitle: 'Three quick checks before you finish the order.',
          icon: Icons.help_outline_rounded,
          iconFg: AppColors.info,
          iconBg: AppColors.infoBg,
          inline: true,
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Column(
            children: [
              step(
                Icons.payments_outlined,
                AppColors.warning,
                AppColors.warningBg,
                '1 · Collect cash',
                'Tap the amount the customer gave you. Change is shown in USD and KHR. Use Other for any amount.',
              ),
              step(
                Icons.key_outlined,
                AppColors.info,
                AppColors.infoBg,
                '2 · Delivery PIN',
                'Ask the customer for the 4-digit PIN in their Red Ant app. Don’t hand over the order without it.',
                top: true,
              ),
              step(
                Icons.photo_camera_outlined,
                AppColors.textBody,
                AppColors.bgMuted,
                '3 · Photo at the door',
                'Optional. Show the bag and the door or gate. It must be taken within 50 m of the drop-off.',
                top: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Overline('Customer can’t find the PIN?', color: AppColors.textSecondary),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SoftButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: trn(ctx, 'Message {name}', {'name': first}),
                height: 48,
                onTap: () {
                  Navigator.pop(ctx);
                  openChat(context, job);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: trn(ctx, 'Call {name}', {'name': first}),
                icon: Icons.call_outlined,
                type: ButtonType.success,
                size: ButtonSize.medium,
                onPressed: () {
                  Navigator.pop(ctx);
                  callCustomer(context, job);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppButton(label: 'Got it', onPressed: () => Navigator.pop(ctx)),
      ],
    );
  },
);

/// Report an issue at the store (O4 "Report issue").
Future<void> showReportIssueSheet(BuildContext context) async {
  final ok = await showCardSheet<bool>(context, scroll: true, builder: (_) => const _ReportSheet());
  if (ok == true && context.mounted) showToast(context, 'Issue reported to support');
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  static const _issues = ['Store is closed', 'Order is taking too long', 'Items are missing', 'Other'];
  String? _sel;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SheetHeader('Report an issue', subtitle: 'Support will get back to you in a few minutes.', icon: Icons.outlined_flag_rounded, inline: true),
      const SizedBox(height: 16),
      for (final i in _issues) OptionTile(label: i, selected: _sel == i, onTap: () => setState(() => _sel = i)),
      const SizedBox(height: 8),
      AppButton(label: 'Send report', onPressed: _sel == null ? null : () => Navigator.pop(context, true)),
    ],
  );
}
