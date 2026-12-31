import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P22 · Performance (last 30 days).
class PerformanceScreen extends StatelessWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = DriverStore.instance;
    return ProfilePage(
      title: 'Performance',
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.borderDefault),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.textPrimary),
              const SizedBox(width: 6),
              T('Last 30 days', style: AppText.label),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        _Metric(
          label: 'Rating',
          value: s.rating.toStringAsFixed(1),
          pill: const Pill.warning('Excellent'),
          progress: s.rating / 5,
          color: AppColors.warning,
          note: trn(context, 'From {n} ratings · Keep above {min} to stay active', {'n': '1,120', 'min': '4.6'}),
        ),
        const SizedBox(height: 12),
        _Metric(
          label: 'Acceptance',
          value: '${s.acceptance}%',
          pill: const Pill.success('On track'),
          progress: s.acceptance / 100,
          color: AppColors.success,
          note: trn(context, 'Target {t}% · Accepted {a} of {b} offers', {'t': 80, 'a': 214, 'b': 223}),
        ),
        const SizedBox(height: 12),
        _Metric(
          label: 'Completion',
          value: '${ProfileState.completion}%',
          pill: const Pill.success('On track'),
          progress: ProfileState.completion / 100,
          color: AppColors.success,
          note: trn(context, 'Target {t}% · {c} of {n} accepted orders cancelled', {'t': 95, 'c': 2, 'n': 214}),
        ),
        const SizedBox(height: 12),
        _Metric(
          label: 'Deliveries',
          value: ProfileState.deliveriesAllTime.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ','),
          pill: const Pill.danger('All time'),
          note: trn(context, 'Since {d} · {n} this month · best day {b}', {'d': Mock.memberSince, 'n': 212, 'b': 'Sat 20 Sep'}),
        ),
        const SizedBox(height: 12),
        const InfoAlert('Acceptance and completion count your last 100 offers. Cancelling for safety reasons doesn’t count against you.'),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.pill, required this.note, this.progress, this.color});
  final String label, value, note;
  final Widget pill;
  final double? progress;
  final Color? color;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(label, style: AppText.body.copyWith(fontSize: 15, fontWeight: FontWeight.w500)),
                Text(value, style: AppText.display.copyWith(fontSize: 30, height: 1.2)),
              ]),
            ),
            Padding(padding: const EdgeInsets.only(top: 22), child: pill),
          ]),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ProgressBar(value: progress!, color: color!),
          ],
          const SizedBox(height: 10),
          Text(note, style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400)),
        ]),
      );
}
