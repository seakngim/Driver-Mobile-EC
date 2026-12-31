import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P21 · Driver level (Gold).
class DriverLevelScreen extends StatelessWidget {
  const DriverLevelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const pts = ProfileState.points, next = ProfileState.nextLevelAt;
    final levels = <(String, String, String, Color, Widget)>[
      ('Bronze', '0', 'Standard orders', AppColors.textSecondary, const Pill.neutral('Reached', uppercase: true)),
      ('Silver', '300', 'Weekly goal bonus', AppColors.textSecondary, const Pill.neutral('Reached', uppercase: true)),
      ('Gold', '600', 'Priority at peak times', AppColors.warning, const Pill.warning('You', uppercase: true)),
      ('Platinum', '1,000', 'Top dispatch priority', AppColors.info, const Pill.info('Next level', uppercase: true)),
    ];
    return ProfilePage(
      title: 'Driver level',
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile(Icons.workspace_premium_outlined, fg: AppColors.warning, bg: AppColors.bgCanvas, size: 56, iconSize: 28, radius: 16),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, 'Current level').toUpperCase(),
                      style: AppText.overline.copyWith(color: AppColors.warning, letterSpacing: AppText.khmer ? 0 : 0.6)),
                  T('Gold driver', style: AppText.h1.copyWith(fontSize: 24)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(trn(context, '{n} points', {'n': pts}), style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700))),
              Text(trn(context, 'Platinum at {n}', {'n': '1,000'}), style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 8),
            ProgressBar(value: pts / next, color: AppColors.warning, track: AppColors.bgCanvas),
            const SizedBox(height: 10),
            Text(trn(context, '{n} points to Platinum · points reset on the 1st of each month', {'n': next - pts}),
                style: AppText.label.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w500)),
          ]),
        ),
        const SizedBox(height: 18),
        const GroupLabel('Your Gold benefits'),
        MenuCard(children: [
          for (final (t, s) in const [
            ('Priority orders at peak times', 'Nearby orders are offered to you first'),
            ('Weekly goal bonus', 'Extra reward when you hit your weekly goal'),
            ('Faster support', 'Your chats skip the regular queue'),
          ])
            _Line(leading: Icon(Icons.check_circle_outline_rounded, size: 20, color: AppColors.success), title: t, sub: s),
        ]),
        const SizedBox(height: 18),
        const GroupLabel('Levels'),
        MenuCard(children: [
          for (final (name, pts, perk, color, pill) in levels)
            _Line(
              leading: Icon(Icons.adjust_rounded, size: 20, color: color),
              title: name,
              subText: '${trn(context, '{n}+ pts', {'n': pts})} · ${tr(context, perk)}',
              trailing: pill,
            ),
        ]),
        const SizedBox(height: 18),
        const GroupLabel('How to earn points'),
        MenuCard(children: [
          for (final (t, v, good) in const [
            ('Complete a delivery', '+1', true),
            ('Deliver during peak hours', '+2', true),
            ('Get a 5-star rating', '+1', true),
            ('Cancel an accepted order', '−5', false),
          ])
            _Line(
              leading: Icon(good ? Icons.add_circle_outline_rounded : Icons.remove_circle_outline_rounded,
                  size: 20, color: good ? AppColors.success : AppColors.danger),
              title: t,
              trailing: Text(v, style: AppText.title.copyWith(color: good ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w800)),
            ),
        ]),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.leading, required this.title, this.sub, this.subText, this.trailing});
  final Widget leading;
  final String title;

  /// Translated subtitle key / already-built subtitle text.
  final String? sub, subText;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = subText ?? (sub == null ? null : tr(context, sub!));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w500)),
            if (s != null) Text(s, style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
  }
}
