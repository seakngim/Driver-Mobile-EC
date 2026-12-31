import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../auth/sign_in_screen.dart';
import 'help_center_screens.dart' show openSupportChat;
import 'profile_state.dart';
import 'profile_widgets.dart';

// ── State ─────────────────────────────────────────────────────────

enum DataExportStatus { none, preparing, ready }

/// Terms & privacy choices + the "Download my data" request (mock).
class PrivacyState extends ChangeNotifier {
  PrivacyState._();
  static final instance = PrivacyState._();

  bool personalisedOffers = true;
  bool crashReports = true;

  DataExportStatus export = DataExportStatus.none;
  String requestedAt = '';
  bool zip = true;
  bool savedToFiles = false;

  /// Profile & documents, Delivery history, Earnings & payouts, Location
  /// history, Ratings & feedback, Support messages (Figma P18d defaults).
  final include = [true, true, true, false, true, false];

  Timer? _prep;

  /// Mock: the file is "ready" 10 s after the request (Figma says 48 h).
  void request() {
    export = DataExportStatus.preparing;
    final t = DateTime.now();
    requestedAt = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    savedToFiles = false;
    _prep?.cancel();
    _prep = Timer(const Duration(seconds: 10), () {
      export = DataExportStatus.ready;
      notifyListeners();
    });
    notifyListeners();
  }

  void cancel() {
    _prep?.cancel();
    export = DataExportStatus.none;
    savedToFiles = false;
    notifyListeners();
  }

  void touch() => notifyListeners();
}

const _sections = <(IconData, String, String)>[
  (Icons.person_outline_rounded, 'Profile & documents', 'Name, contact details, licence, ID, vehicle'),
  (Icons.inventory_2_outlined, 'Delivery history', 'Every order since Mar 2025 · 1,284 trips'),
  (Icons.account_balance_wallet_outlined, 'Earnings & payouts', 'Daily earnings, tips, bonuses, payouts'),
  (Icons.location_on_outlined, 'Location history', 'GPS points recorded while online'),
  (Icons.star_outline_rounded, 'Ratings & feedback', 'Customer ratings and comments'),
  (Icons.chat_bubble_outline_rounded, 'Support messages', 'Chats and calls with Red Ant support'),
];

Route<R> _route<R>(Widget w) => MaterialPageRoute<R>(builder: (_) => w);

// ── P18 · Terms & privacy ────────────────────────────────────────

class TermsPrivacyScreen extends StatelessWidget {
  const TermsPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = PrivacyState.instance;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final (String? pill, Color pFg, Color pBg) = switch (p.export) {
          DataExportStatus.none => (null, AppColors.textSecondary, AppColors.bgMuted),
          DataExportStatus.preparing => ('PREPARING', AppColors.warningText, AppColors.warningBg),
          DataExportStatus.ready => ('READY', AppColors.successText, AppColors.successBg),
        };
        return ProfilePage(
          title: 'Terms & privacy',
          children: [
            const GroupLabel('Legal'),
            MenuCard(children: [
              for (final d in LegalDoc.values)
                MenuRow(
                  icon: d.icon,
                  label: d.title,
                  fg: AppColors.actionPrimary,
                  bg: AppColors.actionPrimarySubtle,
                  onTap: () => Navigator.push(context, _route(LegalDocScreen(doc: d))),
                ),
            ]),
            const SizedBox(height: 18),
            const GroupLabel('Your data'),
            MenuCard(children: [
              MenuRow(
                icon: Icons.card_giftcard_rounded,
                label: 'Personalised offers',
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                trailing: ProfileToggle(
                  value: p.personalisedOffers,
                  onChanged: (v) {
                    p.personalisedOffers = v;
                    p.touch();
                    showToast(context, v ? 'Personalised offers on' : 'Personalised offers off', icon: Icons.card_giftcard_rounded);
                  },
                ),
              ),
              MenuRow(
                icon: Icons.info_outline_rounded,
                label: 'Share crash reports',
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                trailing: ProfileToggle(
                  value: p.crashReports,
                  onChanged: (v) {
                    p.crashReports = v;
                    p.touch();
                    showToast(context, v ? 'Crash reports on' : 'Crash reports off', icon: Icons.info_outline_rounded);
                  },
                ),
              ),
              MenuRow(
                icon: Icons.download_rounded,
                label: 'Download my data',
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                badge: pill == null ? null : Pill(pill, fg: pFg, bg: pBg, radius: 6),
                onTap: () => openDownloadMyData(context),
              ),
              MenuRow(
                icon: Icons.highlight_off_rounded,
                label: 'Delete account',
                fg: AppColors.actionPrimary,
                bg: AppColors.actionPrimarySubtle,
                onTap: () => showDeleteAccountSheet(context),
              ),
            ]),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: T('You accepted the Terms of Service and Privacy Policy when you joined Red Ant.',
                  style: AppText.caption.copyWith(fontWeight: FontWeight.w400, height: AppText.khmer ? 1.6 : 1.45)),
            ),
          ],
        );
      },
    );
  }
}

