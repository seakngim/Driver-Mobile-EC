import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import '../profile/documents_screen.dart';
import 'home_widgets.dart';
import 'notice_detail_screen.dart';

/// D2 · Notifications — All / Orders / Earnings / Account filters, unread
/// dots, "Mark all read" → "All caught up". Tapping a notice marks it read and
/// opens its D2d detail.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bgMuted,
        appBar: const AppTopBar('Notifications', actions: [MarkAllReadAction()]),
        body: LoadingGate(
        id: 'notifications',
        skeleton: const NotificationsSkeleton(),
        child: ListView(
          padding: const EdgeInsets.only(top: 14, bottom: 32),
          children: const [NotificationsList()],
        ),
      ),
      );
}

/// Header action: red "Mark all read", or grey "All caught up" when nothing is unread.
class MarkAllReadAction extends StatelessWidget {
  const MarkAllReadAction({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: DriverStore.instance,
        builder: (context, _) {
          final s = DriverStore.instance;
          final any = s.unreadCount > 0;
          final color = any ? AppColors.textLink : AppColors.textSecondary;
          return TextButton.icon(
            onPressed: any
                ? () {
                    s.markAllRead();
                    showToast(context, 'All notifications marked as read', icon: Icons.done_all_rounded);
                  }
                : null,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
            icon: Icon(Icons.done_all_rounded, size: 18, color: color),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                tr(context, any ? 'Mark all read' : 'All caught up'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          );
        },
      );
}

/// Filter chips + grouped list (TODAY / YESTERDAY). Non-scrolling: embed in a
/// ListView (D2 and the Inbox tab).
class NotificationsList extends StatefulWidget {
  const NotificationsList({super.key, this.onOpen, this.selectedId});

  /// Tablet Inbox: show the notice in the detail pane instead of pushing.
  final ValueChanged<DriverNotice>? onOpen;

  /// Highlighted row in the master list (tablet).
  final String? selectedId;

  @override
  State<NotificationsList> createState() => _NotificationsListState();
}

class _NotificationsListState extends State<NotificationsList> {
  static const _labels = ['All', 'Orders', 'Earnings', 'Account'];
  static const _kinds = [null, NoticeKind.order, NoticeKind.earnings, NoticeKind.account];
  int _filter = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: DriverStore.instance,
        builder: (context, _) {
          final all = DriverStore.instance.notices;
          int unread(NoticeKind? k) => all.where((n) => n.unread && (k == null || n.kind == k)).length;
          final kind = _kinds[_filter];
          final shown = all.where((n) => kind == null || n.kind == kind).toList();
          final today = shown.where((n) => !noticeIsYesterday(n)).toList();
          final yesterday = shown.where(noticeIsYesterday).toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Tablet master pane (narrow): chips wrap onto a 2nd line, never
            // cut at the divider. Phone: one scrollable row with end padding.
            if (widget.onOpen != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var i = 0; i < _labels.length; i++)
                    SizedBox(
                      height: 38,
                      child: _FilterChip(
                        label: _labels[i],
                        count: unread(_kinds[i]),
                        selected: i == _filter,
                        onTap: () => setState(() => _filter = i),
                      ),
                    ),
                ]),
              )
            else
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                // End padding so the last chip clears the edge.
                padding: const EdgeInsets.fromLTRB(16, 0, 32, 0),
                itemCount: _labels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => _FilterChip(
                  label: _labels[i],
                  count: unread(_kinds[i]),
                  selected: i == _filter,
                  onTap: () => setState(() => _filter = i),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: AppColors.borderDefault),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_off_outlined,
                      title: 'No notifications here',
                      body: 'We’ll let you know when something new comes in.',
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (today.isNotEmpty) ...[const OverlineLabel('TODAY'), for (final n in today) _tile(context, n)],
                      if (yesterday.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        const OverlineLabel('YESTERDAY'),
                        for (final n in yesterday) _tile(context, n),
                      ],
                    ]),
            ),
          ]);
        },
      );

  Widget _tile(BuildContext context, DriverNotice n) {
    final tile = NoticeTile(
        notice: n,
        card: true,
        selected: widget.selectedId == n.id,
        onTap: () => widget.onOpen != null ? widget.onOpen!(n) : openNotice(context, n),
        // Licence notice: "Upload now" shortcut (Figma D2).
        action: n.id == 'n3' ? 'Upload now' : null,
        onAction: n.id == 'n3'
            ? () {
                DriverStore.instance.markRead(n.id);
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DocumentsScreen()));
              }
            : null,
      );
    return tile;
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.count, required this.selected, required this.onTap});
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.bgEmphasis : AppColors.bgCanvas,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.bgEmphasis : AppColors.borderDefault)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              T(label, style: AppText.label.copyWith(color: selected ? AppColors.bgCanvas : AppColors.textBody, fontWeight: FontWeight.w700)),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(color: AppColors.actionPrimary, borderRadius: BorderRadius.circular(9)),
                  child: Text(count > 99 ? '99+' : '$count', maxLines: 1, style: AppText.overline.copyWith(color: Colors.white, letterSpacing: 0, height: 1)),
                ),
              ],
            ]),
          ),
        ),
      );
}
