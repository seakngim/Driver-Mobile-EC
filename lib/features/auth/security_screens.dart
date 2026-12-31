import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/frame.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/app_settings.dart';
import '../../data/driver_store.dart';
import '../../data/mock_data.dart';
import '../../data/models.dart';
import '../shell/driver_shell.dart';
import 'auth_widgets.dart';
import 'forgot_password_screens.dart';
import 'otp_widgets.dart';

/// After a correct password (and 05 on a new device): straight to 07.
/// Sign-in screens are removed from the stack.
void finishPasswordSignIn(BuildContext context) {
  AuthSession.passwordAccepted();
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const SignedInScreen()),
    (_) => false,
  );
}

// ══════════════════════════════════════════════════════════════════
// 05 · Security — 2-Step Verification (new device)
// ══════════════════════════════════════════════════════════════════
enum OtpChannel { sms, email, call }

/// Mock: any 6-digit code except 000000 is accepted; 000000 = wrong code
/// (3 wrong tries cancel the code → Resend).
class TwoStepScreen extends StatefulWidget {
  const TwoStepScreen({super.key, required this.maskedPhone, required this.maskedEmail, this.viaEmail = false});

  /// "+855 12 ••• 678"
  final String maskedPhone;

  /// "s•••••@redant.app"
  final String maskedEmail;

  /// Signed in with email → the code is emailed (SMS / call are the fallbacks).
  final bool viaEmail;

  @override
  State<TwoStepScreen> createState() => _TwoStepScreenState();
}

class _TwoStepScreenState extends State<TwoStepScreen> {
  static const _resendSeconds = 60;
  static const _maxTries = 3;

  final _code = TextEditingController();
  final _otpKey = GlobalKey<OtpInputState>();
  late final Countdown _timer = Countdown(() {
    if (mounted) setState(() {});
  });
  final _seenAt = DateTime.now();

  late OtpChannel _channel = widget.viaEmail ? OtpChannel.email : OtpChannel.sms;
  String get _destination => _channel == OtpChannel.email ? widget.maskedEmail : widget.maskedPhone;

