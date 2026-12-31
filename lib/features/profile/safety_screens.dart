import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import 'profile_widgets.dart';

// ── State ─────────────────────────────────────────────────────────

class TrustedContact {
  TrustedContact(this.name, this.relation, this.phone, {this.sosAlert = true});
  final String name, relation, phone; // relation = English key
  bool sosAlert;
  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();
}

/// Safety toolkit state (mock): trusted contacts + live-trip sharing.
class SafetyState extends ChangeNotifier {
  SafetyState._();
  static final instance = SafetyState._();

  static const maxContacts = 5;

  final contacts = <TrustedContact>[
    TrustedContact('Sophea Dara', 'Sister', '012 345 678'),
    TrustedContact('Vannak Kim', 'Friend', '097 222 145'),
  ];
  bool shareLiveTrip = false;
  bool autoShare = false;

  bool hasPhone(String phone) => contacts.any((c) => _digits(c.phone) == _digits(phone));

  void add(TrustedContact c) {
    contacts.add(c);
    notifyListeners();
  }

  void remove(TrustedContact c) {
    contacts.remove(c);
    notifyListeners();
  }

  void insert(int i, TrustedContact c) {
    contacts.insert(i.clamp(0, contacts.length), c);
    notifyListeners();
  }

  void touch() => notifyListeners();
}

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Mock address book for P17p (names are people, not translated).
const _phoneBook = <(String, String)>[
  ('Chea Sreymom', '012 888 456'),
  ('Chan Dara', '016 554 210'),
  ('Keo Pisey', '098 771 023'),
  ('Sophea Dara', '012 345 678'),
  ('Sok Rathana', '017 902 334'),
  ('Vannak Kim', '097 222 145'),
];

const _relations = ['Family', 'Partner', 'Friend', 'Colleague', 'Other'];

Route<R> _route<R>(Widget w) => MaterialPageRoute<R>(builder: (_) => w);

// ── P15 · Safety toolkit ─────────────────────────────────────────

