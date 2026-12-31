import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import '../../data/mock_data.dart';
import 'home_state.dart';
import 'home_widgets.dart';
import 'shift_summary_screen.dart';

/// B1 · Take a break — 15 / 30 / 45 / 60 min, then Home switches to B2.
Future<void> showTakeBreakSheet(BuildContext context) async {
  await showCardSheet<void>(context, scroll: true, builder: (ctx) => const _TakeBreakSheet());
}

/// S1 · End shift — on confirm ends the shift and opens S2 · Shift summary.
Future<void> showEndShiftSheet(BuildContext context) async {
  // One sheet at a time (the Online toggle and the End shift button both open it).
  if (_endSheetOpen || DriverStore.instance.shift == ShiftState.off) return;
  _endSheetOpen = true;
  final String? reason;
  try {
    reason = await showCardSheet<String>(context, scroll: true, builder: (ctx) => const _EndShiftSheet());
  } finally {
    _endSheetOpen = false;
  }
  if (reason == null || !context.mounted) return;
  final summary = HomeState.instance.endShift(reason: reason.isEmpty ? null : reason);
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShiftSummaryScreen(summary: summary)));
}

bool _endSheetOpen = false;

// ── B1 ─────────────────────────────────────────────────────────────
class _TakeBreakSheet extends StatefulWidget {
  const _TakeBreakSheet();

  @override
  State<_TakeBreakSheet> createState() => _TakeBreakSheetState();
}

class _TakeBreakSheetState extends State<_TakeBreakSheet> {
  static const _options = [15, 30, 45, 60];
  late int? _min = _options.where((m) => m <= HomeState.instance.breakLeftToday).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final home = HomeState.instance;
    final left = home.breakLeftToday;
    final m = _min;
    final usedAfter = home.breakUsed + (m ?? 0);
    final backAt = clock(DateTime.now().add(Duration(minutes: m ?? 0)));
    return ListenableBuilder(
      listenable: home,
      builder: (context, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(
          'Take a break',
          subtitle: 'New orders pause while you rest. Finish any active delivery first.',
          icon: Icons.coffee_outlined,
          iconFg: AppColors.warning,
          iconBg: AppColors.warningBg,
          inline: true,
        ),
        const SizedBox(height: 18),
        T('BREAK LENGTH', style: AppText.overline.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, o) in _options.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _LengthTile(minutes: o, selected: o == m, enabled: o <= left, onTap: () => setState(() => _min = o))),
          ],
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.borderDefault)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: T('Break allowance today', style: AppText.body.copyWith(color: AppColors.textSecondary))),
              Text(trn(context, '{x} of {y} min', {'x': usedAfter, 'y': HomeState.breakAllowance}), style: AppText.bodyStrong),
            ]),
            const SizedBox(height: 10),
            ProgressTrack(value: usedAfter / HomeState.breakAllowance, color: AppColors.warning, track: AppColors.borderDefault, height: 8),
            const SizedBox(height: 10),
            Text(
              m == null
                  ? tr(context, 'You’ve used all your break time today.')
                  : trn(context, 'Back online at {t} · {m} min left for later', {'t': backAt, 'm': HomeState.breakAllowance - usedAfter}),
              style: AppText.caption,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.borderDefault)),
          child: Column(children: [
            SwitchRow(title: 'Remind me before it ends', sub: '2 minutes before, with sound', value: home.remindBeforeEnd, onChanged: home.setRemind),
            Divider(height: 1, color: AppColors.borderDefault),
            SwitchRow(title: 'Go online automatically', sub: 'When the timer reaches zero', value: home.autoOnline, onChanged: home.setAutoOnline),
          ]),
        ),
        const SizedBox(height: 18),
        AppButton(
          label: m == null ? 'No break time left today' : trn(context, 'Start {m}-min break', {'m': m}),
          icon: Icons.timer_outlined,
          onPressed: m == null
              ? null
              : () {
                  HomeState.instance.startBreak(m);
                  Navigator.pop(context);
                  showToast(context, 'Break started — new orders are paused', icon: Icons.coffee_outlined);
                },
        ),
        const SizedBox(height: 10),
        AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(context)),
      ]),
    );
  }
}

class _LengthTile extends StatelessWidget {
  const _LengthTile({required this.minutes, required this.selected, required this.enabled, required this.onTap});
  final int minutes;
  final bool selected, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : (enabled ? AppColors.textPrimary : AppColors.textDisabled);
    return Material(
      color: selected ? AppColors.bgInverse : AppColors.bgCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.bgInverse : AppColors.borderDefault),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 96,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$minutes', style: AppText.h2.copyWith(color: fg, fontSize: 20)),
            T('min', style: AppText.caption.copyWith(color: selected ? AppColors.slate400 : AppColors.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

// ── S1 ─────────────────────────────────────────────────────────────
class _EndShiftSheet extends StatefulWidget {
  const _EndShiftSheet();

  @override
  State<_EndShiftSheet> createState() => _EndShiftSheetState();
}

class _EndShiftSheetState extends State<_EndShiftSheet> {
  static const _reasons = ['Personal', 'Vehicle issue', 'Weather', 'Low demand', 'Other'];
  String? _reason;

  @override
  Widget build(BuildContext context) {
    final s = DriverStore.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final early = s.shiftLeft > Duration.zero;
        final cashOrders = s.completed.where((c) => c.day == Mock.today && c.cash).length;
        final end = Mock.shiftHours.split('–').last.trim();
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader(
            early ? 'End shift early?' : 'End shift?',
            subtitle: early
                ? trn(context, 'Scheduled until {end} — {left} left. Ending early won’t affect your rating.', {'end': end, 'left': hm(s.shiftLeft)})
                : null,
            icon: Icons.power_settings_new_rounded,
            iconFg: AppColors.actionPrimary,
            iconBg: AppColors.actionPrimarySubtle,
            inline: true,
          ),
          const SizedBox(height: 16),
          InfoTable(rows: [
            InfoRow('Time on shift', hm(s.shiftElapsed)),
            InfoRow('Trips completed', '${s.tripsToday}'),
            InfoRow('Earned today', money(s.earningsToday)),
            InfoRow('Cash on hand', money(s.cashHeld), color: s.cashHeld > 0 ? AppColors.warning : null),
          ]),
          if (s.cashHeld > 0) ...[
            const SizedBox(height: 14),
            NoteBox(
              icon: Icons.warning_amber_rounded,
              tone: NoteTone.warning,
              text: trn(context, 'Settle {cash} cash from {n} orders within 24 hours of ending your shift.', {'cash': money(s.cashHeld), 'n': cashOrders}),
            ),
          ],
          const SizedBox(height: 16),
          T('REASON (OPTIONAL)', style: AppText.overline.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in _reasons)
              ChoicePill(label: r, selected: _reason == r, onTap: () => setState(() => _reason = _reason == r ? null : r)),
          ]),
          const SizedBox(height: 18),
          AppButton(label: 'End shift', icon: Icons.logout_rounded, onPressed: () => Navigator.pop(context, _reason ?? '')),
          const SizedBox(height: 10),
          AppButton(label: 'Keep driving', type: ButtonType.ghost, onPressed: () => Navigator.pop(context)),
        ]);
      },
    );
  }
}