  int _triesLeft = _maxTries;
  bool _wrong = false;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _timer.start(_resendSeconds);
  }

  @override
  void dispose() {
    _timer.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _complete => _code.text.length == OtpInput.length;
  bool get _blocked => _triesLeft <= 0;

  IconData get _channelIcon => switch (_channel) {
        OtpChannel.sms => Icons.sms_outlined,
        OtpChannel.email => Icons.mail_outline_rounded,
        OtpChannel.call => Icons.call_outlined,
      };

  void _restart() {
    _timer.start(_resendSeconds);
    setState(() {
      _code.clear();
      _wrong = false;
      _triesLeft = _maxTries;
    });
    _otpKey.currentState?.requestFocus();
  }

  void _resend() {
    _restart();
    showToast(context, 'A new code has been sent', icon: _channelIcon);
  }

  /// "Try another way" — sends a fresh code over another channel.
  void _switchTo(OtpChannel c) {
    setState(() => _channel = c);
    _restart();
    final msg = switch (c) {
      OtpChannel.sms => 'We texted a code to {p}',
      OtpChannel.email => 'We emailed a code to {p}',
      OtpChannel.call => 'Calling {p} with your code…',
    };
    showToast(context, trn(context, msg, {'p': _destination}), icon: _channelIcon);
  }

  Future<void> _verify() async {
    if (!_complete || _blocked) return;
    FocusScope.of(context).unfocus();
    setState(() => _verifying = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    if (_code.text == '000000') {
      setState(() {
        _verifying = false;
        _wrong = true;
        _triesLeft--;
      });
      return;
    }
    AppSettings.instance.deviceTrusted = true;
    AppSettings.instance.touch();
    finishPasswordSignIn(context);
  }

  @override
  Widget build(BuildContext context) {
    final body = AppText.body.copyWith(color: AppColors.textSecondary, fontSize: 13);
    final link = AppText.label.copyWith(color: AppColors.textLink);
    final template = switch (_channel) {
      OtpChannel.sms => 'New device detected. Enter the 6-digit code we sent to {p} to confirm it’s you.',
      OtpChannel.email => 'New device detected. Enter the 6-digit code we emailed to {p} to confirm it’s you.',
      OtpChannel.call => 'New device detected. We’re calling {p} — enter the 6-digit code you hear to confirm it’s you.',
    };
    final others = OtpChannel.values.where((c) => c != _channel).toList();
    String label(OtpChannel c) => switch (c) { OtpChannel.sms => 'SMS code', OtpChannel.email => 'Email code', OtpChannel.call => 'Call me' };

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(children: [
          const AuthNavBar(step: 'Security check · 2 of 2'),
          Expanded(
            child: AuthScroll(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Align(alignment: Alignment.centerLeft, child: AuthIconBadge(Icons.gpp_good_outlined)),
                const SizedBox(height: 18),
                AuthHeading('Verify it’s you', bodyWidget: richTemplate(context, template, {'p': _destination})),
                const SizedBox(height: 18),
                _deviceCard(context),
                const SizedBox(height: 18),
                OtpInput(
                  key: _otpKey,
                  controller: _code,
                  enabled: !_verifying && !_blocked,
                  tone: _wrong || _blocked ? OtpTone.error : OtpTone.normal,
                  onChanged: (_) => setState(() => _wrong = false),
                  onCompleted: (_) => _verify(),
                ),
                if (_wrong || _blocked) ...[
                  const SizedBox(height: 12),
                  OtpErrorLine(
                    _blocked
                        ? tr(context, 'Too many wrong tries. Send a new code.')
                        : (_triesLeft == 1
                            ? tr(context, 'That code is incorrect · 1 try left')
                            : trn(context, 'That code is incorrect · {n} tries left', {'n': _triesLeft})),
                  ),
                ],
                const SizedBox(height: 14),
                ResendRow(secondsLeft: _timer.left, urgent: _blocked, onResend: _resend),
                const SizedBox(height: 18),
                const AuthAlert('Red Ant will never ask for this code by phone or chat. Don’t share it — not even with dispatch.'),
                const SizedBox(height: 18),
                const Spacer(),
                AuthCta(
                  label: 'Verify & Start Shift',
                  loading: _verifying,
                  loadingLabel: 'Verifying…',
                  onPressed: _complete && !_blocked ? _verify : null,
                ),
                const SizedBox(height: 14),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                  Text(tr(context, 'Try another way:'), style: body),
                  for (var i = 0; i < others.length; i++) ...[
                    if (i > 0) Text('·', style: body.copyWith(color: AppColors.textDisabled)),
                    InkWell(
                      onTap: _verifying ? null : () => _switchTo(others[i]),
                      child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(tr(context, label(others[i])), style: link)),
                    ),
                  ],
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _deviceCard(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.bgSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderDefault),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.bgCanvas,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderDefault),
            ),
            child: Icon(Icons.smartphone_rounded, size: 20, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kMockDevice, style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${tr(context, kMockCity)} · ${trn(context, 'Today {t}', {'t': hhmm(_seenAt)})}',
                  style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
            ]),
          ),
          const SizedBox(width: 8),
          Pill('NEW', fg: AppColors.warning, bg: AppColors.warningBg),
        ]),
      );
}

// ══════════════════════════════════════════════════════════════════
// 06 · Security — Account temporarily locked
// ══════════════════════════════════════════════════════════════════
class AccountLockedScreen extends StatefulWidget {
  const AccountLockedScreen({super.key, this.maskedEmail = kMockEmailMasked});
  final String maskedEmail;

  @override
  State<AccountLockedScreen> createState() => _AccountLockedScreenState();
}

class _AccountLockedScreenState extends State<AccountLockedScreen> {
  late final DateTime _until = AuthSession.lockedUntil ?? DateTime.now().add(AuthSession.lockDuration);
  late final DateTime _lastAttempt = DateTime.now();
  late final Countdown _timer = Countdown(_tick);

  @override
  void initState() {
    super.initState();
    _timer.start(_secondsLeft());
  }

  int _secondsLeft() {
    final s = _until.difference(DateTime.now()).inSeconds;
    return s < 0 ? 0 : s;
  }