class SafetyToolkitScreen extends StatelessWidget {
  const SafetyToolkitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SafetyState.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => ProfilePage(
        title: 'Safety toolkit',
        children: [
          // Emergency help card.
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.actionPrimary.withValues(alpha: 0.18)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconTile(Icons.warning_amber_rounded, fg: Colors.white, bg: AppColors.actionPrimary, size: 44, iconSize: 22, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Emergency help', style: AppText.title.copyWith(fontSize: 17)),
                    const SizedBox(height: 2),
                    T('Call police, ambulance or fire. Your live location is shared with the Red Ant safety team.',
                        style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textBody, height: AppText.khmer ? 1.6 : 1.4)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              AppButton(label: 'Emergency SOS', icon: Icons.call_outlined, onPressed: () => showEmergencySheet(context)),
            ]),
          ),
          const SizedBox(height: 18),
          const GroupLabel('Trip safety'),
          MenuCard(children: [
            MenuRow(
              icon: Icons.person_outline_rounded,
              label: 'Trusted contacts',
              fg: AppColors.actionPrimary,
              bg: AppColors.actionPrimarySubtle,
              value: '${s.contacts.length}',
              translateValue: false,
              onTap: () => Navigator.push(context, _route(const TrustedContactsScreen())),
            ),
            MenuRow(
              icon: Icons.ios_share_rounded,
              label: 'Share live trip',
              sub: s.shareLiveTrip ? trn(context, 'Sharing with {n} contacts', {'n': s.contacts.length}) : null,
              fg: AppColors.actionPrimary,
              bg: AppColors.actionPrimarySubtle,
              trailing: ProfileToggle(
                value: s.shareLiveTrip,
                onChanged: (v) {
                  if (v && s.contacts.isEmpty) {
                    showToast(context, 'Add a trusted contact first', icon: Icons.info_outline_rounded);
                    return;
                  }
                  s.shareLiveTrip = v;
                  s.touch();
                  showToast(
                    context,
                    v ? trn(context, 'Live trip shared with {n} contacts', {'n': s.contacts.length}) : tr(context, 'Stopped sharing your trip'),
                    icon: v ? Icons.ios_share_rounded : Icons.stop_circle_outlined,
                  );
                },
              ),
            ),
            MenuRow(
              icon: Icons.outlined_flag_rounded,
              label: 'Report a safety issue',
              fg: AppColors.actionPrimary,
              bg: AppColors.actionPrimarySubtle,
              onTap: () => showReportSafetySheet(context),
            ),
          ]),
          const SizedBox(height: 18),
          const GroupLabel('Safety tips'),
          for (final t in SafetyTip.values) ...[
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              radius: 14,
              onTap: () => Navigator.push(context, _route(SafetyTipScreen(tip: t))),
              child: Row(children: [
                Expanded(child: T(t.title, style: AppText.bodyStrong.copyWith(fontSize: 15))),
                Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textSecondary),
              ]),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

// ── P16 · Emergency SOS sheet → P16c calling ─────────────────────

Future<void> showEmergencySheet(BuildContext context) async {
  final picked = await showCardSheet<int>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      T('Who do you need?', style: AppText.h2.copyWith(fontSize: 22)),
      const SizedBox(height: 6),
      T('We’ll call now and share your live location with the Red Ant safety team.',
          style: AppText.body.copyWith(color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.45)),
      const SizedBox(height: 14),
      MenuCard(radius: 16, children: [
        for (final (i, e) in EmergencyLine.values.indexed)
          InkWell(
            onTap: () => Navigator.pop(ctx, i),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(children: [
                IconTile(e.icon, fg: e.fg, bg: e.bg, size: 40, iconSize: 20, radius: 10),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(e.label, style: AppText.title.copyWith(fontSize: 16)),
                    Text(trn(ctx, 'Call {n}', {'n': e.number}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                  ]),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
                  child: const Icon(Icons.call_outlined, size: 19, color: Colors.white),
                ),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 14),
      AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
    ]),
  );
  if (picked == null || !context.mounted) return;
  Navigator.push(context, _route(EmergencyCallScreen(line: EmergencyLine.values[picked])));
}

enum EmergencyLine {
  police('Police', '117', Icons.shield_outlined),
  ambulance('Ambulance', '119', Icons.error_outline_rounded),
  fire('Fire', '118', Icons.local_fire_department_outlined);

  const EmergencyLine(this.label, this.number, this.icon);
  final String label, number;
  final IconData icon;

  Color get fg => switch (this) { police => AppColors.info, ambulance => AppColors.danger, fire => AppColors.warning };
  Color get bg => switch (this) { police => AppColors.infoBg, ambulance => AppColors.dangerBg, fire => AppColors.warningBg };
}

/// P16c — full-screen call (dark in both modes, like the Figma frame).
class EmergencyCallScreen extends StatefulWidget {
  const EmergencyCallScreen({super.key, required this.line});
  final EmergencyLine line;

  @override
  State<EmergencyCallScreen> createState() => _EmergencyCallScreenState();
}

class _EmergencyCallScreenState extends State<EmergencyCallScreen> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _timer;
  int _secs = 0;
  bool _connected = false, _mute = false, _speaker = false;

