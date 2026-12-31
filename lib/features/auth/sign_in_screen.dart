import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/frame.dart';
import '../../core/utils/responsive.dart';
import '../../data/app_settings.dart';
import '../../data/mock_data.dart';
import 'auth_widgets.dart';
import 'forgot_password_screens.dart';
import 'register_screens.dart';
import 'register_state.dart';
import 'security_screens.dart';
import 'driver_session.dart';
import '../../data/driver_account.dart';

/// Driver sign in — Figma 01 (default · email), 02 (filled · phone),
/// 03 (wrong password), 04 (verifying). Fields always open empty.
/// < 600 dp: dark hero + white sheet. 600–799: hero stacked over a centred
/// card. ≥ 800: full-bleed split — hero, chips, note left (top-aligned with)
/// the 460–520 dp card right.
///
/// Mock rules: any valid email / 8–10 digit phone + password ≥ 6 chars signs
/// in. Password `wrong` (or shorter than 6) → 03; 5 wrong tries → 06 locked.
/// New device → 05 code; then FI5 (once) → 07.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  /// Two columns from 800 dp: the hero keeps ≥ ~260 dp beside the
  /// 460–520 dp card. 600–799 dp stacks the hero over a centred card.
  static const _splitMin = 800.0;

  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  bool _usePhone = false;
  bool _remember = false;
  bool _loading = false;
  String _countryCode = '+855';

  String? _idError;
  String? _passwordError;

  /// Set after a wrong password (03 banner).
  bool _wrong = false;

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _phoneValid => validPhone(_phone.text);

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning, driver';
    if (h < 18) return 'Good afternoon, driver';
    return 'Good evening, driver';
  }

  String get _maskedEmail => _usePhone ? kMockEmailMasked : maskEmail(_email.text.trim());
  String get _maskedPhone => _usePhone ? maskPhone(_countryCode, _phone.text) : kMockPhoneMasked;

  bool _validate() {
    String? id;
    if (_usePhone) {
      if (_phone.text.trim().isEmpty) {
        id = 'Enter your phone number';
      } else if (!_phoneValid) {
        id = 'Enter a valid phone number';
      }
    } else {
      final e = _email.text.trim();
      if (e.isEmpty) {
        id = 'Enter your email address';
      } else if (!emailPattern.hasMatch(e)) {
        id = 'Enter a valid email address';
      }
    }
    final pw = _password.text.isEmpty ? 'Enter your password' : null;
    setState(() {
      _idError = id;
      _passwordError = pw;
      if (id != null || pw != null) _wrong = false;
    });
    return id == null && pw == null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (AuthSession.isLocked) {
      _openLocked();
      return;
    }
    // Lock-out expired → fresh set of attempts.
    if (AuthSession.lockedUntil != null) AuthSession.reset();
    if (!_validate()) return;

    setState(() {
      _loading = true;
      _wrong = false;
    });
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;

    final pw = _password.text;
    // Test accounts only accept their own password (RedAnt@2026).
    final testIdWrongPw = TestAccounts.isTestId(phone: _usePhone, id: _usePhone ? _phone.text : _email.text) && pw != TestAccounts.password;
    if (pw == 'wrong' || pw.length < 6 || testIdWrongPw) {
      AuthSession.failedAttempts++;
      if (AuthSession.failedAttempts >= AuthSession.maxAttempts) {
        AuthSession.lockedUntil = DateTime.now().add(AuthSession.lockDuration);
        setState(() {
          _loading = false;
          _wrong = false;
          _password.clear();
        });
        _openLocked();
        return;
      }
      setState(() {
        _loading = false;
        _wrong = true;
        _passwordError = 'Password doesn’t match this account';
      });
      return;
    }

    AuthSession.rememberMe = _remember;
    // Open this login's driver profile (a test account's own, else the demo driver).
    openDriverAccount(DriverAccounts.forLogin(phone: _usePhone, id: _usePhone ? _phone.text : _email.text));
    setState(() => _loading = false);

    // Device already verified, or a no-verification test account → straight in.
    if (AppSettings.instance.deviceTrusted ||
        TestAccounts.matches(phone: _usePhone, id: _usePhone ? _phone.text : _email.text, pw: pw)) {
      finishPasswordSignIn(context);
      return;
    }

    // First sign-in on this phone → new device check (05). The code goes to
    // the channel the driver signed in with: email → email, phone → SMS.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TwoStepScreen(maskedPhone: _maskedPhone, maskedEmail: _maskedEmail, viaEmail: !_usePhone),
      ),
    );
    if (mounted) setState(() => _password.clear());
  }

  void _openLocked() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => AccountLockedScreen(maskedEmail: _maskedEmail)));

  void _openForgot() => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotMethodScreen()));

  void _openApply() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterState.instance.submitted ? const ApplicationStatusScreen() : const RegisterStartScreen(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final compact = _wrong;
    // ≥ 800: two columns (hero left, 460–520 dp card right, top-aligned).
    // 600–799: hero stacked above a centred card. < 600: phone sheet.
    final w = MediaQuery.sizeOf(context).width;
    // Whole window (no 430 dp phone column) while this is the top route.
    return FullBleed(child: Scaffold(
      backgroundColor: kNavy,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(children: [
          // Glows behind the header (red top-right, blue left).
          const Positioned(right: -110, top: -140, child: Glow(color: kGlowRed, size: 360)),
          const Positioned(left: -170, top: 70, child: Glow(color: kGlowBlue, size: 330, opacity: 0.85)),
          SafeArea(
            bottom: false,
            child: w >= _splitMin
                ? _tabletLayout(context, compact, bottomInset)
                : w >= Breakpoints.tablet
                    ? _stackedLayout(context, compact, bottomInset)
                    : _phoneLayout(context, compact, bottomInset),
          ),
        ]),
      ),
    ));
  }

  // Phone (< 600 dp): hero on top, white sheet anchored to the bottom.
  Widget _phoneLayout(BuildContext context, bool compact, double bottomInset) => CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Spare height goes to the dark header so the sheet keeps
              // Figma's spacing (sheet overlaps the hero by 24).
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 250),
                  child: Align(alignment: Alignment.topLeft, child: _header(context, compact)),
                ),
              ),
              _sheet(context, bottomInset),
            ]),
          ),
        ],
      );

  // Tablet (≥ 600 dp): full-bleed navy; hero + chips + security note left,
  // the sign-in card (460–520 dp, all corners rounded) right, both centred.
  Widget _tabletLayout(BuildContext context, bool compact, double bottomInset) => LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final cardW = (w * 0.46).clamp(460.0, 520.0).toDouble();
          // 32 dp sides (24 on the smallest split widths), centred ≤ 1120.
          final side = w >= 1200 ? (w - 1120) / 2 : (w < 900 ? 24.0 : 32.0);
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(side, 32, side, 32 + bottomInset),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (c.maxHeight - 64 - bottomInset).clamp(0.0, double.infinity).toDouble()),
              // Outer row centres the pair vertically; inner row top-aligns
              // the hero with the card (CrossAxisAlignment.start).
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          _header(context, false, padded: false),
                          const SizedBox(height: 24),
                          _securityNote(onDark: true),
                        ]),
                      ),
                    ),
                    SizedBox(width: w < 900 ? 24 : 40),
                    SizedBox(width: cardW, child: _sheet(context, 0, card: true)),
                  ]),
                ),
              ]),
            ),
          );
        },
      );

  // Small tablets (600–899 dp): hero stacked above the card, one centred
  // column (≤ 560 dp), full-bleed navy behind.
  Widget _stackedLayout(BuildContext context, bool compact, double bottomInset) => LayoutBuilder(
        builder: (context, c) {
          // 32 dp below the note + the home-indicator inset. The group is
          // vertically centred when there's room, so the space under the note
          // matches the space above the hero; scrolls when the window is short.
          const top = 32.0;
          final bottom = 32.0 + bottomInset;
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(24, top, 24, bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (c.maxHeight - top - bottom).clamp(0.0, double.infinity).toDouble()),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _header(context, compact, padded: false),
                    const SizedBox(height: 24),
                    _sheet(context, 0, card: true),
                    const SizedBox(height: 20),
                    _securityNote(onDark: true, center: true),
                  ]),
                ),
              ),
            ),
          );
        },
      );

  /// "256-bit encrypted · 2-step verification on".
  Widget _securityNote({bool onDark = false, bool center = false}) => Row(
        mainAxisAlignment: onDark && !center ? MainAxisAlignment.start : MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.verified_user_outlined, size: 14, color: onDark ? AppColors.green400 : AppColors.success),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(tr(context, '256-bit encrypted · 2-step verification on'),
                textAlign: onDark && !center ? TextAlign.start : TextAlign.center,
                style: AppText.caption.copyWith(color: onDark ? AppColors.slate400 : AppColors.textSecondary)),
          ),
        ],
      );

  // ── Dark hero header ──
  Widget _header(BuildContext context, bool compact, {bool padded = true}) => Padding(
        padding: padded ? const EdgeInsets.fromLTRB(20, 10, 20, 20) : EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Logo takes the free space (scales down if tight); EN pill keeps its size.
          const Row(children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: DriverLogoLockup()),
              ),
            ),
            SizedBox(width: 12),
            LanguageSwitch(),
          ]),
          const SizedBox(height: 20),
          Text(tr(context, _greeting()), style: AppText.label.copyWith(color: AppColors.sky300)),
          const SizedBox(height: 6),
          Text(tr(context, 'Ready to hit the road?'), style: AppText.h1.copyWith(color: Colors.white)),
          const SizedBox(height: 6),
          Text(tr(context, 'Sign in to go online and start taking deliveries.'), style: AppText.body.copyWith(color: AppColors.slate400)),
          if (!compact) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              DarkPill(children: [
                Icon(Icons.schedule_rounded, size: 14, color: AppColors.sky300),
                const SizedBox(width: 6),
                Text(trn(context, 'Shift {h}', {'h': Mock.shiftHours}),
                    style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
              DarkPill(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.green400, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(trn(context, 'Zone · {z}', {'z': Mock.zone}),
                    style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
            ]),
          ],
        ]),
      );

  // ── White sheet ──
  /// [card]: tablet — all corners rounded, border + shadow, note moved to
  /// the hero column.
  Widget _sheet(BuildContext context, double bottomInset, {bool card = false}) {
    final enabled = !_loading;
    final attemptsLeft = AuthSession.maxAttempts - AuthSession.failedAttempts;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCanvas,
        borderRadius: card ? BorderRadius.circular(28) : const BorderRadius.vertical(top: Radius.circular(28)),
        border: card ? Border.all(color: AppColors.borderDefault) : null,
        boxShadow: card ? const [BoxShadow(color: Color(0x40000000), blurRadius: 32, offset: Offset(0, 12))] : null,
      ),
      // Phone: 24 + home-indicator inset at the bottom (the sheet is
      // anchored to the screen bottom; the view scrolls when short).
      padding: EdgeInsets.fromLTRB(24, card ? 28 : 24, 24, card ? 24 : 24 + bottomInset),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr(context, 'Driver Sign In'), style: AppText.h2.copyWith(fontWeight: FontWeight.w800, letterSpacing: AppText.khmer ? 0 : -0.3)),
        const SizedBox(height: 4),
        Text(tr(context, 'Use the account linked to your driver profile.'), style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w400)),
        const SizedBox(height: 14),
        AuthSegmented(
          phone: _usePhone,
          enabled: enabled,
          onChanged: (p) => setState(() {
            _usePhone = p;
            _idError = null;
            _wrong = false;
            _passwordError = null;
          }),
        ),
        if (_wrong) ...[
          const SizedBox(height: 14),
          AuthBanner(
            title: _usePhone ? 'Incorrect phone number or password' : 'Incorrect email or password',
            body: attemptsLeft == 1
                ? tr(context, '1 attempt left before your account is locked for 15 minutes.')
                : trn(context, '{n} attempts left before your account is locked for 15 minutes.', {'n': attemptsLeft}),
          ),
        ],
        const SizedBox(height: 14),
        if (_usePhone)
          AuthField(
            key: const ValueKey('phone'),
            label: 'Phone number',
            controller: _phone,
            hint: '12 345 678',
            icon: Icons.phone_outlined,
            keyboard: TextInputType.phone,
            enabled: enabled,
            action: TextInputAction.next,
            autofill: const [AutofillHints.telephoneNumberNational],
            formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10), PhoneGroupFormatter()],
            prefix: CountryCodePrefix(code: _countryCode, enabled: enabled, onChanged: (c) => setState(() => _countryCode = c)),
            tone: _idError != null ? FieldTone.error : (_phoneValid ? FieldTone.success : FieldTone.normal),
            trailing: _phoneValid && _idError == null ? Icon(Icons.check_rounded, size: 20, color: AppColors.success) : null,
            message: _idError,
            onChanged: (_) => setState(() {
              _idError = null;
              _wrong = false;
            }),
          )
        else
          AuthField(
            key: const ValueKey('email'),
            label: 'Email address',
            controller: _email,
            hint: 'driver@redant.app',
            icon: Icons.mail_outline_rounded,
            keyboard: TextInputType.emailAddress,
            enabled: enabled,
            action: TextInputAction.next,
            autofill: const [AutofillHints.email],
            tone: _idError != null ? FieldTone.error : FieldTone.normal,
            message: _idError,
            onChanged: (_) => setState(() {
              _idError = null;
              _wrong = false;
            }),
          ),
        const SizedBox(height: 14),
        AuthField(
          label: 'Password',
          controller: _password,
          hint: 'Enter your password',
          icon: Icons.lock_outline_rounded,
          password: true,
          enabled: enabled,
          action: TextInputAction.done,
          autofill: const [AutofillHints.password],
          tone: _passwordError != null ? FieldTone.error : FieldTone.normal,
          message: _passwordError,
          onChanged: (_) {
            if (_passwordError != null) setState(() => _passwordError = null);
          },
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: AuthCheckbox(value: _remember, enabled: enabled, label: 'Remember me', onChanged: (v) => setState(() => _remember = v)),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: enabled ? _openForgot : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(tr(context, 'Forgot password?'),
                  style: AppText.bodyStrong.copyWith(color: enabled ? AppColors.textLink : AppColors.textDisabled)),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        AuthCta(label: 'Sign In & Start Shift', loading: _loading, loadingLabel: 'Verifying credentials…', onPressed: _submit),
        const SizedBox(height: 16),
        AuthLinkRow(text: 'New to Red Ant?', link: 'Apply to drive', enabled: enabled, onTap: _openApply),
        if (!card) ...[
          const SizedBox(height: 10),
          _securityNote(),
          const SizedBox(height: 4),
        ],
      ]),
    );
  }
}
