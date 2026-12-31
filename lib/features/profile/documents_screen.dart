import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import 'document_detail_screen.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';
import 'renew_document_screen.dart';

/// P3 · Documents (and P9 once the licence renewal is in review).
class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ProfileState.instance,
      builder: (context, _) {
        final p = ProfileState.instance;
        final attention = p.documents.where((d) => d.status != DocStatus.verified).toList();
        final approved = p.documents.where((d) => d.status == DocStatus.verified).toList();
        return ProfilePage(
          title: 'Documents',
          // Tablet: needs-attention left | approved list + note right.
          side: [
            if (approved.isNotEmpty)
              MenuCard(radius: 16, children: [for (final d in approved) _DocRow(doc: d)]),
            const SizedBox(height: 16),
            T('Documents are encrypted and only visible to Red Ant’s verification team.',
                textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.textSecondary)),
          ],
          children: [
            _Summary(approved: p.approvedCount, expiring: p.expiringCount, review: p.inReviewCount),
            for (final d in attention) ...[
              const SizedBox(height: 12),
              d.status == DocStatus.inReview ? _InReviewCard(doc: d) : _ExpiringCard(doc: d),
            ],
          ],
        );
      },
    );
  }
}

void _open(BuildContext context, DriverDocument d) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => DocumentDetailScreen(name: d.name)),
    );

void _renew(BuildContext context, DriverDocument d) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => RenewDocumentScreen(name: d.name)),
    );

/// Status pill for a document (APPROVED / 30 DAYS / IN REVIEW / EXPIRED).
Widget docStatusPill(DocStatus s) => switch (s) {
      DocStatus.verified => const Pill.success('Approved', uppercase: true),
      DocStatus.expiring => const Pill.warning('30 days', uppercase: true),
      DocStatus.inReview => const Pill.info('In review', uppercase: true),
      DocStatus.expired => const Pill.danger('Expired', uppercase: true),
    };

/// Row subtitle per document.
String docSubtitle(BuildContext context, DriverDocument d) => switch (d.status) {
      DocStatus.inReview => trn(context, 'Renewal submitted today · until {d}', {'d': d.expires}),
      DocStatus.expiring => d.name == 'Driving licence'
          ? trn(context, 'Category A1 · expires {d}', {'d': d.expires})
          : trn(context, 'Expires {d}', {'d': d.expires}),
      DocStatus.expired => trn(context, 'Expired {d}', {'d': d.expires}),
      DocStatus.verified => trn(context, 'Valid until {d}', {'d': d.expires}),
    };

class _Summary extends StatelessWidget {
  const _Summary({required this.approved, required this.expiring, required this.review});
  final int approved, expiring, review;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      trn(context, '{n} approved', {'n': approved}),
      if (expiring > 0) trn(context, '{n} expiring in 30 days', {'n': expiring}),
      if (review > 0) trn(context, '{n} renewal in review', {'n': review}),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: AppColors.bgInverse, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: AppColors.bgInverseRaised, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.verified_user_outlined, size: 20, color: AppColors.green400),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T('Account in good standing', style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 2),
            Text(parts.join(' · '), style: AppText.label.copyWith(color: AppColors.slate400, fontWeight: FontWeight.w500)),
          ]),
        ),
      ]),
    );
  }
}

class _ExpiringCard extends StatelessWidget {
  const _ExpiringCard({required this.doc});
  final DriverDocument doc;

  @override
  Widget build(BuildContext context) {
    final expired = doc.status == DocStatus.expired;
    final tone = expired ? AppColors.danger : AppColors.warning;
    return AppCard(
      borderColor: expired ? AppColors.danger : const Color(0xFFF59E0B),
      borderWidth: 1.5,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () => _open(context, doc),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconTile(doc.icon, fg: tone, bg: expired ? AppColors.dangerBg : AppColors.warningBg, size: 42, iconSize: 20, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(doc.name, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
              Text(docSubtitle(context, doc), style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400)),
            ]),
          ),
          const SizedBox(width: 8),
          docStatusPill(doc.status),
        ]),
        const SizedBox(height: 10),
        AppButton(
          label: doc.name == 'Driving licence' ? 'Upload renewed licence' : 'Upload renewed document',
          icon: Icons.upload_rounded,
          size: ButtonSize.medium,
          onPressed: () => _renew(context, doc),
        ),
        const SizedBox(height: 10),
        T('If it expires, you’ll be paused from new orders until the renewal is approved.',
            style: AppText.caption.copyWith(fontWeight: FontWeight.w400, height: AppText.khmer ? 1.6 : 1.4)),
      ]),
    );
  }
}

class _InReviewCard extends StatelessWidget {
  const _InReviewCard({required this.doc});
  final DriverDocument doc;

  @override
  Widget build(BuildContext context) => AppCard(
        borderColor: AppColors.info,
        borderWidth: 1.5,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: () => _open(context, doc),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(doc.icon, fg: AppColors.info, bg: AppColors.infoBg, size: 42, iconSize: 20, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(doc.name, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(docSubtitle(context, doc), style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w400)),
              ]),
            ),
            const SizedBox(width: 8),
            docStatusPill(doc.status),
          ]),
          const SizedBox(height: 10),
          InfoAlert(
              doc.name == 'Driving licence'
                  ? 'We’re checking your new licence — usually within 24 hours. You can keep taking orders.'
                  : 'We’re checking your new document — usually within 24 hours. You can keep taking orders.',
              icon: Icons.schedule_rounded),
        ]),
      );
}

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc});
  final DriverDocument doc;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.bgCanvas,
        child: InkWell(
          onTap: () => _open(context, doc),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
            child: Row(children: [
              IconTile(doc.icon, fg: AppColors.textBody, bg: AppColors.bgMuted, size: 40, iconSize: 19, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(doc.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(docSubtitle(context, doc), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                ]),
              ),
              const SizedBox(width: 8),
              docStatusPill(doc.status),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textDisabled),
            ]),
          ),
        ),
      );
}
