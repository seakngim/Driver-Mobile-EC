import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import '../orders/chat_screen.dart';
import '../shell/driver_shell.dart';
import 'notice_detail_screen.dart';
import 'notifications_screen.dart';

/// Tab 3 · Inbox. Figma has no dedicated Inbox frame (the tab bar links to
/// D2 · Notifications), so this is the D2 list under an "Inbox" header plus a
/// "Messages" section with the chat for the current job.
///
/// Phone (< 720 dp): one list; tapping a notice pushes its detail.
/// Tablet (≥ 720 dp): master/detail — list left (selected row outlined),
/// the notice detail right. Opening marks it read, so the bottom-nav Inbox
/// badge (DriverStore.unreadCount) drops at once.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  String? _selected;

  void _open(DriverNotice n) {
    if (noticeOpensFlow(n)) {
      openNotice(context, n);
      return;
    }
    DriverStore.instance.markRead(n.id);
    setState(() => _selected = n.id);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final split = w >= 720;
    // Master pane: ~48 % of the width, 360–460 dp; detail gets the rest.
    final listW = (w * 0.48).clamp(360.0, 460.0).toDouble();
    return Scaffold(
        backgroundColor: AppColors.bgMuted,
        appBar: AppTopBar('Inbox', onBack: () => DriverShell.backToHome(context), actions: const [MarkAllReadAction()]),
        body: LoadingGate(
        id: 'inbox',
        skeleton: const InboxSkeleton(),
        child: !split
            ? _list(context, null)
            : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(width: listW, child: _list(context, _open)),
                VerticalDivider(width: 1, color: AppColors.borderDefault),
                Expanded(child: _detail()),
              ]),
      ),
    );
  }

  /// Detail pane: the selected notice's screen, or a prompt.
  Widget _detail() => ListenableBuilder(
        listenable: DriverStore.instance,
        builder: (context, _) {
          final n = DriverStore.instance.notices.where((x) => x.id == _selected).firstOrNull;
          if (n == null) {
            // Centred in the visible part of the pane (above the floating nav).
            return const Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + 96),
                child: EmptyState(icon: Icons.mark_email_read_outlined, title: 'Select a notification', body: 'Its details show up here.'),
              ),
            );
          }
          // Each notice's own detail screen, embedded (no back arrow here).
          // Back / "Got it" clear the selection instead of popping the tab.
          return KeyedSubtree(
            key: ValueKey(n.id),
            // +96 dp bottom inset: the pane's SafeArea-wrapped CTA and lists
            // clear the floating tab bar (the shell uses extendBody).
            child: DetailPane(
              onClose: () => setState(() => _selected = null),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: MediaQuery.paddingOf(context).copyWith(bottom: MediaQuery.paddingOf(context).bottom + 96),
                ),
                child: noticeScreen(n),
              ),
            ),
          );
        },
      );

  Widget _list(BuildContext context, ValueChanged<DriverNotice>? onOpen) =>
        // ~96 dp + floating tab bar + safe area, so the last row clears the nav.
        ListView(padding: EdgeInsets.only(top: 16, bottom: 120 + MediaQuery.paddingOf(context).bottom), children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionHead('Messages')),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListenableBuilder(
              listenable: DriverStore.instance,
              builder: (context, _) {
                final job = DriverStore.instance.current;
                if (job == null) {
                  return AppCard(
                    radius: 18,
                    child: Row(children: [
                      IconTile(Icons.forum_outlined, fg: AppColors.textSecondary, bg: AppColors.bgMuted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          T('No active chats', style: AppText.title),
                          T('Chats with customers appear here while you have an active order.', style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13)),
                        ]),
                      ),
                    ]),
                  );
                }
                return AppCard(
                  radius: 18,
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(jobId: job.id))),
                  child: Row(children: [
                    InitialsAvatar(job.customerInitials, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(job.customer, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          Text(job.id, style: mono(12, color: AppColors.textSecondary)),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          job.customerNote.isNotEmpty ? tr(context, job.customerNote) : trn(context, 'Chat about your delivery to {place}', {'place': job.dropoff}),
                          style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                  ]),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SectionHead('Notifications')),
          const SizedBox(height: 12),
          NotificationsList(onOpen: onOpen, selectedId: onOpen == null ? null : _selected),
        ]);
}
