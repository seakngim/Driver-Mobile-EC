import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P5 · Notification settings (switches). "New order requests" and
/// "Security alerts" are always on (lock icon).
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  static const _groups = <(String, List<(String, String)>)>[
    ('Orders', [
      ('New order requests', 'Sound + vibration, even on silent'),
      ('Order updates', 'Store ready, customer messages'),
    ]),
    ('Earnings', [
      ('Payouts', 'When money is sent to ABA / Wing'),
      ('Bonuses & peak hours', 'Nearby surge and bonus challenges'),
    ]),
    ('Account', [
      ('Security alerts', 'New sign-ins, password changes'),
      ('Document reminders', '30 and 7 days before expiry'),
      ('Tips & promotions', 'Driver news and partner offers'),
    ]),
  ];

  static const sounds = ['Red Ant ping (loud)', 'Classic bell', 'Soft chime', 'Vibrate only'];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ProfileState.instance,
      builder: (context, _) {
        final p = ProfileState.instance;
        return ProfilePage(
          title: 'Notifications',
          children: [
            for (final (title, rows) in _groups) ...[
              GroupLabel(title),
              MenuCard(children: [
                for (final (label, sub) in rows) _SwitchRow(label: label, sub: sub),
              ]),
              const SizedBox(height: 18),
            ],
            MenuCard(children: [
              MenuRow(
                icon: Icons.volume_up_outlined,
                label: 'New order sound',
                sub: p.newOrderSound,
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                onTap: () => _pickSound(context),
              ),
            ]),
          ],
        );
      },
    );
  }

  static Future<void> _pickSound(BuildContext context) => showCardSheet<void>(
        context,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHeader('New order sound', subtitle: 'Plays with every new order request.'),
          const SizedBox(height: 16),
          for (final s in sounds)
            OptionTile(
              label: s,
              icon: s == 'Vibrate only' ? Icons.vibration_rounded : Icons.music_note_outlined,
              selected: ProfileState.instance.newOrderSound == s,
              onTap: () {
                ProfileState.instance.set(newOrderSound: s);
                Navigator.pop(ctx);
              },
            ),
        ]),
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.label, required this.sub});
  final String label, sub;

  @override
  Widget build(BuildContext context) {
    final p = ProfileState.instance;
    final locked = ProfileState.lockedNotifications.contains(label);
    final on = p.notify[label] ?? false;
    return Material(
      color: AppColors.bgCanvas,
      child: InkWell(
        onTap: locked
            ? () => showToast(context, 'This alert can’t be turned off', icon: Icons.lock_outline_rounded)
            : () => p.setNotify(label, !on),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: T(label, style: AppText.title.copyWith(fontSize: 16, fontWeight: FontWeight.w600))),
                  if (locked) ...[const SizedBox(width: 6), Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.textDisabled)],
                ]),
                Text(tr(context, sub), style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400)),
              ]),
            ),
            const SizedBox(width: 8),
            ProfileToggle(
              value: on,
              locked: locked,
              onChanged: (v) => p.setNotify(label, v),
            ),
          ]),
        ),
      ),
    );
  }
}
