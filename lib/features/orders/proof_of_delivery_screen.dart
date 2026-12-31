import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import 'drive_sim.dart' show tripMinutes;
import 'orders_sheets.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';
import 'pin_boxes.dart';
import 'proof_photo_screens.dart';

/// O6 · Order — Proof of delivery (cash, delivery PIN, photo at the door).
/// Mock rules: any 4-digit PIN is verified except 0000.
class ProofOfDeliveryScreen extends StatefulWidget {
  const ProofOfDeliveryScreen({super.key});

  @override
  State<ProofOfDeliveryScreen> createState() => _ProofOfDeliveryScreenState();
}

class _ProofOfDeliveryScreenState extends State<ProofOfDeliveryScreen> {
  final _pin = TextEditingController();
  final _pinFocus = FocusNode();

  /// Amount the customer handed over (null = not chosen yet).
  double? _given;
  int _chip = -1;
  ProofShot? _shot;

  @override
  void dispose() {
    _pin.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  static const _maxTries = 3;
  int _wrongTries = 0;
  bool _pinWrong = false;

  /// Mock rule: any 4 digits match except 0000.
  bool get _pinOk => _pin.text.length == 4 && _pin.text != '0000';
  bool get _pinLocked => _wrongTries >= _maxTries;

  void _onPin(String v) {
    setState(() => _pinWrong = false);
    if (v.length < 4) return;
    if (_pinOk) {
      _pinFocus.unfocus();
      return;
    }
    // Wrong: shake, show the error, then clear for the next try.
    setState(() {
      _wrongTries++;
      _pinWrong = true;
    });
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _pin.clear();
      if (_pinLocked) _pinFocus.unfocus();
      setState(() {});
    });
  }

  Future<void> _otherAmount(double due) async {
    final ctrl = TextEditingController();
    final v = await showCardSheet<double>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final n = double.tryParse(ctrl.text.replaceAll(',', '.'));
          final err = ctrl.text.isNotEmpty && (n == null || n < due) ? 'Amount is less than the order total' : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader('Amount received', subtitle: trn(ctx, 'Order total {v}', {'v': money(due)}), icon: Icons.payments_outlined, inline: true),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Cash from customer',
                controller: ctrl,
                prefixText: r'$',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                error: err,
                onChanged: (_) => set(() {}),
              ),
              const SizedBox(height: 16),
              AppButton(label: 'Confirm amount', onPressed: n != null && n >= due ? () => Navigator.pop(ctx, n) : null),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
    if (v != null) _pick(v, 3);
  }

  @override
  Widget build(BuildContext context) {
    final j = DriverStore.instance.current;
    if (j == null) {
      return const Scaffold(
        appBar: AppTopBar('Complete delivery'),
        body: Center(
          child: EmptyState(icon: Icons.inbox_outlined, title: 'No active order'),
        ),
      );
    }
    final due = j.cashToCollect;
    final options = <(String, double)>[('Exact', due), (money(15), 15), (money(20), 20)];
    final cashOk = !j.cash || _given != null;
    final canComplete = cashOk && _pinOk;

    Widget header(String title, bool done, {Widget? trailing, VoidCallback? onTap}) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: done ? AppColors.success : AppColors.bgCanvas,
              shape: BoxShape.circle,
              border: done ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
            ),
            child: done ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(child: T(title, style: AppText.title.copyWith(fontSize: 15))),
          ?trailing,
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: AppTopBar(
        'Complete delivery',
        actions: [SquareButton(icon: Icons.help_outline_rounded, tooltip: 'Help', onTap: () => showProofHelpSheet(context, j))],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: const JobStepper(step: 3)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          if (j.cash) ...[
            AppCard(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header(
                    'Collect cash',
                    _given != null,
                    // Ticking the circle = customer paid the exact amount.
                    onTap: _given == null ? () => _pick(due, 0) : null,
                    trailing: Text(money(due), style: AppText.h3.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 12),
                  T('Tap the amount the customer gave you', style: AppText.caption),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < 4; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Material(
                            color: _chip == i ? AppColors.bgEmphasis : AppColors.bgMuted,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: i == 3 ? () => _otherAmount(due) : () => _pick(options[i].$2, i),
                              child: SizedBox(
                                height: 40,
                                child: Center(
                                  child: Text(
                                    i == 3 ? (_chip == 3 ? money(_given!) : tr(context, 'Other')) : (i == 0 ? tr(context, 'Exact') : options[i].$1),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.bodyStrong.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: _chip == i ? AppColors.bgCanvas : AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_given != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(color: AppColors.successBg, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Expanded(
                            child: T(_given! - due < 0.005 ? 'No change needed' : 'Give change', style: AppText.label.copyWith(color: AppColors.success)),
                          ),
                          if (_given! - due >= 0.005)
                            Text(
                              '${money(_given! - due)}  ·  ≈ ${khr(_given! - due)}',
                              style: AppText.bodyStrong.copyWith(color: AppColors.success, fontWeight: FontWeight.w800),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          AppCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header(
                  'Delivery PIN',
                  _pinOk,
                  trailing: _pinOk
                      ? T('Verified', style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.success))
                      : null,
                ),
                const SizedBox(height: 12),
                Text(
                  trn(context, 'Ask {name} for the 4-digit PIN from their order screen.', {'name': customerFirst(j)}),
                  style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 12),
                PinBoxes(
                  controller: _pin,
                  focusNode: _pinFocus,
                  state: _pinOk ? PinState.ok : (_pinWrong ? PinState.wrong : PinState.typing),
                  shakeKey: _wrongTries,
                  enabled: !_pinOk && !_pinLocked,
                  onChanged: _onPin,
                ),
                const SizedBox(height: 10),
                if (_pinLocked)
                  _PinLocked(
                    name: customerFirst(j),
                    onCall: () => callCustomer(context, j),
                    onChat: () => openChat(context, j),
                    onRetry: () => setState(() {
                      _wrongTries = 0;
                      _pinWrong = false;
                      _pin.clear();
                      _pinFocus.requestFocus();
                    }),
                  )
                else if (_pinWrong)
                  Row(children: [
                    Icon(Icons.error_outline_rounded, size: 16, color: AppColors.danger),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        trn(context, 'Wrong PIN · {n} tries left. Ask {name} to check it.', {'n': _maxTries - _wrongTries, 'name': customerFirst(j)}),
                        style: AppText.caption.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ])
                else if (_pinOk)
                  Row(children: [
                    Icon(Icons.verified_rounded, size: 16, color: AppColors.success),
                    const SizedBox(width: 6),
                    Expanded(child: T('PIN matches this order', style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w600))),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => setState(() {
                        _pin.clear();
                        _pinFocus.requestFocus();
                      }),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: T('Change', style: AppText.caption.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ])
                else
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => showProofHelpSheet(context, j),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.help_outline_rounded, size: 16, color: AppColors.textLink),
                        const SizedBox(width: 6),
                        T('Customer can’t find the PIN?', style: AppText.caption.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header(
                  'Photo at the door',
                  j.proofPhoto,
                  trailing: T('Optional', style: AppText.caption.copyWith(color: AppColors.textDisabled)),
                ),
                const SizedBox(height: 12),
                _photoRow(j.proofPhoto ? (_shot ?? (shot: 0, time: '')) : null, j.dropoff),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          border: Border(top: BorderSide(color: AppColors.borderDefault)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!canComplete)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: T(
                      !cashOk ? 'Select the cash you received' : 'Enter the delivery PIN to finish',
                      style: AppText.caption,
                      textAlign: TextAlign.center,
                    ),
                  ),
                AppButton(
                  label: 'Complete delivery',
                  icon: Icons.check_rounded,
                  type: ButtonType.success,
                  onPressed: canComplete
                      ? () {
                          OrdersState.instance.mark(j.id, Stage.delivered);
                          DriverStore.instance.completeDelivery(minutes: tripMinutes(j));
                          Navigator.pop(context);
                        }
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pick(double amount, int chip) => setState(() {
    _given = amount;
    _chip = chip;
  });

  Widget _photoRow(ProofShot? shot, String address) {
    final has = shot != null;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: has ? () => _viewPhoto(shot, address) : () => _takePhoto(address),
      child: Row(
        children: [
          Container(
            width: 84,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: has ? null : AppColors.bgMuted,
              border: has ? null : Border.all(color: AppColors.borderStrong),
            ),
            child: has
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      DoorPhoto(shot.shot),
                      const Positioned(right: 4, bottom: 4, child: Icon(Icons.zoom_in_rounded, size: 18, color: Colors.white)),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [Icon(Icons.add_a_photo_outlined, size: 22, color: AppColors.textSecondary)],
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                T(has ? 'Photo added' : 'Take a photo', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  has
                      ? [if (shot.time.isNotEmpty) shot.time, tr(context, 'GPS matched'), '12 m'].join(' · ')
                      : tr(context, 'Show the bag and the door or gate'),
                  style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _SmallButton(
            icon: has ? Icons.refresh_rounded : Icons.photo_camera_outlined,
            label: has ? 'Retake' : 'Open camera',
            onTap: () => _takePhoto(address),
          ),
        ],
      ),
    );
  }

  Future<void> _takePhoto(String address) async {
    final r = await takeProofPhoto(context, address: address);
    if (r == null || !mounted) return;
    setState(() => _shot = r);
    DriverStore.instance.setProofPhoto(true);
    showToast(context, 'Photo added', icon: Icons.photo_camera_outlined);
  }

  Future<void> _viewPhoto(ProofShot shot, String address) async {
    final a = await showProofPhotoViewer(context, shot, address: address);
    if (!mounted) return;
    switch (a) {
      case ProofPhotoAction.retake:
        await _takePhoto(address);
      case ProofPhotoAction.delete:
        setState(() => _shot = null);
        DriverStore.instance.setProofPhoto(false);
        showToast(context, 'Photo removed', icon: Icons.delete_outline_rounded);
      case null:
        break;
    }
  }
}

/// Compact tinted button (Retake / Open camera) — always looks tappable.
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.actionPrimarySubtle,
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: AppColors.actionPrimary),
            const SizedBox(width: 5),
            T(
              label,
              style: AppText.label.copyWith(color: AppColors.actionPrimary, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shown after 3 wrong PINs.
class _PinLocked extends StatelessWidget {
  const _PinLocked({required this.name, required this.onCall, required this.onChat, required this.onRetry});
  final String name;
  final VoidCallback onCall, onChat, onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.danger),
            const SizedBox(width: 6),
            Expanded(child: T('3 wrong PINs. Don’t hand over the order yet.', style: AppText.label.copyWith(color: AppColors.danger, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 4),
          Text(
            trn(context, 'Ask {name} to open the order in their Red Ant app and read the PIN to you.', {'name': name}),
            style: AppText.caption.copyWith(color: AppColors.textBody),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: AppButton(label: trn(context, 'Call {name}', {'name': name}), icon: Icons.call_outlined, type: ButtonType.success, size: ButtonSize.medium, onPressed: onCall)),
            const SizedBox(width: 8),
            Expanded(child: AppButton(label: 'Try again', icon: Icons.refresh_rounded, type: ButtonType.secondary, size: ButtonSize.medium, onPressed: onRetry)),
          ]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onChat,
              icon: Icon(Icons.chat_bubble_outline_rounded, size: 16, color: AppColors.textLink),
              label: Text(trn(context, 'Message {name}', {'name': name}), style: AppText.caption.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      );
}
