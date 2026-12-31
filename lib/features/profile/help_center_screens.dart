import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import 'help_data.dart';
import 'profile_widgets.dart';

Route<R> _route<R>(Widget w) => MaterialPageRoute<R>(builder: (_) => w);

/// Open the help center from anywhere (Profile, menu drawer).
void openHelpCenter(BuildContext context) => Navigator.push(context, _route(const HelpCenterScreen()));

/// H2 · Chat with driver support.
void openSupportChat(BuildContext context, {String? topic}) => Navigator.push(context, _route(SupportChatScreen(topic: topic)));

/// H5 · Calling the driver hotline.
void openSupportCall(BuildContext context) => Navigator.push(context, _route(const SupportCallScreen()));

// ── H1 · Help center ─────────────────────────────────────────────

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final _q = TextEditingController();
  int _open = 0; // first top question is expanded, as in Figma

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    return ProfilePage(
      title: 'Help center',
      // Tablet: search + topics left | top questions + contact right.
      // Phone: same order as before (topics, questions, contact).
      side: q.isNotEmpty
          ? null
          : [
              const GroupLabel('Top questions'),
              MenuCard(radius: 16, children: [
                for (final (i, item) in topQuestions.indexed)
                  _Accordion(
                    question: item.$1,
                    answer: item.$2,
                    open: _open == i,
                    onTap: () => setState(() => _open = _open == i ? -1 : i),
                  ),
              ]),
              const SizedBox(height: 18),
              const _StillNeedHelp(),
            ],
      children: [
        HelpSearchField(controller: _q, hint: 'Search help articles', onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        if (q.isNotEmpty)
          _SearchResults(query: q)
        else ...[
          const GroupLabel('Popular topics'),
          LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final t in helpTopics) SizedBox(width: w, child: _TopicTile(topic: t)),
            ]);
          }),
        ],
      ],
    );
  }
}

class HelpSearchField extends StatelessWidget {
  const HelpSearchField({super.key, required this.controller, required this.hint, required this.onChanged, this.args});
  final TextEditingController controller;
  final String hint;
  final Map<String, Object>? args;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.borderDefault));
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppText.body.copyWith(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: args == null ? tr(context, hint) : trn(context, hint, args!),
        hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
        prefixIcon: Icon(Icons.search_rounded, color: AppColors.textSecondary),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: tr(context, 'Clear'),
                icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        filled: true,
        fillColor: AppColors.bgCanvas,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: AppColors.actionPrimary, width: 1.5)),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    final hits = <(HelpTopic, int)>[
      for (final t in helpTopics)
        for (final (i, a) in t.articles.indexed)
          if (tr(context, a.$1).toLowerCase().contains(query) || tr(context, a.$2).toLowerCase().contains(query) || a.$1.toLowerCase().contains(query)) (t, i),
    ];
    if (hits.isEmpty) {
      return Column(children: [
        const EmptyState(icon: Icons.search_off_rounded, title: 'No articles found', body: 'Try other words, or chat with driver support.'),
        const SizedBox(height: 8),
        const _StillNeedHelp(),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GroupLabel(trn(context, '{n} results', {'n': hits.length})),
      MenuCard(radius: 16, children: [
        for (final (t, i) in hits) _ArticleRow(topic: t, index: i, showTopic: true),
      ]),
    ]);
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.topic});
  final HelpTopic topic;

  @override
  Widget build(BuildContext context) => AppCard(
        radius: 16,
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.push(context, _route(HelpTopicScreen(topic: topic))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconTile(topic.icon, fg: topic.fg, bg: topic.bg, size: 36, iconSize: 18, radius: 10),
          const SizedBox(height: 12),
          T(topic.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 15)),
          const SizedBox(height: 2),
          Text(trn(context, '{n} articles', {'n': topic.articles.length}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
        ]),
      );
}

class _Accordion extends StatelessWidget {
  const _Accordion({required this.question, required this.answer, required this.open, required this.onTap});
  final String question, answer;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: T(question, style: AppText.bodyStrong.copyWith(fontSize: 15))),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(Icons.chevron_right_rounded, size: 20, color: open ? AppColors.actionPrimary : AppColors.textSecondary),
                ),
              ]),
              if (open) ...[
                const SizedBox(height: 8),
                T(answer, style: AppText.body.copyWith(color: AppColors.textSecondary, height: AppText.khmer ? 1.65 : 1.45)),
              ],
            ]),
          ),
        ),
      );
}