  @override
  void initState() {
    super.initState();
    // Mock: connects after 3 s, then counts the call time.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (!_connected && ++_secs >= 3) {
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

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF0F172A);
    final l = widget.line;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: bg,
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.45), radius: 0.9, colors: [Color(0x55DC2626), Color(0x000F172A)]),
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
                  decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                  child: Icon(l == EmergencyLine.police ? Icons.verified_user_outlined : l.icon, size: 44, color: Colors.white),
                ),
              ),
              const SizedBox(height: 22),
              Text('${tr(context, l.label)} · ${l.number}',
                  textAlign: TextAlign.center, style: AppText.h1.copyWith(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(
                _connected ? trn(context, 'Connected · {t}', {'t': _clock}) : tr(context, 'Calling… · Emergency line'),
                style: AppText.body.copyWith(color: const Color(0xFF4ADE80), fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.verified_user_outlined, size: 14, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: T('Live location shared with Red Ant safety',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: const Color(0xFFCBD5E1))),
                  ),
                ]),
              ),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _CallAction(
                    icon: _mute ? Icons.mic_off_outlined : Icons.mic_none_rounded,
                    label: 'Mute',
                    on: _mute,
                    onTap: () => setState(() => _mute = !_mute),
                  ),
                  _CallAction(
                    icon: Icons.volume_up_outlined,
                    label: 'Speaker',
                    on: _speaker,
                    onTap: () => setState(() => _speaker = !_speaker),
                  ),
                  _CallAction(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Safety',
                    onTap: () => showToast(context, 'Red Ant safety team notified', icon: Icons.verified_user_outlined),
                  ),
                ]),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  showToast(context, _connected ? trn(context, 'Call ended · {t}', {'t': _clock}) : tr(context, 'Call cancelled'), icon: Icons.call_end_rounded);
                },
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                  child: const Icon(Icons.call_end_rounded, size: 30, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              T('End call', style: AppText.caption.copyWith(color: const Color(0xFF94A3B8))),
              const SizedBox(height: 28),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CallAction extends StatelessWidget {
  const _CallAction({required this.icon, required this.label, required this.onTap, this.on = false});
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

// ── Report a safety issue (sheet) ────────────────────────────────

Future<void> showReportSafetySheet(BuildContext context) async {
  const issues = ['Unsafe customer or merchant', 'Road accident', 'Harassment or threats', 'Theft or robbery', 'Something else'];
  var picked = -1;
  final note = TextEditingController();
  final sent = await showCardSheet<bool>(
    context,
    scroll: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeader('Report a safety issue',
            subtitle: 'Reports are confidential and reviewed by the safety team.', icon: Icons.outlined_flag_rounded, inline: true),
        const SizedBox(height: 14),
        for (final (i, s) in issues.indexed) ...[
          OptionTile(label: s, selected: picked == i, onTap: () => setS(() => picked = i)),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 4),
        AppTextField(label: 'What happened? (optional)', controller: note, hint: 'Add details that help us follow up'),
        const SizedBox(height: 16),
        AppButton(label: 'Send report', onPressed: picked < 0 ? null : () => Navigator.pop(ctx, true)),
        const SizedBox(height: 8),
        AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
      ]),
    ),
  );
  note.dispose();
  if (sent == true && context.mounted) {
    showToast(context, 'Report sent · the safety team will contact you', icon: Icons.verified_user_outlined);
  }
}

// ── Safety tips ──────────────────────────────────────────────────

enum SafetyTip {
  night('Delivering at night', Icons.nightlight_outlined, [
    'Turn on your lights and wear a reflective vest or jacket.',
    'Stick to main, well-lit roads even if the route is a little longer.',
    'Share your live trip with a trusted contact before late deliveries.',
    'If a drop-off feels unsafe, call the customer to meet at the gate or a shop front.',
  ]),
  rain('Riding in heavy rain', Icons.umbrella_outlined, [
    'Slow down and leave twice the usual braking distance.',
    'Avoid flooded streets — water can hide potholes and open drains.',
    'Keep orders in the sealed delivery box and phones in a waterproof mount.',
    'You can take a break or end your shift if it becomes dangerous. It won’t affect your acceptance rate.',
  ]),
  cash('Handling cash safely', Icons.payments_outlined, [
    'Carry small notes for change and keep large amounts out of sight.',
    'Count cash in front of the customer and confirm the amount in the app.',
    'Settle your cash with Red Ant often so you don’t carry too much.',
    'Never resist during a robbery — your safety comes first. Report it from the Safety toolkit.',
  ]);