/// Opens the right "Download my data" step for the current request.
void openDownloadMyData(BuildContext context) {
  final w = switch (PrivacyState.instance.export) {
    DataExportStatus.none => const DownloadMyDataScreen(),
    DataExportStatus.preparing => const DataRequestReceivedScreen(),
    DataExportStatus.ready => const DataReadyScreen(),
  };
  Navigator.push(context, _route(w));
}

// ── P19a/b/c · Legal documents ───────────────────────────────────

enum LegalDoc {
  terms(Icons.description_outlined, 'Terms of Service', 'Last updated 1 September 2026', [
    'You deliver as an independent partner and choose when to go online.',
    'Fees and payouts follow the rates shown before you accept each order.',
    'Accounts can be paused for fraud, unsafe riding or repeated cancellations.',
  ], [
    ('1. Your partnership',
        'These terms apply whenever you use Red Ant Driver to accept and complete delivery orders. You decide when to go online, which orders to accept and how long your shifts are.'),
    ('2. Earnings and payouts',
        'Each order shows its delivery fee, distance and any bonus before you accept it. Earnings are paid weekly to your linked account, and cash collected on delivery is settled against your wallet.'),
    ('3. Your responsibilities',
        'Keep your licence, vehicle registration and insurance valid, follow traffic law and treat customers and merchants with respect.'),
    ('4. Account review',
        'We may pause your account while we review fraud reports, safety complaints or expired documents. We will tell you why and how to appeal.'),
  ]),
  privacy(Icons.lock_outline_rounded, 'Privacy Policy', 'Last updated 1 September 2026', [
    'We use your location only while you are online or on a delivery.',
    'Customers see your first name, photo, vehicle and live location during their order.',
    'You can download or delete your data at any time.',
  ], [
    ('1. What we collect',
        'Your profile, documents, vehicle details, location while online, delivery history, earnings and messages with support.'),
    ('2. How we use it', 'To match you with orders, calculate earnings, keep trips safe, prevent fraud and improve the app.'),
    ('3. Who we share it with',
        'Customers and merchants on your active orders, payment partners for payouts, and authorities when required by law.'),
    ('4. Your choices',
        'Download your data or delete your account from Terms & privacy. Turn off personalised offers and crash reports at any time.'),
  ]),
  conduct(Icons.verified_outlined, 'Driver code of conduct', 'Applies to all Red Ant partners', [
    'Ride safely and follow traffic law on every trip.',
    'Be respectful to customers, merchants and other partners.',
    'Keep orders sealed and deliver them as received.',
  ], [
    ('1. Safety first', 'Wear a helmet, never use your phone while riding and pause your shift if you feel unwell or the weather is dangerous.'),
    ('2. Respect', 'No harassment, discrimination or threatening behaviour, in person or in chat.'),
    ('3. Order integrity', 'Never open, swap or consume items, and hand over cash-on-delivery change accurately.'),
    ('4. Reporting', 'Report any incident from the Safety toolkit. Reports are confidential and reviewed by the safety team.'),
  ]);