class _StillNeedHelp extends StatelessWidget {
  const _StillNeedHelp();

  @override
  Widget build(BuildContext context) => AppCard(
        radius: 16,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          T('Still need help?', style: AppText.title.copyWith(fontSize: 17)),
          const SizedBox(height: 4),
          T('Our driver support team is available 24/7 in Khmer and English.',
              style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.4)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: AppButton(label: 'Chat with us', size: ButtonSize.medium, icon: Icons.chat_bubble_outline_rounded, onPressed: () => openSupportChat(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: 'Call 1-2-3-4',
                size: ButtonSize.medium,
                type: ButtonType.ghost,
                icon: Icons.call_outlined,
                onPressed: () => openSupportCall(context),
              ),
            ),
          ]),
        ]),
      );
}

// ── H3 · Topic (common questions) · H4 · All articles ────────────

class HelpTopicScreen extends StatefulWidget {
  const HelpTopicScreen({super.key, required this.topic, this.all = false});
  final HelpTopic topic;

  /// H4: every article + search; H3: the common questions + "See all".
  final bool all;

  @override
  State<HelpTopicScreen> createState() => _HelpTopicScreenState();
}

class _HelpTopicScreenState extends State<HelpTopicScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    final n = t.articles.length;
    final q = _q.text.trim().toLowerCase();
    final showAll = widget.all || t.common >= n;
    final idx = [
      for (final (i, a) in t.articles.indexed)
        if (!showAll && i >= t.common)
          null
        else if (q.isEmpty || tr(context, a.$1).toLowerCase().contains(q) || a.$1.toLowerCase().contains(q))
          i,
    ].whereType<int>().toList();
    return ProfilePage(
      title: t.title,
      children: [
        AppCard(
          radius: 18,
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            IconTile(t.icon, fg: t.fg, bg: t.bg, size: 52, iconSize: 26, radius: 14),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(t.title, style: AppText.h3.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(trn(context, '{n} articles · updated Sep 2026', {'n': n}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        if (widget.all) ...[
          HelpSearchField(controller: _q, hint: 'Search in {topic}', args: {'topic': tr(context, t.title)}, onChanged: (_) => setState(() {})),
          const SizedBox(height: 14),
          GroupLabel(trn(context, 'All {n} articles', {'n': n})),
        ] else
          const GroupLabel('Common questions'),
        if (idx.isEmpty)
          const EmptyState(icon: Icons.search_off_rounded, title: 'No articles found', body: 'Try other words, or chat with driver support.')
        else
          MenuCard(radius: 16, children: [for (final i in idx) _ArticleRow(topic: t, index: i)]),
        if (!showAll) ...[
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: () => Navigator.push(context, _route(HelpTopicScreen(topic: t, all: true))),
              child: Text(trn(context, 'See all {n} articles', {'n': n}),
                  style: AppText.label.copyWith(color: AppColors.actionPrimary, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _DidntFind(topic: t.title),
      ],
    );
  }
}

class _ArticleRow extends StatelessWidget {
  const _ArticleRow({required this.topic, required this.index, this.showTopic = false});
  final HelpTopic topic;
  final int index;
  final bool showTopic;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => Navigator.push(context, _route(HelpArticleScreen(topic: topic, index: index))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(topic.articles[index].$1, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                if (showTopic) T(topic.title, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
              ]),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textSecondary),
          ]),
        ),
      );
}

class _DidntFind extends StatelessWidget {
  const _DidntFind({this.topic});
  final String? topic;

  @override
  Widget build(BuildContext context) => MenuCard(radius: 16, children: [
        MenuRow(
          icon: Icons.headset_mic_outlined,
          label: 'Didn’t find your answer?',
          sub: 'Chat with driver support · 24/7',
          fg: AppColors.actionPrimary,
          bg: AppColors.actionPrimarySubtle,
          onTap: () => openSupportChat(context, topic: topic),
        ),
      ]);
}

// ── Article (no Figma frame — same card style as the legal pages) ─

class HelpArticleScreen extends StatefulWidget {
  const HelpArticleScreen({super.key, required this.topic, required this.index});
  final HelpTopic topic;
  final int index;

  @override
  State<HelpArticleScreen> createState() => _HelpArticleScreenState();
}

class _HelpArticleScreenState extends State<HelpArticleScreen> {
  bool? _helpful;

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    final (q, a) = t.articles[widget.index];
    final related = [for (var i = 0; i < t.articles.length; i++) if (i != widget.index) i].take(3).toList();
    return ProfilePage(
      title: t.title,
      skeleton: const ArticleSkeleton(),
      children: [
        Row(children: [
          IconTile(t.icon, fg: t.fg, bg: t.bg, size: 28, iconSize: 15, radius: 8),
          const SizedBox(width: 8),
          Expanded(child: Text(trn(context, '{topic} · updated Sep 2026', {'topic': tr(context, t.title)}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400))),
        ]),
        const SizedBox(height: 12),
        T(q, style: AppText.h2.copyWith(fontSize: 22, height: AppText.khmer ? 1.5 : 1.25)),
        const SizedBox(height: 12),
        AppCard(
          radius: 16,
          padding: const EdgeInsets.all(16),
          child: T(a, style: AppText.body.copyWith(color: AppColors.textBody, fontSize: 15, height: AppText.khmer ? 1.7 : 1.5)),
        ),
        const SizedBox(height: 16),
        // Was this helpful?
        AppCard(
          radius: 16,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: _helpful != null
              ? Row(children: [
                  Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(child: T('Thanks for your feedback', style: AppText.bodyStrong.copyWith(fontSize: 14))),
                ])
              : Row(children: [
                  Expanded(child: T('Was this helpful?', style: AppText.bodyStrong.copyWith(fontSize: 14))),
                  for (final yes in [true, false]) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _helpful = yes);
                        if (!yes) showToast(context, 'Sorry about that — chat with us and we’ll help', icon: Icons.chat_bubble_outline_rounded);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: BorderSide(color: AppColors.borderDefault),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 36),
                      ),
                      icon: Icon(yes ? Icons.thumb_up_alt_outlined : Icons.thumb_down_alt_outlined, size: 16),
                      label: T(yes ? 'Yes' : 'No', style: AppText.label),
                    ),
                  ],
                ]),
        ),
        if (related.isNotEmpty) ...[
          const SizedBox(height: 18),
          const GroupLabel('Related articles'),
          MenuCard(radius: 16, children: [for (final i in related) _ArticleRow(topic: t, index: i)]),
        ],
        const SizedBox(height: 12),
        _DidntFind(topic: t.title),
      ],
    );
  }
}