  const SafetyTip(this.title, this.icon, this.points);
  final String title;
  final IconData icon;
  final List<String> points;
}

class SafetyTipScreen extends StatelessWidget {
  const SafetyTipScreen({super.key, required this.tip});
  final SafetyTip tip;

  @override
  Widget build(BuildContext context) => ProfilePage(
        title: tip.title,
        skeleton: const ArticleSkeleton(),
        children: [
          Center(child: IconTile(tip.icon, fg: AppColors.success, bg: AppColors.successBg, size: 64, iconSize: 30, radius: 32)),
          const SizedBox(height: 18),
          AppCard(
            radius: 16,
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              for (final (i, p) in tip.points.indexed) ...[
                if (i > 0) const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
                    child: Text('${i + 1}', style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: T(p, style: AppText.body.copyWith(color: AppColors.textBody, height: AppText.khmer ? 1.65 : 1.45))),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          const InfoAlert('In danger? Use Emergency SOS in the Safety toolkit.', tone: AlertTone.danger, icon: Icons.warning_amber_rounded),
        ],
      );
}

// ── P17 · Trusted contacts ───────────────────────────────────────

class TrustedContactsScreen extends StatelessWidget {
  const TrustedContactsScreen({super.key});

  Future<void> _remove(BuildContext context, TrustedContact c) async {
    final s = SafetyState.instance;
    final ok = await showCardSheet<bool>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: _Avatar(c.initials, size: 64)),
        const SizedBox(height: 14),
        Text(trn(ctx, 'Remove {name}?', {'name': c.name}), textAlign: TextAlign.center, style: AppText.h3.copyWith(fontWeight: FontWeight.w800, fontSize: 20)),
        const SizedBox(height: 4),
        Text('${tr(ctx, c.relation)} · ${c.phone}', textAlign: TextAlign.center, style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary)),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(14)),
          child: T('They’ll stop getting your trip links and Emergency SOS alerts. We won’t notify them that they were removed.',
              textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.textBody, height: AppText.khmer ? 1.6 : 1.45)),
        ),
        const SizedBox(height: 16),
        AppButton(label: 'Remove contact', type: ButtonType.destructive, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 8),
        AppButton(label: 'Keep contact', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (ok != true || !context.mounted) return;
    final i = s.contacts.indexOf(c);
    s.remove(c);
    if (s.contacts.isEmpty) s.shareLiveTrip = false;
    showToast(context, trn(context, '{name} removed', {'name': c.name}), icon: Icons.person_remove_outlined, action: 'Undo', onAction: () => s.insert(i, c));
  }

  @override
  Widget build(BuildContext context) {
    final s = SafetyState.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final full = s.contacts.length >= SafetyState.maxContacts;
        return ProfilePage(
          title: 'Trusted contacts',
          children: [
            T('Trusted contacts get a live link to your trip when you share it or press Emergency SOS.',
                style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.4)),
            const SizedBox(height: 12),
            MenuCard(radius: 16, children: [
              MenuRow(
                icon: Icons.ios_share_rounded,
                label: 'Auto-share every trip',
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                trailing: ProfileToggle(
                  value: s.autoShare,
                  onChanged: (v) {
                    if (v && s.contacts.isEmpty) {
                      showToast(context, 'Add a trusted contact first', icon: Icons.info_outline_rounded);
                      return;
                    }
                    s.autoShare = v;
                    s.touch();
                    showToast(context, v ? 'Every trip will be shared automatically' : 'Auto-share off', icon: Icons.ios_share_rounded);
                  },
                ),
              ),
            ]),
            const SizedBox(height: 18),
            GroupLabel(trn(context, 'Contacts · {n}', {'n': s.contacts.length})),
            if (s.contacts.isEmpty)
              const EmptyState(
                icon: Icons.people_outline_rounded,
                title: 'No trusted contacts yet',
                body: 'Add family or friends who can follow your trips in an emergency.',
              )
            else
              MenuCard(radius: 16, children: [
                for (final c in s.contacts)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    child: Row(children: [
                      _Avatar(c.initials),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                          Text('${tr(context, c.relation)} · ${c.phone}', style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                        ]),
                      ),
                      IconButton(
                        tooltip: trn(context, 'Remove {name}', {'name': c.name}),
                        onPressed: () => _remove(context, c),
                        icon: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(color: AppColors.bgMuted, shape: BoxShape.circle),
                          child: Icon(Icons.close_rounded, size: 16, color: AppColors.textSecondary),
                        ),
                      ),
                    ]),
                  ),
              ]),
            const SizedBox(height: 14),
            AppButton(
              label: full ? 'Contact limit reached' : 'Add trusted contact',
              type: ButtonType.ghost,
              onPressed: full ? null : () => Navigator.push(context, _route(const AddTrustedContactScreen())),
            ),
            const SizedBox(height: 12),
            T('You can add up to 5 contacts. They won’t see your earnings or order details.',
                style: AppText.caption.copyWith(fontWeight: FontWeight.w400, height: AppText.khmer ? 1.6 : 1.4)),
          ],
        );
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.initials, {this.size = 40, this.muted = false});
  final String initials;
  final double size;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.actionPrimarySubtle, shape: BoxShape.circle),
        child: Text(initials,
            style: AppText.bodyStrong.copyWith(
              fontSize: size * 0.34,
              fontWeight: FontWeight.w800,
              color: AppColors.actionPrimary.withValues(alpha: muted ? 0.45 : 1),
            )),
      );
}