  const LegalDoc(this.icon, this.title, this.updated, this.inShort, this.sections);
  final IconData icon;
  final String title, updated;
  final List<String> inShort;
  final List<(String, String)> sections;
}

class LegalDocScreen extends StatelessWidget {
  const LegalDocScreen({super.key, required this.doc});
  final LegalDoc doc;

  @override
  Widget build(BuildContext context) {
    final body = AppText.body.copyWith(color: AppColors.textBody, height: AppText.khmer ? 1.7 : 1.5);
    return ProfilePage(
      title: doc.title,
      skeleton: const ArticleSkeleton(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        T(doc.updated, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
        const SizedBox(height: 12),
        // "In short" summary card.
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: AppColors.infoBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.info.withValues(alpha: 0.25)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.info_outline_rounded, size: 18, color: AppColors.info),
              const SizedBox(width: 8),
              Expanded(child: T('In short', style: AppText.bodyStrong.copyWith(color: AppColors.textPrimary))),
            ]),
            for (final line in doc.inShort) ...[
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check_rounded, size: 16, color: AppColors.info)),
                const SizedBox(width: 10),
                Expanded(child: T(line, style: body.copyWith(fontSize: 14))),
              ]),
            ],
          ]),
        ),
        for (final (h, b) in doc.sections) ...[
          const SizedBox(height: 20),
          T(h, style: AppText.title.copyWith(fontSize: 17)),
          const SizedBox(height: 6),
          T(b, style: body),
        ],
        const SizedBox(height: 22),
        MenuCard(children: [
          MenuRow(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'Questions? Chat with support',
            fg: AppColors.actionPrimary,
            bg: AppColors.actionPrimarySubtle,
            // Support chat, with this document as the topic.
            onTap: () => openSupportChat(context, topic: doc.title),
          ),
        ]),
      ],
    );
  }
}

// ── P18d · Download my data ──────────────────────────────────────

class DownloadMyDataScreen extends StatefulWidget {
  const DownloadMyDataScreen({super.key});

  @override
  State<DownloadMyDataScreen> createState() => _DownloadMyDataScreenState();
}

class _DownloadMyDataScreenState extends State<DownloadMyDataScreen> {
  final p = PrivacyState.instance;
  bool _sending = false;

