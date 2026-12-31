import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';
import 'renew_document_screen.dart';

/// P10 · Document detail — one data-driven screen for every document
/// (National ID card, Vehicle registration, Vehicle insurance, Background
/// check, Driving licence).
class DocumentDetailScreen extends StatelessWidget {
  const DocumentDetailScreen({super.key, required this.name});

  /// English document name (DriverDocument.name).
  final String name;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ProfileState.instance,
      builder: (context, _) {
        final p = ProfileState.instance;
        final d = p.doc(name);
        final info = ProfileState.details[name] ??
            const DocDetail(caption: 'Tap to view full size', verifiedOn: '02 Mar 2025', fields: []);
        final inReview = d.status == DocStatus.inReview;
        return ProfilePage(
          title: name,
          bottom: Column(mainAxisSize: MainAxisSize.min, children: [
            AppButton(
              label: inReview ? 'Replacement in review' : 'Replace document',
              type: ButtonType.ghost,
              onPressed: inReview
                  ? null
                  : () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(builder: (_) => RenewDocumentScreen(name: name)),
                      ),
            ),
            const SizedBox(height: 10),
            T('Replacing sends the new photo for review. Your current document stays active until it’s approved.',
                textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.textDisabled)),
          ]),
          children: [
            _Preview(icon: d.icon, caption: info.caption),
            const SizedBox(height: 12),
            _StatusBanner(doc: d, verifiedOn: info.verifiedOn),
            const SizedBox(height: 12),
            MenuCard(children: [
              KvRow(info.numberLabel, p.numberOf(d)),
              for (final f in info.fields) KvRow(f.label, f.value, translateValue: f.translateValue),
              KvRow(info.expiryLabel, d.expires),
            ]),
          ],
        );
      },
    );
  }
}

/// Mock scan of the document (Figma grey card with lines).
class _Preview extends StatelessWidget {
  const _Preview({required this.icon, required this.caption});
  final IconData icon;
  final String caption;

  @override
  Widget build(BuildContext context) => AppCard(
        radius: 18,
        onTap: () => showToast(context, 'Coming soon', icon: Icons.schedule_rounded),
        child: Column(children: [
          AspectRatio(
            aspectRatio: 1.6,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 44),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Container(
                  width: 52,
                  height: 64,
                  decoration: BoxDecoration(color: AppColors.bgCanvas, borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 22, color: AppColors.textSecondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final w in const [1.0, 0.75, 0.9, 0.55]) ...[
                      FractionallySizedBox(
                        widthFactor: w,
                        child: Container(height: 7, decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(4))),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          T(caption, textAlign: TextAlign.center, style: AppText.caption),
        ]),
      );
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.doc, required this.verifiedOn});
  final DriverDocument doc;
  final String verifiedOn;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon, String title, String sub) = switch (doc.status) {
      DocStatus.verified => (
          AppColors.success,
          AppColors.successBg,
          Icons.check_rounded,
          'Approved',
          trn(context, 'Verified {d} by Red Ant verification', {'d': verifiedOn}),
        ),
      DocStatus.inReview => (
          AppColors.info,
          AppColors.infoBg,
          Icons.schedule_rounded,
          'In review',
          tr(context, 'Renewal submitted today · usually checked within 24 hours'),
        ),
      DocStatus.expiring => (
          AppColors.warning,
          AppColors.warningBg,
          Icons.error_outline_rounded,
          'Expiring soon',
          trn(context, 'Expires {d} · upload the renewal to keep driving', {'d': doc.expires}),
        ),
      DocStatus.expired => (
          AppColors.danger,
          AppColors.dangerBg,
          Icons.error_outline_rounded,
          'Expired',
          trn(context, 'Expired {d} · upload the renewal to keep driving', {'d': doc.expires}),
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(icon, size: 22, color: fg),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
            Text(sub, style: AppText.caption.copyWith(color: fg.withValues(alpha: 0.85))),
          ]),
        ),
      ]),
    );
  }
}