// ── P17a · Add trusted contact ───────────────────────────────────

class AddTrustedContactScreen extends StatefulWidget {
  const AddTrustedContactScreen({super.key});

  @override
  State<AddTrustedContactScreen> createState() => _AddTrustedContactScreenState();
}

class _AddTrustedContactScreenState extends State<AddTrustedContactScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _relation;
  bool _sos = true;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? get _nameError => _name.text.trim().isEmpty ? 'Enter their name' : null;
  String? get _phoneError {
    final d = _digits(_phone.text);
    if (d.isEmpty) return 'Enter their phone number';
    if (d.length < 8 || d.length > 10) return 'Enter a valid phone number';
    if (SafetyState.instance.hasPhone(_phone.text)) return 'This number is already a trusted contact';
    return null;
  }

  Future<void> _pickFromContacts() async {
    final picked = await Navigator.push<(String, String)>(context, _route(const PhoneContactsScreen()));
    if (picked == null || !mounted) return;
    setState(() {
      _name.text = picked.$1;
      _phone.text = picked.$2;
    });
  }

  void _save() {
    setState(() => _tried = true);
    if (_nameError != null || _phoneError != null || _relation == null) return;
    final d = _digits(_phone.text);
    final pretty = d.length >= 9 ? '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}' : _phone.text.trim();
    final c = TrustedContact(_name.text.trim(), _relation!, d.startsWith('0') ? pretty : '0$pretty', sosAlert: _sos);
    SafetyState.instance.add(c);
    Navigator.pop(context);
    showToast(context, trn(context, '{name} added · we sent them an SMS', {'name': c.name}), icon: Icons.person_add_alt_1_outlined);
  }

  @override
  Widget build(BuildContext context) {
    final label = AppText.label.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary);
    return ProfilePage(
      title: 'Add trusted contact',
      loading: false,
      bottom: AppButton(label: 'Add contact', onPressed: _save),
      children: [
        T('They’ll get an SMS with a link to follow your trips. They don’t need the Red Ant app.',
            style: AppText.label.copyWith(fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.4)),
        const SizedBox(height: 12),
        MenuCard(radius: 16, children: [
          MenuRow(
            icon: Icons.person_outline_rounded,
            label: 'Choose from phone contacts',
            sub: 'Fill in name and number automatically',
            fg: AppColors.info,
            bg: AppColors.infoBg,
            onTap: _pickFromContacts,
          ),
        ]),
        const SizedBox(height: 16),
        const GroupLabel('Or enter manually'),
        AppTextField(
          label: 'Full name',
          controller: _name,
          hint: 'e.g. Chea Sreymom',
          icon: Icons.person_outline_rounded,
          error: _tried ? _nameError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Phone number',
          controller: _phone,
          hint: '12 345 678',
          icon: Icons.call_outlined,
          prefixText: '+855',
          keyboard: TextInputType.phone,
          error: _tried ? _phoneError : null,
          helper: 'We’ll send a one-time SMS to let them know',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        T('Relationship', style: label),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in _relations)
            ChoiceChip(
              label: T(r),
              selected: _relation == r,
              showCheckmark: false,
              onSelected: (_) => setState(() => _relation = r),
              labelStyle: AppText.label.copyWith(
                color: _relation == r ? AppColors.actionPrimary : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              backgroundColor: AppColors.bgCanvas,
              selectedColor: AppColors.actionPrimarySubtle,
              side: BorderSide(color: _relation == r ? AppColors.actionPrimary : AppColors.borderDefault),
              shape: const StadiumBorder(),
            ),
        ]),
        if (_tried && _relation == null) ...[
          const SizedBox(height: 6),
          T('Pick how you know them', style: AppText.caption.copyWith(color: AppColors.danger)),
        ],
        const SizedBox(height: 16),
        MenuCard(radius: 16, children: [
          MenuRow(
            icon: Icons.warning_amber_rounded,
            label: 'Alert on Emergency SOS',
            fg: AppColors.actionPrimary,
            bg: AppColors.actionPrimarySubtle,
            trailing: ProfileToggle(value: _sos, onChanged: (v) => setState(() => _sos = v)),
          ),
        ]),
      ],
    );
  }
}