  Future<void> _request() async {
    setState(() => _sending = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    p.request();
    Navigator.pushReplacement(context, _route(const DataRequestReceivedScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final any = p.include.contains(true);
    final email = ProfileState.instance.email;
    return ProfilePage(
      title: 'Download my data',
      bottom: AppButton(
        label: 'Request my data',
        icon: Icons.download_rounded,
        loading: _sending,
        onPressed: any && !_sending ? _request : null,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(Icons.download_rounded, fg: AppColors.info, bg: AppColors.bgCanvas, size: 40, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Get a copy of your Red Ant data', style: AppText.bodyStrong.copyWith(fontSize: 15, color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                T('We’ll prepare a file and email you a secure link to download it.',
                    style: AppText.caption.copyWith(fontWeight: FontWeight.w400, color: AppColors.textBody)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        const GroupLabel('What to include'),
        MenuCard(children: [
          for (final (i, s) in _sections.indexed)
            InkWell(
              onTap: () => setState(() => p.include[i] = !p.include[i]),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
                child: Row(children: [
                  Icon(s.$1, size: 20, color: AppColors.textSecondary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T(s.$2, style: AppText.bodyStrong.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                      i == 1
                          ? Text(
                              trn(context, 'Every order since {d} · {n} trips', {
                                'd': Mock.memberSince,
                                'n': ProfileState.deliveriesAllTime.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ','),
                              }),
                              style: AppText.caption.copyWith(fontWeight: FontWeight.w400),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : T(s.$3, style: AppText.caption.copyWith(fontWeight: FontWeight.w400), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  Checkbox(
                    value: p.include[i],
                    onChanged: (v) => setState(() => p.include[i] = v ?? false),
                    activeColor: AppColors.actionPrimary,
                    side: BorderSide(color: AppColors.borderStrong, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                  ),
                ]),
              ),
            ),
        ]),
        if (!any) ...[
          const SizedBox(height: 8),
          const InfoAlert('Pick at least one thing to include', tone: AlertTone.danger),
        ],
        const SizedBox(height: 18),
        const GroupLabel('File format'),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: AppColors.bgCanvas, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.borderDefault)),
          child: Row(children: [
            for (final zip in [true, false])
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => p.zip = zip),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                    decoration: BoxDecoration(
                      color: p.zip == zip ? AppColors.bgMuted : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: p.zip == zip ? Border.all(color: AppColors.borderStrong) : null,
                    ),
                    child: Column(children: [
                      T(zip ? 'ZIP (JSON + CSV)' : 'PDF summary',
                          textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 14)),
                      const SizedBox(height: 2),
                      T(zip ? 'Complete, machine-readable' : 'Easy to read & print',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w400)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 18),
        const GroupLabel('Send link to'),
        AppCard(
          padding: const EdgeInsets.all(14),
          radius: 16,
          child: Row(children: [
            IconTile(Icons.mail_outline_rounded, size: 36, iconSize: 18, radius: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                T('Verified email on your account', style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        const InfoAlert('Usually ready within 48 hours. The download link works for 7 days and needs your password or Face ID.',
            icon: Icons.schedule_rounded),
      ],
    );
  }
}

// ── P18e · Request received ──────────────────────────────────────

class DataRequestReceivedScreen extends StatelessWidget {
  const DataRequestReceivedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = PrivacyState.instance;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final ready = p.export == DataExportStatus.ready;
        final included = [for (final (i, s) in _sections.indexed) if (p.include[i]) tr(context, s.$2)].join(' · ');
        return ProfilePage(
          title: 'Download my data',
          bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ready
                ? AppButton(
                    label: 'See my data',
                    onPressed: () => Navigator.pushReplacement(context, _route(const DataReadyScreen())),
                  )
                : AppButton(
                    label: 'Done',
                    onPressed: () {
                      Navigator.pop(context);
                      showToast(context, 'Data export requested', icon: Icons.download_done_rounded);
                    },
                  ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                p.cancel();
                Navigator.pop(context);
                showToast(context, 'Data request cancelled', icon: Icons.close_rounded);
              },
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              child: T('Cancel request', style: AppText.button.copyWith(color: AppColors.actionPrimary)),
            ),
          ]),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: AppColors.successBg, shape: BoxShape.circle),
                child: Icon(Icons.check_circle_outline_rounded, size: 36, color: AppColors.success),
              ),
            ),
            const SizedBox(height: 14),
            T(ready ? 'Your data is ready' : 'Request received', textAlign: TextAlign.center, style: AppText.h2.copyWith(fontSize: 22)),
            const SizedBox(height: 6),
            Text(
              trn(context, 'We’re preparing your data. We’ll email {email} when it’s ready.', {'email': ProfileState.instance.email}),
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.45),
            ),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              radius: 16,
              child: Column(children: [
                _Step(
                  icon: Icons.check_rounded,
                  title: 'Requested',
                  sub: trn(context, 'Today, {t}', {'t': p.requestedAt}),
                  fg: AppColors.success,
                  bg: AppColors.successBg,
                ),
                Divider(height: 1, color: AppColors.borderDefault),
                _Step(
                  icon: ready ? Icons.check_rounded : Icons.schedule_rounded,
                  title: 'Preparing your file',
                  sub: tr(context, 'Usually within 48 hours'),
                  fg: ready ? AppColors.success : AppColors.warning,
                  bg: ready ? AppColors.successBg : AppColors.warningBg,
                  pill: ready ? null : Pill('IN PROGRESS', fg: AppColors.warningText, bg: AppColors.warningBg, radius: 6),
                ),
                Divider(height: 1, color: AppColors.borderDefault),
                _Step(
                  icon: Icons.download_rounded,
                  title: 'Ready to download',
                  sub: tr(context, 'Link valid for 7 days'),
                  fg: ready ? AppColors.success : AppColors.textDisabled,
                  bg: ready ? AppColors.successBg : AppColors.bgMuted,
                  muted: !ready,
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.borderDefault)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(trn(context, 'Included: {list}', {'list': included}), style: AppText.caption.copyWith(fontWeight: FontWeight.w400, color: AppColors.textBody)),
                const SizedBox(height: 4),
                T(p.zip ? 'ZIP file · machine-readable (JSON + CSV)' : 'PDF summary · easy to read & print',
                    style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.sub, required this.fg, required this.bg, this.pill, this.muted = false});
  final IconData icon;
  final String title, sub;
  final Color fg, bg;
  final Widget? pill;
  final bool muted;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Container(width: 32, height: 32, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Icon(icon, size: 17, color: fg)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, style: AppText.bodyStrong.copyWith(fontSize: 15, color: muted ? AppColors.textSecondary : AppColors.textPrimary)),
              Text(sub, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
            ]),
          ),
          if (pill != null) ...[const SizedBox(width: 8), pill!],
        ]),
      );
}

// ── P18f · Your data is ready (+ Saved to Files) ─────────────────

class DataReadyScreen extends StatefulWidget {
  const DataReadyScreen({super.key});