  void _tick() {
    if (!mounted) return;
    setState(() {});
    if (_timer.done) {
      AuthSession.reset();
      showToast(context, 'Your account is unlocked. You can sign in again.', icon: Icons.lock_open_rounded);
      Navigator.maybePop(context);
    }
  }

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _reset() => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ForgotMethodScreen()));

  @override
  Widget build(BuildContext context) {
    final total = AuthSession.lockDuration.inSeconds;
    final progress = (1 - _timer.left / total).clamp(0.0, 1.0).toDouble();
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: AuthScroll(
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: AppColors.warningBg, shape: BoxShape.circle),
                child: Icon(Icons.lock_outline_rounded, size: 36, color: AppColors.warning),
              ),
            ),
            const SizedBox(height: 20),
            const AuthHeading(
              'Account temporarily locked',
              body: 'Too many incorrect sign-in attempts. For your security, sign-in is paused on this account.',
              center: true,
              titleSize: 24,
            ),
            const SizedBox(height: 20),
            // Countdown card (dark in both modes).
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                color: kNavy,
                child: Stack(children: [
                  const Positioned(right: -90, top: -110, child: Glow(color: kGlowRed, size: 280)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                    child: Column(children: [
                      Text(tr(context, 'TRY AGAIN IN'),
                          style: AppText.overline.copyWith(color: AppColors.sky300, letterSpacing: AppText.khmer ? 0 : 1.6)),
                      const SizedBox(height: 10),
                      Text(clock(_timer.left),
                          style: AppText.display.copyWith(
                              fontSize: 44, height: 1.1, color: Colors.white, letterSpacing: -1, fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(value: progress, minHeight: 6, backgroundColor: kNavyBorder, color: kGlowRed),
                      ),
                      const SizedBox(height: 10),
                      Text(trn(context, 'Unlocks automatically at {t}', {'t': hhmm(_until)}),
                          style: AppText.caption.copyWith(color: AppColors.slate400)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.bgSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderDefault),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _infoRow(Icons.mail_outline_rounded, trn(context, 'Security alert sent to {e}', {'e': widget.maskedEmail})),
                const SizedBox(height: 12),
                _infoRow(Icons.place_outlined, trn(context, 'Last attempt: {c} · {t}', {'c': tr(context, kMockCity), 't': hhmm(_lastAttempt)})),
                const SizedBox(height: 12),
                InkWell(onTap: _reset, child: _infoRow(Icons.key_outlined, tr(context, 'Not you? Reset your password now'))),
              ]),
            ),
            const SizedBox(height: 20),
            const Spacer(),
            AuthCta(label: 'Reset password', icon: Icons.key_outlined, arrow: false, onPressed: _reset),
            const SizedBox(height: 12),
            SizedBox(
              height: 54,
              child: AppButton(
                label: 'Contact Driver Support',
                type: ButtonType.ghost,
                icon: Icons.headset_mic_outlined,
                onPressed: () => showDriverSupport(context),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) => Row(children: [
        Icon(icon, size: 16, color: AppColors.textBody),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppText.label.copyWith(color: AppColors.textBody, fontWeight: FontWeight.w500))),
      ]);
}

// ══════════════════════════════════════════════════════════════════
// 07 · Success — Signed in & shift started (dark in both modes)
// ══════════════════════════════════════════════════════════════════
class SignedInScreen extends StatefulWidget {
  const SignedInScreen({super.key});

  @override
  State<SignedInScreen> createState() => _SignedInScreenState();
}

class _SignedInScreenState extends State<SignedInScreen> {
  @override
  void initState() {
    super.initState();
    if (DriverStore.instance.shift == ShiftState.off) DriverStore.instance.startShift();
    // Remember me → stay signed in across reloads (only a flag + expiry is stored).
    AuthSession.rememberMe ? AppSettings.instance.rememberSession() : AppSettings.instance.forgetSession();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    // < 600: one column. 600–899: same, centred ≤ 560 dp. ≥ 900: split —
    // badge/title/subtitle/pills left, summary card + CTA + note right.
    final split = w >= Breakpoints.twoColumn;
    return FullBleed(
      child: Scaffold(
        backgroundColor: kNavy,
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Stack(children: [
            const Positioned(right: -110, top: -130, child: Glow(color: kGlowRed, size: 420)),
            const Positioned(left: -230, top: 360, child: Glow(color: kGlowGreen, size: 400, opacity: 0.85)),
            SafeArea(child: split ? _split(context) : _single(context)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _intro(BuildContext context, {required bool start}) => [
        Align(
          alignment: start ? Alignment.centerLeft : Alignment.center,
          child: SuccessBadge(ring: AppColors.green400.withValues(alpha: 0.85), disc: kGlowGreen),
        ),
        const SizedBox(height: 20),
        Text(trn(context, 'You’re online, {name}!', {'name': Mock.firstName}),
            textAlign: start ? TextAlign.start : TextAlign.center, style: AppText.h1.copyWith(fontSize: start ? 34 : 28, color: Colors.white)),
        const SizedBox(height: 8),
        Text(tr(context, 'Signed in securely and your shift has started. New delivery requests will appear on your dashboard.'),
            textAlign: start ? TextAlign.start : TextAlign.center, style: authBodyStyle.copyWith(color: AppColors.slate400)),
      ];

  /// Verification pills — Wrap, so they flow onto a 2nd line on narrow screens.
  Widget _pills(BuildContext context, {required bool start}) => Wrap(
        alignment: start ? WrapAlignment.start : WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final s in const ['Identity verified', 'Device trusted', 'GPS on'])
            DarkPill(
              padding: const EdgeInsets.fromLTRB(8, 6, 9, 6),
              children: [
                Icon(Icons.check_rounded, size: 13, color: AppColors.green400),
                const SizedBox(width: 5),
                Text(tr(context, s), style: AppText.caption.copyWith(color: const Color(0xFFE2E8F0), fontWeight: FontWeight.w600)),
              ],
            ),
        ],
      );

  List<Widget> _actions(BuildContext context) => [
        AuthCta(
          label: 'Go to Dashboard',
          onPressed: () => Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const DriverShell()),
            (_) => false,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr(context,
              AuthSession.rememberMe
                  ? 'Remember me is on · you’ll stay signed in on this device for 30 days'
                  : 'Remember me is off · you’ll be asked to sign in again next time'),
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: AppColors.slate400),
        ),
      ];

  // Phone / small tablet: stacked, CTA pinned to the bottom (scrolls when short).
  Widget _single(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AuthScroll(
            padding: const EdgeInsets.fromLTRB(24, 44, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._intro(context, start: false),
              const SizedBox(height: 20),
              _summary(context),
              const SizedBox(height: 20),
              _pills(context, start: false),
              const SizedBox(height: 20),
              const Spacer(),
              ..._actions(context),
            ]),
          ),
        ),
      );

  // Tablet ≥ 900: two columns, vertically centred, content ≤ 1120 dp.
  Widget _split(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final side = c.maxWidth >= 1200 ? (c.maxWidth - 1120) / 2 : 40.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(side, 32, side, 32),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 64),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  ..._intro(context, start: true),
                  const SizedBox(height: 24),
                  _pills(context, start: true),
                ]),
              ),
              const SizedBox(width: 48),
              SizedBox(
                width: (c.maxWidth * 0.42).clamp(420.0, 500.0).toDouble(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  _summary(context),
                  const SizedBox(height: 24),
                  ..._actions(context),
                ]),
              ),
            ]),
          ),
        );
      });

  Widget _summary(BuildContext context) {
    final v = Mock.vehicle();
    Widget row(IconData icon, String label, Widget value, {bool last = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: kNavyBorder))),
          child: Row(children: [
            Icon(icon, size: 18, color: AppColors.sky300),
            const SizedBox(width: 12),
            Text(tr(context, label), maxLines: 1, style: AppText.body.copyWith(color: AppColors.slate400, fontWeight: FontWeight.w500)),
            const SizedBox(width: 12),
            Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
          ]),
        );
    TextStyle val() => AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: kNavyRaised.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kNavyBorder),
      ),
      child: Column(children: [
        row(Icons.schedule_rounded, 'Shift', Text(Mock.shiftHours, style: val(), textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis)),
        row(Icons.place_outlined, 'Zone', Text('${Mock.zone} · Chamkarmon', style: val(), textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis)),
        row(Icons.two_wheeler_outlined, 'Vehicle',
            Text('${v.make} ${v.model} · ${v.plate}', style: val(), textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis)),
        row(
          Icons.near_me_outlined,
          'Status',
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: const Color(0x2650CD89), borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.green400, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(tr(context, 'ONLINE'),
                  style: AppText.overline.copyWith(color: AppColors.green400, fontWeight: FontWeight.w800, letterSpacing: AppText.khmer ? 0 : 0.8)),
            ]),
          ),
          last: true,
        ),
      ]),
    );
  }
}