// ── H2 · Chat with driver support ────────────────────────────────

class _Msg {
  _Msg(this.text, {required this.me, required this.time, this.translate = false, this.args});
  final String text, time;
  final bool me, translate;

  /// Placeholders for [text] ("{name}" → the signed-in driver).
  final Map<String, Object>? args;
  bool read = false;
}

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, this.topic});

  /// Help topic the driver came from (pre-selects nothing, just context).
  final String? topic;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _typing = false;
  final List<Timer> _timers = [];

  late final _msgs = <_Msg>[
    _Msg('Hi {name}, this is Vanna from Red Ant driver support. How can I help today?', me: false, time: '09:52', translate: true, args: {'name': Mock.firstName}),
    _Msg('Hi Vanna, my licence expires on 23 Oct. Can I keep driving while the new one is checked?', me: true, time: '09:53', translate: true)..read = true,
    _Msg('Yes — upload the renewed licence before 23 Oct and you can keep driving while we review it. Reviews usually take under 24 hours.',
        me: false, time: '09:54', translate: true),
    _Msg('Great, thank you!', me: true, time: '09:54', translate: true)..read = true,
  ];

  static const _quick = ['Payout question', 'Order problem', 'Upload documents', 'Talk to a person'];
  static const _replies = {
    'Payout question': 'Sure — which payout is it about? You can also open it in Earnings › Payout history and tap Contact support.',
    'Order problem': 'I’m sorry about that. Tell me the order number and what happened, and I’ll check it now.',
    'Upload documents': 'You can upload documents in Profile › Documents. Send a photo here too if the upload doesn’t work.',
    'Talk to a person': 'You’re chatting with a person. If you prefer a call, dial 1234 — it’s free.',
  };

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _now() {
    final t = DateTime.now();
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  void _send(String text, {bool quick = false}) {
    final s = text.trim();
    if (s.isEmpty) return;
    setState(() {
      _msgs.add(_Msg(s, me: true, time: _now(), translate: quick));
      _input.clear();
    });
    _toBottom();
    // Mock agent: reads after 1 s, types, replies after 2.5 s.
    _timers.add(Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {
        for (final m in _msgs) {
          if (m.me) m.read = true;
        }
        _typing = true;
      });
      _toBottom();
    }));
    _timers.add(Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      final reply = _replies[s];
      setState(() {
        _typing = false;
        _msgs.add(reply != null
            ? _Msg(reply, me: false, time: _now(), translate: true)
            : _Msg('Thanks, {name}. I’m checking this for you now — I’ll reply in a moment.',
                me: false, time: _now(), translate: true, args: {'name': Mock.firstName}));
      });
      _toBottom();
    }));
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      });

  @override
  Widget build(BuildContext context) {
    final job = DriverStore.instance.current;
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: AppBar(
        backgroundColor: AppColors.bgCanvas,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: 4,
        leading: IconButton(
          tooltip: tr(context, 'Back'),
          icon: Icon(Icons.chevron_left_rounded, size: 28, color: AppColors.textPrimary),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
            child: Text('RA', style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              T('Red Ant Support', style: AppText.title.copyWith(fontSize: 16)),
              Row(children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Flexible(
                  child: T('Online · replies in about 2 min',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                ),
              ]),
            ]),
          ),
        ]),
        actions: [
          IconButton(
            tooltip: tr(context, 'Call support'),
            icon: Icon(Icons.call_outlined, color: AppColors.textPrimary),
            onPressed: () => openSupportCall(context),
          ),
          const SizedBox(width: 6),
        ],
        shape: Border(bottom: BorderSide(color: AppColors.borderDefault)),
      ),
      body: Column(children: [
        // Where the chat was opened from (Terms, a payout, an order…).
        if (widget.topic != null)
          Container(
            width: double.infinity,
            color: AppColors.bgSubtle,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Icon(Icons.topic_outlined, size: 15, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  trn(context, 'About: {topic}', {'topic': tr(context, widget.topic!)}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: AppColors.textBody),
                ),
              ),
            ]),
          ),
        if (job != null)
          Container(
            width: double.infinity,
            color: AppColors.infoBg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              [
                trn(context, 'Current order {id}', {'id': job.id}),
                if (job.cash) trn(context, 'Collect {amount}', {'amount': money(job.cashToCollect)}),
              ].join(' · '),
              style: AppText.caption.copyWith(color: AppColors.infoText, fontWeight: FontWeight.w600),
            ),
          ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.bgCanvas, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.borderDefault)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.verified_user_outlined, size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        trn(context, 'Driver support · {name} · {id}', {'name': Mock.driverName, 'id': Mock.driverId}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              for (final m in _msgs) _Bubble(m),
              if (_typing)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: AppColors.bgCanvas, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.borderDefault)),
                    child: T('Vanna is typing…', style: AppText.caption.copyWith(fontStyle: FontStyle.italic)),
                  ),
                ),
            ],
          ),
        ),
        Container(
          color: AppColors.bgCanvas,
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  children: [
                    for (final q in _quick)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: T(q, style: AppText.label.copyWith(fontWeight: FontWeight.w600)),
                          onPressed: () => _send(q, quick: true),
                          backgroundColor: AppColors.bgCanvas,
                          side: BorderSide(color: AppColors.borderDefault),
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      onChanged: (_) => setState(() {}),
                      style: AppText.body.copyWith(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: tr(context, 'Type a message…'),
                        hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
                        filled: true,
                        fillColor: AppColors.bgMuted,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: _input.text.trim().isEmpty ? AppColors.actionDisabled : AppColors.actionPrimary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _input.text.trim().isEmpty ? null : () => _send(_input.text),
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Icon(Icons.send_rounded, size: 20, color: _input.text.trim().isEmpty ? AppColors.textDisabled : Colors.white),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final _Msg m;

  @override
  Widget build(BuildContext context) {
    final text = m.args != null ? trn(context, m.text, m.args!) : (m.translate ? tr(context, m.text) : m.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: m.me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 430) * 0.74),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: m.me ? AppColors.actionPrimary : AppColors.bgCanvas,
              border: m.me ? null : Border.all(color: AppColors.borderDefault),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(m.me ? 16 : 4),
                bottomRight: Radius.circular(m.me ? 4 : 16),
              ),
            ),
            child: Text(text,
                style: AppText.body.copyWith(color: m.me ? Colors.white : AppColors.textPrimary, fontSize: 15, height: AppText.khmer ? 1.6 : 1.4)),
          ),
        ),
        const SizedBox(height: 3),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text(m.time, style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w400)),
          if (m.me && m.read) ...[
            const SizedBox(width: 4),
            Icon(Icons.done_all_rounded, size: 13, color: AppColors.info),
            const SizedBox(width: 2),
            T('Read', style: AppText.caption.copyWith(fontSize: 11, color: AppColors.info)),
          ],
        ]),
      ]),
    );
  }
}