  @override
  State<DataReadyScreen> createState() => _DataReadyScreenState();
}

class _DataReadyScreenState extends State<DataReadyScreen> {
  final p = PrivacyState.instance;
  double? _progress;
  Timer? _t;

  static const _files = [
    ('profile.json', '12 KB'),
    ('documents/ (4 files)', '8.1 MB'),
    ('deliveries.csv', '1.3 MB'),
    ('earnings_and_payouts.csv', '214 KB'),
    ('ratings.csv', '96 KB'),
  ];

  String get _fileName => 'redant-data-${Mock.driverId}.${p.zip ? 'zip' : 'pdf'}';

  void _download() {
    setState(() => _progress = 0);
    _t = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) return t.cancel();
      final n = (_progress ?? 0) + 0.06;
      if (n >= 1) {
        t.cancel();
        setState(() => _progress = null);
        p.savedToFiles = true;
        p.touch();
        showToast(context, trn(context, 'Saved to Files · {file}', {'file': _fileName}), icon: Icons.check_circle_outline_rounded);
      } else {
        setState(() => _progress = n);
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _deleteCopy() async {
    final ok = await showCardSheet<bool>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeader('Delete this copy?',
            subtitle: 'The download link stops working. You can request a new copy any time.',
            icon: Icons.delete_outline_rounded,
            center: true),
        const SizedBox(height: 18),
        AppButton(label: 'Delete copy', type: ButtonType.destructive, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 8),
        AppButton(label: 'Keep it', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (ok != true || !mounted) return;
    p.cancel();
    Navigator.pop(context);
    showToast(context, 'Data copy deleted', icon: Icons.delete_outline_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final size = p.zip ? '24.6 MB' : '3.2 MB';
    final busy = _progress != null;
    return ProfilePage(
      title: 'Download my data',
      bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (busy) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 5,
              backgroundColor: AppColors.borderDefault,
              valueColor: AlwaysStoppedAnimation(AppColors.actionPrimary),
            ),
          ),
          const SizedBox(height: 10),
        ],
        AppButton(
          label: busy
              ? trn(context, 'Downloading… {p}%', {'p': ((_progress ?? 0) * 100).round()})
              : p.savedToFiles
                  ? tr(context, 'Download again')
                  : trn(context, 'Download {kind} · {size}', {'kind': p.zip ? 'ZIP' : 'PDF', 'size': size}),
          icon: busy ? null : Icons.download_rounded,
          onPressed: busy ? null : _download,
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: busy ? null : _deleteCopy,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          child: T('Delete this copy', style: AppText.button.copyWith(color: AppColors.actionPrimary)),
        ),
      ]),
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: AppColors.infoBg, shape: BoxShape.circle),
            child: Icon(p.savedToFiles ? Icons.folder_rounded : Icons.folder_outlined, size: 34, color: AppColors.info),
          ),
        ),
        const SizedBox(height: 14),
        T('Your data is ready', textAlign: TextAlign.center, style: AppText.h2.copyWith(fontSize: 22)),
        const SizedBox(height: 6),
        T('Download it before Fri 2 Oct. After that you’ll need to request a new copy.',
            textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 1.45)),
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(14),
          radius: 16,
          child: Row(children: [
            IconTile(p.zip ? Icons.folder_zip_outlined : Icons.picture_as_pdf_outlined, size: 40, radius: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(trn(context, '{size} · created {date}', {'size': size, 'date': 'Fri 25 Sep, 14:20'}),
                    style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                if (p.savedToFiles) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.check_circle_rounded, size: 13, color: AppColors.success),
                    const SizedBox(width: 4),
                    Flexible(
                      child: T('Saved to Files › Downloads',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ],
              ]),
            ),
          ]),
        ),
        if (p.zip) ...[
          const SizedBox(height: 12),
          MenuCard(radius: 16, children: [
            for (final (n, s) in _files)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(color: AppColors.textBody))),
                  const SizedBox(width: 10),
                  Text(s, style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                ]),
              ),
          ]),
        ],
      ],
    );
  }
}

