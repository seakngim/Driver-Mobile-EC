import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../profile/help_center_screens.dart';

/// Small building blocks shared by the Home screens.

/// Rounded progress bar (shift progress, break allowance, streak).
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({super.key, required this.value, required this.color, required this.track, this.height = 8});
  final double value;
  final Color color, track;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: Container(
          height: height,
          color: track,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height / 2))),
          ),
        ),
      );
}

/// Title + caption + switch (B1 toggles, drawer dark mode).
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, this.sub, required this.value, required this.onChanged});
  final String title;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(title, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                if (sub != null) T(sub!, style: AppText.caption),
              ]),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppColors.success,
              activeThumbColor: Colors.white,
            ),
          ]),
        ),
      );
}

class InfoRow {
  const InfoRow(this.label, this.value, {this.color, this.translateValue = false});
  final String label, value;
  final Color? color;
  final bool translateValue;
}

/// Bordered key/value table (S1, S2 earnings, D2d details).
class InfoTable extends StatelessWidget {
  const InfoTable({super.key, required this.rows});
  final List<InfoRow> rows;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderDefault),
        ),
        child: Column(children: [
          for (final (i, r) in rows.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.borderDefault))),
              child: Row(children: [
                Expanded(child: T(r.label, style: AppText.body.copyWith(color: AppColors.textSecondary, fontSize: 15))),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(
                    r.translateValue ? tr(context, r.value) : r.value,
                    textAlign: TextAlign.end,
                    style: AppText.bodyStrong.copyWith(color: r.color ?? AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

enum NoteTone { warning, danger, info }

/// Tinted callout with an icon (cash to settle, licence warning).
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.icon, required this.text, this.tone = NoteTone.warning});
  final IconData icon;
  final String text; // already translated
  final NoteTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      NoteTone.warning => (AppColors.warningBg, AppColors.warning),
      NoteTone.danger => (AppColors.dangerBg, AppColors.danger),
      NoteTone.info => (AppColors.infoBg, AppColors.info),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppText.body.copyWith(color: AppColors.textPrimary))),
      ]),
    );
  }
}

/// Outlined selectable pill (S1 reasons).
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.actionPrimarySubtle : AppColors.bgCanvas,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.actionPrimary : AppColors.borderDefault, width: selected ? 1.5 : 1)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: T(label, style: AppText.label.copyWith(color: selected ? AppColors.actionPrimary : AppColors.textPrimary, fontWeight: FontWeight.w500)),
          ),
        ),
      );
}

/// Grey uppercase section label (EARNINGS, HOW TO RENEW, TODAY …).
class OverlineLabel extends StatelessWidget {
  const OverlineLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: T(text, style: AppText.overline.copyWith(color: AppColors.textSecondary)),
      );
}

// ── Notices ────────────────────────────────────────────────────────
/// Icon tile colours per notice kind (D1 preview, D2 list).
(Color, Color) noticeColors(NoticeKind k) => switch (k) {
      NoticeKind.earnings => (AppColors.success, AppColors.successBg),
      NoticeKind.account => (AppColors.warning, AppColors.warningBg),
      NoticeKind.order => (AppColors.info, AppColors.infoBg),
    };

String noticeKindLabel(NoticeKind k) => switch (k) {
      NoticeKind.order => 'ORDERS',
      NoticeKind.earnings => 'EARNINGS',
      NoticeKind.account => 'ACCOUNT',
    };

/// Mock notices from the last day are labelled "1d".
bool noticeIsYesterday(DriverNotice n) => n.time.endsWith('d');

/// One notification row. [card] = D2 list style (own card), else the
/// divided rows inside the D1 preview card.
class NoticeTile extends StatelessWidget {
  const NoticeTile({super.key, required this.notice, required this.onTap, this.card = false, this.divider = false, this.selected = false, this.action, this.onAction});
  final DriverNotice notice;
  final VoidCallback onTap;
  final bool card, divider;

  /// Tablet Inbox master list: the open notice — terracotta 1.5 px card border.
  final bool selected;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final n = notice;
    final (fg, bg) = noticeColors(n.kind);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(crossAxisAlignment: card ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
        IconTile(n.icon, fg: fg, bg: bg, size: 38, iconSize: 18, radius: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, n.title), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(tr(context, n.body), style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (action != null) ...[
              const SizedBox(height: 8),
              Material(
                color: AppColors.actionPrimarySubtle,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: T(action!, style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        // No unread dot (Inbox cards or the Home list). Unread state lives in
        // DriverStore and shows via the "3 new" pill, the Inbox badge, the
        // card surface (Inbox) and the "Unread" semantics label.
        Text(tr(context, n.time), maxLines: 1, style: AppText.caption.copyWith(fontSize: 11, color: AppColors.textDisabled)),
      ]),
    );
    if (card) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: EdgeInsets.zero,
          color: n.unread ? AppColors.bgCanvas : AppColors.bgSubtle,
          // Border drawn by the card itself (same radius, no offset / clip).
          borderColor: selected ? AppColors.actionPrimary : null,
          borderWidth: selected ? 1.5 : 1,
          onTap: onTap,
          child: Semantics(label: n.unread ? tr(context, 'Unread') : null, child: content),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(border: divider ? Border(top: BorderSide(color: AppColors.borderDefault)) : null),
        child: Semantics(label: n.unread ? tr(context, 'Unread') : null, child: content),
      ),
    );
  }
}

// ── Support (quick action + drawer) ───────────────────────────────
Future<void> showSupportSheet(BuildContext context) => showCardSheet<void>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(
          'Driver support',
          subtitle: 'Available 24/7 · average wait under 2 min',
          icon: Icons.headset_mic_outlined,
          iconFg: AppColors.violet,
          iconBg: AppColors.violetBg,
          inline: true,
        ),
        const SizedBox(height: 18),
        AppButton(
          label: 'Call support',
          icon: Icons.call_outlined,
          onPressed: () {
            Navigator.pop(ctx);
            openSupportCall(context);
          },
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Chat with support',
          type: ButtonType.ghost,
          icon: Icons.chat_bubble_outline_rounded,
          onPressed: () {
            Navigator.pop(ctx);
            openSupportChat(context);
          },
        ),
      ]),
    );
