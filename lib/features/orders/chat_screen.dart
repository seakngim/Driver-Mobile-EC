import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'orders_state.dart';
import 'orders_widgets.dart';

/// C1 · Order — Chat with customer (quick replies, messages, send).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.jobId});
  final String jobId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  static const _quick = ['I’ve arrived', 'I’m at the gate', 'Running 5 min late', 'Can’t find the address'];

  @override
  void initState() {
    super.initState();
    OrdersState.instance.addListener(_toBottom);
  }

  @override
  void dispose() {
    OrdersState.instance.removeListener(_toBottom);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  });

  void _send(DeliveryJob j, String text, {bool translate = false}) {
    if (text.trim().isEmpty) return;
    OrdersState.instance.send(j, text.trim(), translate: translate);
    if (!translate) _input.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final j = DriverStore.instance.job(widget.jobId);
    if (j == null) {
      return const Scaffold(
        appBar: AppTopBar('Chat'),
        body: Center(
          child: EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'This order is no longer available'),
        ),
      );
    }
    final status = switch (j.status) {
      JobStatus.toStore || JobStatus.atStore => tr(context, 'Picking up order'),
      JobStatus.arrived => tr(context, 'Arrived at drop-off'),
      JobStatus.delivered => tr(context, 'Delivered'),
      _ => trn(context, 'Delivering · arrive by {t}', {'t': arriveBy(remainingMin(j))}),
    };
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      // The composer lifts itself above the keyboard (viewInsets padding).
      resizeToAvoidBottomInset: false,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(122),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: tr(context, 'Back'),
                          onPressed: () => Navigator.maybePop(context),
                          icon: Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary),
                        ),
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.infoBg, shape: BoxShape.circle),
                          child: Text(
                            j.customerInitials,
                            style: AppText.label.copyWith(color: AppColors.info, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(j.customer, style: AppText.title),
                              Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      trn(context, 'Customer · Order {id}', {'id': j.id}),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        RoundAction(icon: Icons.call_outlined, green: true, tooltip: 'Call', onTap: () => callCustomer(context, j)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.label.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (j.cash) Text(trn(context, 'Collect {v}', {'v': money(j.cashToCollect)}), style: AppText.label.copyWith(color: AppColors.warning)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: OrdersState.instance,
        builder: (context, _) {
          final msgs = OrdersState.instance.chat(j);
          final lastMine = msgs.lastIndexWhere((m) => m.mine);
          return ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 13, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Flexible(child: T('Private chat · phone numbers stay hidden', style: AppText.caption.copyWith(fontSize: 11))),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < msgs.length; i++) _Bubble(msg: msgs[i], showRead: i == lastMine),
            ],
          );
        },
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          border: Border(top: BorderSide(color: AppColors.borderDefault)),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _quick.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => Material(
                      color: AppColors.bgCanvas,
                      shape: StadiumBorder(side: BorderSide(color: AppColors.borderStrong)),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => _send(j, _quick[i], translate: true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          child: T(_quick[i], style: AppText.label.copyWith(fontWeight: FontWeight.w500)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (v) => _send(j, v),
                          onChanged: (_) => setState(() {}),
                          style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            hintText: tr(context, 'Type a message…'),
                            filled: true,
                            fillColor: AppColors.bgMuted,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: AppColors.borderStrong),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: _input.text.trim().isEmpty ? AppColors.actionDisabled : AppColors.actionPrimary,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _send(j, _input.text),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Tooltip(
                              message: tr(context, 'Send'),
                              child: const Icon(Icons.send_rounded, size: 20, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg, required this.showRead});
  final ChatMsg msg;
  final bool showRead;

  @override
  Widget build(BuildContext context) {
    final mine = msg.mine;
    final text = msg.translate ? trn(context, msg.text, msg.args) : msg.text;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: mine ? AppColors.actionPrimary : AppColors.bgCanvas,
                border: mine ? null : Border.all(color: AppColors.borderDefault),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 6),
                  bottomRight: Radius.circular(mine ? 6 : 18),
                ),
              ),
              child: Text(text, style: AppText.bodyLarge.copyWith(color: mine ? Colors.white : AppColors.textPrimary, height: 1.35)),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(msg.time, style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w400)),
              if (mine && showRead) ...[
                const SizedBox(width: 4),
                Icon(msg.read ? Icons.done_all_rounded : Icons.check_rounded, size: 12, color: msg.read ? AppColors.info : AppColors.textSecondary),
                const SizedBox(width: 2),
                T(msg.read ? 'Read' : 'Sent', style: AppText.caption.copyWith(fontSize: 11, color: msg.read ? AppColors.info : AppColors.textSecondary)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