// ── P17p · Phone contacts picker ─────────────────────────────────

class PhoneContactsScreen extends StatefulWidget {
  const PhoneContactsScreen({super.key});

  @override
  State<PhoneContactsScreen> createState() => _PhoneContactsScreenState();
}

class _PhoneContactsScreenState extends State<PhoneContactsScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final dq = _digits(q);
    final list = _phoneBook.where((c) => q.isEmpty || c.$1.toLowerCase().contains(q) || (dq.isNotEmpty && _digits(c.$2).contains(dq))).toList();
    final groups = <String, List<(String, String)>>{};
    for (final c in list) {
      groups.putIfAbsent(c.$1[0].toUpperCase(), () => []).add(c);
    }
    return ProfilePage(
      title: 'Phone contacts',
      children: [
        TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          style: AppText.body.copyWith(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: tr(context, 'Search name or number'),
            prefixIcon: Icon(Icons.search_rounded, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.bgCanvas,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.borderDefault)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.borderDefault)),
          ),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'No contacts found', body: 'Try another name or number.'),
        for (final e in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 0, 6),
            child: Text(e.key, style: AppText.overline.copyWith(color: AppColors.textDisabled)),
          ),
          MenuCard(radius: 16, children: [
            for (final c in e.value)
              Builder(builder: (context) {
                final added = SafetyState.instance.hasPhone(c.$2);
                final initials = c.$1.split(' ').map((w) => w[0]).take(2).join();
                return InkWell(
                  onTap: added ? null : () => Navigator.pop(context, c),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
                    child: Row(children: [
                      _Avatar(initials, muted: added),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.$1, style: AppText.bodyStrong.copyWith(fontSize: 15, color: added ? AppColors.textDisabled : AppColors.textPrimary)),
                          Text(c.$2, style: AppText.caption.copyWith(fontWeight: FontWeight.w400, color: added ? AppColors.textDisabled : null)),
                        ]),
                      ),
                      if (added)
                        Pill('ADDED', fg: AppColors.successText, bg: AppColors.successBg, radius: 6)
                      else
                        Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textSecondary),
                    ]),
                  ),
                );
              }),
          ]),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