// ── P20 · Delete account sheet ───────────────────────────────────

Future<void> showDeleteAccountSheet(BuildContext context) async {
  final nav = Navigator.of(context, rootNavigator: true);
  final ok = await showCardSheet<bool>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: IconTile(Icons.highlight_off_rounded, size: 64, iconSize: 30, radius: 32)),
      const SizedBox(height: 14),
      T('Delete your Red Ant account?', textAlign: TextAlign.center, style: AppText.h3.copyWith(fontWeight: FontWeight.w800, fontSize: 20)),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.bgSubtle, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          for (final (i, line) in const [
            'Your profile, documents and delivery history will be removed.',
            'Cash out your wallet balance before you delete.',
            'This can’t be undone.',
          ].indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.error_outline_rounded, size: 17, color: AppColors.danger)),
              const SizedBox(width: 8),
              Expanded(child: T(line, style: AppText.body.copyWith(color: AppColors.textBody, height: AppText.khmer ? 1.6 : 1.4))),
            ]),
          ],
          if (DriverStore.instance.walletBalance > 0) ...[
            const SizedBox(height: 10),
            InfoAlert('Wallet balance: {amount}', tone: AlertTone.warning, args: {'amount': money(DriverStore.instance.walletBalance)}),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      AppButton(label: 'Delete account', type: ButtonType.destructive, onPressed: () => Navigator.pop(ctx, true)),
      const SizedBox(height: 8),
      AppButton(label: 'Keep my account', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx, false)),
    ]),
  );
  if (ok != true) return;
  // Mock: no server — sign out and show the request was received.
  DriverStore.instance.endShift();
  AppSettings.instance.forgetSession();
  nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SignInScreen()), (_) => false);
  final ctx = nav.context;
  if (ctx.mounted) showToast(ctx, 'Account deletion requested · we’ll email you within 30 days', icon: Icons.mark_email_read_outlined);
}