// ── H5 · Calling support (dark in both modes, like Figma) ─────────

class SupportCallScreen extends StatefulWidget {
  const SupportCallScreen({super.key});

  @override
  State<SupportCallScreen> createState() => _SupportCallScreenState();
}

class _SupportCallScreenState extends State<SupportCallScreen> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _timer;
  int _secs = 0;
  bool _connected = false, _mute = false, _speaker = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (!_connected && ++_secs >= 4) {
          _connected = true;
          _secs = 0;
        } else if (_connected) {
          _secs++;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  String get _clock => '${(_secs ~/ 60).toString().padLeft(2, '0')}:${(_secs % 60).toString().padLeft(2, '0')}';

  void _end() {
    Navigator.pop(context);
    showToast(context, _connected ? trn(context, 'Call ended · {t}', {'t': _clock}) : tr(context, 'Call cancelled'), icon: Icons.call_end_rounded);
  }

  @override
  Widget build(BuildContext context) {
    const muted = Color(0xFF94A3B8);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.45), radius: 0.9, colors: [Color(0x44DC2626), Color(0x000F172A)]),
          ),
          child: SafeArea(
            child: Column(children: [
              const Spacer(flex: 2),
              AnimatedBuilder(
                animation: _pulse,
                builder: (context, child) => Container(
                  width: 132,
                  height: 132,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: _connected ? 0.5 : 1 - _pulse.value * 0.8), width: 2),
                  ),
                  child: child,
                ),
                child: Container(
                  width: 108,
                  height: 108,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                  child: Text('RA', style: AppText.h1.copyWith(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 22),
              T('Red Ant Support', style: AppText.h1.copyWith(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(
                _connected ? trn(context, 'Connected · {t}', {'t': _clock}) : tr(context, 'Calling… · Driver hotline 1234'),
                style: AppText.body.copyWith(color: const Color(0xFF4ADE80), fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.verified_user_outlined, size: 14, color: muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: T('Free call · Khmer & English · 24/7',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: const Color(0xFFCBD5E1))),
                  ),
                ]),
              ),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _CallBtn(icon: _mute ? Icons.mic_off_outlined : Icons.mic_none_rounded, label: 'Mute', on: _mute, onTap: () => setState(() => _mute = !_mute)),
                  _CallBtn(icon: Icons.volume_up_outlined, label: 'Speaker', on: _speaker, onTap: () => setState(() => _speaker = !_speaker)),
                  _CallBtn(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Message',
                    onTap: () => Navigator.pushReplacement(context, _route(const SupportChatScreen())),
                  ),
                ]),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: _end,
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                  child: const Icon(Icons.call_end_rounded, size: 30, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              T('End call', style: AppText.caption.copyWith(color: muted)),
              const SizedBox(height: 28),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CallBtn extends StatelessWidget {
  const _CallBtn({required this.icon, required this.label, required this.onTap, this.on = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        InkResponse(
          onTap: onTap,
          radius: 34,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: on ? Colors.white : const Color(0xFF1E293B), shape: BoxShape.circle),
            child: Icon(icon, size: 24, color: on ? const Color(0xFF0F172A) : Colors.white),
          ),
        ),
        const SizedBox(height: 8),
        T(label, style: AppText.caption.copyWith(color: const Color(0xFF94A3B8))),
      ]);
}
