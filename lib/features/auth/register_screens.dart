import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/frame.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../profile/document_photo_screens.dart';
import 'auth_widgets.dart';
import 'register_state.dart';

/// Driver application — Figma R1 start → R2 personal info (R2b errors) →
/// R3 driver info → R4 documents → R5 submitted → R6 status.
///
/// Mock: uploads finish in ~1.5 s; the FIRST vehicle-registration photo comes
/// back "too blurry" (Retake works). After submitting, review always asks for
/// a new vehicle-registration photo on R6 until it's re-uploaded there.

RegisterState get _reg => RegisterState.instance;

void _saveAndExit(BuildContext context) {
  _reg.touch();
  showToast(context, 'Draft saved — continue anytime from “Apply to drive”', icon: Icons.save_outlined);
  Navigator.popUntil(context, (r) => r.isFirst);
}

void _toSignIn(BuildContext context) => Navigator.popUntil(context, (r) => r.isFirst);

/// "Take photo / Choose from gallery" card sheet → camera (or recent photos)
/// → check the photo. Two-sided cards ask for the back next. Returns the
/// photo kept, or null if the driver backed out at any step.
Future<DocShot?> _pickPhoto(BuildContext context, RegDoc d) async {
  final name = tr(context, d.name);
  final how = await showCardSheet<int>(
    context,
    builder: (ctx) {
      Widget action(int v, IconData icon, String label, String sub) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.bgCanvas,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.borderDefault)),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.pop(ctx, v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(children: [
                    IconTile(icon, fg: AppColors.actionPrimary, bg: AppColors.actionPrimarySubtle, size: 40, iconSize: 20, radius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T(label, style: AppText.bodyStrong),
                        const SizedBox(height: 2),
                        T(sub, style: AppText.caption),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
                  ]),
                ),
              ),
            ),
          );
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(
          name,
          subtitle: d.selfie ? 'Hold your ID next to your face' : (d.twoSided ? 'Photo of the front, then the back.' : 'Upload clear photos of each document.'),
          icon: d.selfie ? Icons.face_outlined : Icons.photo_camera_outlined,
          inline: true,
        ),
        const SizedBox(height: 16),
        action(0, Icons.photo_camera_outlined, 'Take photo', d.selfie ? 'Front camera with a face guide' : 'Camera with a card frame'),
        action(1, Icons.photo_library_outlined, 'Choose from gallery', 'Pick a photo you already took'),
        const SizedBox(height: 4),
        AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
      ]);
    },
  );
  if (how == null || !context.mounted) return null;
  Future<DocShot?> one({required bool front, String? title}) => how == 0
      ? takeDocPhoto(context, docName: d.name, front: front, selfie: d.selfie, title: title)
      : pickDocFromGallery(context, docName: d.name, front: front, selfie: d.selfie, title: title);
  final front = await one(front: true, title: d.selfie ? 'Selfie with your ID' : (d.twoSided ? 'Front side' : d.name));
  if (front == null || !d.twoSided || !context.mounted) return front;
  final back = await one(front: false, title: 'Back side');
  return back == null ? null : front;
}

/// Register steps 1–3: full-bleed canvas (no phone-column side bars on
/// tablets) with the header + form centred at [maxWidth]; SafeArea on all
/// edges (top for the header, bottom under the CTA).
Widget _regFrame({required Widget child, double maxWidth = Breakpoints.formMax}) => FullBleed(
      child: Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
          ),
        ),
      ),
    );

// ── Shared header: [<]  Step 1 of 3 / Title  [Save & exit] + 3-part progress ──
class _RegHeader extends StatelessWidget {
  const _RegHeader({required this.step, required this.title, required this.index});
  final String step, title;
  final int index;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(children: [
          Row(children: [
            SquareButton(icon: Icons.chevron_left_rounded, tooltip: 'Back', onTap: () => Navigator.maybePop(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(children: [
                Text(tr(context, step), style: AppText.caption.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
                Text(tr(context, title),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
              ]),
            ),
            const SizedBox(width: 8),
            // Bordered, tinted secondary control — one line, 36 dp tall.
            SizedBox(
              height: 36,
              child: OutlinedButton(
                onPressed: () => _saveAndExit(context),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.bgSubtle,
                  foregroundColor: AppColors.textPrimary,
                  side: BorderSide(color: AppColors.borderDefault),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(tr(context, 'Save & exit'),
                    maxLines: 1, softWrap: false, overflow: TextOverflow.fade,
                    style: AppText.label.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= index ? AppColors.actionPrimary : AppColors.borderDefault,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ]),
        ]),
      );
}

/// "(!) Fix 3 fields to continue" strip (R2b).
class _FixBanner extends StatelessWidget {
  const _FixBanner(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1 ? tr(context, 'Fix 1 field to continue') : trn(context, 'Fix {n} fields to continue', {'n': count}),
              style: AppText.label.copyWith(color: AppColors.dangerText, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      );
}

Future<String?> _pickFromList(BuildContext context, String title, List<String> options, String? current) =>
    showCardSheet<String>(
      context,
      scroll: true,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHeader(title),
        const SizedBox(height: 14),
        for (final o in options)
          OptionTile(
            label: o,
            selected: o == current,
            onTap: () => Navigator.pop(ctx, o),
          ),
      ]),
    );

// ══════════════════════════════════════════════════════════════════
// R1 · Start your application
// ══════════════════════════════════════════════════════════════════
class RegisterStartScreen extends StatelessWidget {
  const RegisterStartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final split = isTablet(context);
    // Whole window on tablets while this is the top route; later steps keep
    // the phone column. No close button — system / browser back returns.
    return FullBleed(
      child: Scaffold(
        backgroundColor: kNavy,
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Stack(children: [
            const Positioned(right: -120, top: -140, child: Glow(color: kGlowRed, size: 380)),
            const Positioned(left: -190, top: 150, child: Glow(color: kGlowBlue, size: 300, opacity: 0.7)),
            SafeArea(
              bottom: false,
              child: split ? _tablet(context, bottomInset) : _phone(context, bottomInset),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Dark hero (logo lockup + overline + headline + description) ──
  Widget _hero(BuildContext context, {bool tablet = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        // Logo only — top-right close removed.
        const SizedBox(height: 40, child: Align(alignment: Alignment.centerLeft, child: DriverLogoLockup())),
        SizedBox(height: tablet ? 32 : 22),
        Text(tr(context, 'BECOME A RED ANT DRIVER'),
            style: AppText.overline.copyWith(color: AppColors.sky300, letterSpacing: AppText.khmer ? 0 : 1.4)),
        const SizedBox(height: 8),
        Text(tr(context, 'Drive on your schedule. Get paid every week.'),
            style: AppText.h1.copyWith(color: Colors.white, fontSize: tablet ? 36 : 28, height: 1.2)),
        const SizedBox(height: 10),
        Text(tr(context, 'Deliver food and parcels across Phnom Penh by motorbike, tuk-tuk or car.'),
            style: AppText.bodyLarge.copyWith(color: AppColors.slate400)),
      ]);

  // ── Card body: benefits, checklist, CTA, sign-in link ──
  List<Widget> _body(BuildContext context, {required bool tablet}) => [
        _features(context),
        const SizedBox(height: 14),
        _needs(context),
        const SizedBox(height: 20),
        if (!tablet) const Spacer(),
        ListenableBuilder(
          listenable: _reg,
          builder: (context, _) => AuthCta(
            label: _reg.hasDraft ? 'Continue your application' : 'Start your application',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonalInfoScreen())),
          ),
        ),
        const SizedBox(height: 14),
        AuthLinkRow(text: 'Already a Red Ant driver?', link: 'Sign in', onTap: () => _toSignIn(context)),
      ];

  // Phone (< 600 dp): hero on top, white sheet below (CTA pinned to the
  // sheet bottom); scrolls when the screen is short.
  Widget _phone(BuildContext context, double bottomInset) => CustomScrollView(slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 44), child: _hero(context)),
            Expanded(
              child: Container(
                decoration: BoxDecoration(color: AppColors.bgCanvas, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
                padding: EdgeInsets.fromLTRB(MediaQuery.sizeOf(context).width < 380 ? 16 : 24, 24, MediaQuery.sizeOf(context).width < 380 ? 16 : 24, 24 + bottomInset),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(context, tablet: false)),
              ),
            ),
          ]),
        ),
      ]);

  // Tablet (≥ 600 dp): full-bleed navy; hero left, card (480–560 dp) right,
  // both vertically centred; scrolls when the window is short.
  Widget _tablet(BuildContext context, double bottomInset) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final cardW = (w * 0.48).clamp(480.0, 560.0).toDouble();
        final side = w >= 1200 ? (w - 1120) / 2 : 32.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(side, 24, side, 24 + bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 48 - bottomInset),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: _hero(context, tablet: true)),
              const SizedBox(width: 40),
              Container(
                width: cardW,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.bgCanvas,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.borderDefault),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 32, offset: Offset(0, 12))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _body(context, tablet: true)),
              ),
            ]),
          ),
        );
      });

  /// 3 benefit cards — equal widths/heights; text wraps (never clips) on 360 dp.
  Widget _features(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _feature(context, Icons.schedule_rounded, 'Flexible', 'Pick your shifts'),
          const SizedBox(width: 8),
          _feature(context, Icons.account_balance_wallet_outlined, 'Weekly pay', 'To ABA or Wing'),
          const SizedBox(width: 8),
          _feature(context, Icons.verified_user_outlined, 'Insured', 'Every trip'),
        ]),
      );

  Widget _feature(BuildContext context, IconData icon, String title, String sub) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.bgSubtle,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon, size: 32, iconSize: 16, radius: 9),
            const SizedBox(height: 10),
            Text(tr(context, title), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700), softWrap: true),
            const SizedBox(height: 2),
            Text(tr(context, sub), style: AppText.caption.copyWith(fontWeight: FontWeight.w400), softWrap: true),
          ]),
        ),
      );

  Widget _needs(BuildContext context) {
    final items = <(IconData, String)>[
      (Icons.credit_card_outlined, 'Khmer ID card or passport'),
      (Icons.description_outlined, 'Driving licence (A1 / A / B)'),
      (Icons.two_wheeler_outlined, 'Vehicle registration card'),
      (Icons.photo_camera_outlined, 'A clear selfie'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.bgCanvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(context, 'What you’ll need'), style: AppText.title.copyWith(fontWeight: FontWeight.w800))),
          Icon(Icons.schedule_rounded, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(tr(context, 'About 10 min'), style: AppText.caption.copyWith(fontSize: 13)),
        ]),
        const SizedBox(height: 10),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Icon(it.$1, size: 18, color: AppColors.textBody),
              const SizedBox(width: 12),
              Expanded(child: Text(tr(context, it.$2), style: AppText.body.copyWith(color: AppColors.textBody, fontSize: 15))),
            ]),
          ),
        const SizedBox(height: 6),
        Text(tr(context, 'You must be 18+ and own or rent a registered vehicle.'),
            style: AppText.caption.copyWith(color: AppColors.textDisabled, fontWeight: FontWeight.w400)),
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// R2 / R2b · Personal information — Step 1 of 3
// ══════════════════════════════════════════════════════════════════
class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  late final _nameEn = TextEditingController(text: _reg.nameEn);
  late final _nameKm = TextEditingController(text: _reg.nameKm);
  late final _phone = TextEditingController(text: _reg.phone);
  late final _email = TextEditingController(text: _reg.email);

  /// Errors show only after the first "Continue" (R2b), then update live.
  bool _showErrors = false;

  static const _genders = ['Male', 'Female', 'Prefer not to say'];
  static const _cities = ['Phnom Penh', 'Siem Reap', 'Battambang', 'Sihanoukville', 'Kampot', 'Kandal'];

  @override
  void dispose() {
    _nameEn.dispose();
    _nameKm.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _sync() {
    _reg
      ..nameEn = _nameEn.text.trim()
      ..nameKm = _nameKm.text.trim()
      ..phone = _phone.text
      ..email = _email.text.trim();
    setState(() {});
  }

  Map<String, String> get _errors {
    final e = <String, String>{};
    if (_reg.nameEn.isEmpty) e['en'] = 'Enter your full name';
    if (!RegExp('[ក-៿]').hasMatch(_reg.nameKm)) e['km'] = 'Enter your name in Khmer, as on your ID';
    final dob = _reg.dob;
    if (dob == null) {
      e['dob'] = 'Enter your date of birth';
    } else {
      final now = DateTime.now();
      final adult = DateTime(dob.year + 18, dob.month, dob.day);
      if (adult.isAfter(now)) e['dob'] = 'Must be 18 or older';
    }
    if (_reg.phone.trim().isEmpty) {
      e['phone'] = 'Enter your phone number';
    } else if (!validPhone(_reg.phone)) {
      e['phone'] = 'Enter a valid phone number';
    }
    if (_reg.email.isNotEmpty && !emailPattern.hasMatch(_reg.email)) e['email'] = 'Enter a valid email, e.g. name@gmail.com';
    if (_reg.city == null) e['city'] = 'Choose your city or province';
    return e;
  }

  void _continue() {
    _sync();
    if (_errors.isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverInfoScreen()));
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _reg.dob ?? DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(1940),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendar,
    );
    if (d != null) setState(() => _reg.dob = d);
  }

  @override
  Widget build(BuildContext context) {
    final err = _showErrors ? _errors : const <String, String>{};
    final two = isTwoColumn(context);
    return _regFrame(
      maxWidth: two ? 960 : Breakpoints.formMax,
      child: Column(children: [
          const _RegHeader(step: 'Step 1 of 3', title: 'Personal information', index: 0),
          Expanded(
            child: AuthScroll(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (err.isNotEmpty) _FixBanner(err.length) else Text(tr(context, 'Enter your details exactly as they appear on your ID.'), style: authBodyStyle),
                const SizedBox(height: 14),
                ..._pairs(two, [
                AuthField(
                  label: 'Full name (English)',
                  required: true,
                  controller: _nameEn,
                  hint: 'As on your ID',
                  icon: Icons.person_outline_rounded,
                  capitalization: TextCapitalization.words,
                  autofill: const [AutofillHints.name],
                  action: TextInputAction.next,
                  tone: err['en'] != null ? FieldTone.error : FieldTone.normal,
                  message: err['en'],
                  onChanged: (_) => _sync(),
                ),
                AuthField(
                  label: 'Full name (Khmer)',
                  required: true,
                  controller: _nameKm,
                  hint: 'ឈ្មោះជាភាសាខ្មែរ',
                  icon: Icons.person_outline_rounded,
                  action: TextInputAction.next,
                  tone: err['km'] != null ? FieldTone.error : FieldTone.normal,
                  message: err['km'],
                  onChanged: (_) => _sync(),
                ),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: PickerField(
                      label: 'Date of birth',
                      required: true,
                      icon: Icons.calendar_today_outlined,
                      chevron: false,
                      hint: 'DD / MM / YYYY',
                      value: _reg.dob == null ? null : dmySlash(_reg.dob!),
                      error: err['dob'],
                      onTap: _pickDob,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PickerField(
                      label: 'Gender',
                      hint: 'Select',
                      value: _reg.gender == null ? null : tr(context, _reg.gender!),
                      onTap: () async {
                        final g = await _pickFromList(context, 'Gender', _genders, _reg.gender);
                        if (g != null) setState(() => _reg.gender = g);
                      },
                    ),
                  ),
                ]),
                AuthField(
                  label: 'Phone number',
                  required: true,
                  controller: _phone,
                  hint: '12 345 678',
                  icon: Icons.phone_outlined,
                  keyboard: TextInputType.phone,
                  action: TextInputAction.next,
                  autofill: const [AutofillHints.telephoneNumberNational],
                  formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10), PhoneGroupFormatter()],
                  prefix: CountryCodePrefix(code: _reg.countryCode, onChanged: (c) => setState(() => _reg.countryCode = c)),
                  tone: err['phone'] != null ? FieldTone.error : FieldTone.normal,
                  message: err['phone'],
                  onChanged: (_) => _sync(),
                ),
                AuthField(
                  label: 'Email',
                  aside: 'Optional',
                  controller: _email,
                  hint: 'name@gmail.com',
                  icon: Icons.mail_outline_rounded,
                  keyboard: TextInputType.emailAddress,
                  autofill: const [AutofillHints.email],
                  action: TextInputAction.done,
                  tone: err['email'] != null ? FieldTone.error : FieldTone.normal,
                  message: err['email'],
                  onChanged: (_) => _sync(),
                ),
                PickerField(
                  label: 'City / Province',
                  required: true,
                  icon: Icons.place_outlined,
                  hint: 'Select',
                  value: _reg.city == null ? null : tr(context, _reg.city!),
                  error: err['city'],
                  onTap: () async {
                    final c = await _pickFromList(context, 'City / Province', _cities, _reg.city);
                    if (c != null) setState(() => _reg.city = c);
                  },
                ),
                ]),
                const SizedBox(height: 24),
                const Spacer(),
                AuthCta(label: 'Continue', onPressed: err.isNotEmpty ? null : _continue),
              ]),
            ),
          ),
        ]),
    );
  }

  /// Phone / small tablet: one field per row (14 dp gaps). ≥ 900 dp: two
  /// fields per row — DOB + Gender stays one paired cell.
  List<Widget> _pairs(bool two, List<Widget> fields) {
    final out = <Widget>[];
    final step = two ? 2 : 1;
    for (var i = 0; i < fields.length; i += step) {
      if (i > 0) out.add(const SizedBox(height: 14));
      if (!two) {
        out.add(fields[i]);
      } else {
        out.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: fields[i]),
          const SizedBox(width: 16),
          Expanded(child: i + 1 < fields.length ? fields[i + 1] : const SizedBox.shrink()),
        ]));
      }
    }
    return out;
  }
}

// ══════════════════════════════════════════════════════════════════
// R3 · Driver information — Step 2 of 3
// ══════════════════════════════════════════════════════════════════
class DriverInfoScreen extends StatefulWidget {
  const DriverInfoScreen({super.key});

  @override
  State<DriverInfoScreen> createState() => _DriverInfoScreenState();
}

class _DriverInfoScreenState extends State<DriverInfoScreen> {
  late final _plate = TextEditingController(text: _reg.plate);
  late final _brand = TextEditingController(text: _reg.brandModel);
  late final _licence = TextEditingController(text: _reg.licence);
  bool _showErrors = false;

  @override
  void dispose() {
    _plate.dispose();
    _brand.dispose();
    _licence.dispose();
    super.dispose();
  }

  void _sync() {
    _reg
      ..plate = _plate.text.trim()
      ..brandModel = _brand.text.trim()
      ..licence = _licence.text.trim();
    setState(() {});
  }

  Map<String, String> get _errors {
    final e = <String, String>{};
    if (_reg.vehicle == null) e['vehicle'] = 'Choose your vehicle type';
    if (_reg.plate.isEmpty) e['plate'] = 'Enter the plate number';
    if (_reg.brandModel.isEmpty) e['brand'] = 'Enter the brand and model';
    if (_reg.licence.isEmpty) e['licence'] = 'Enter your licence number';
    final exp = _reg.licenceExpiry;
    if (exp == null) {
      e['expiry'] = 'Choose the expiry date';
    } else if (exp.isBefore(DateTime.now())) {
      e['expiry'] = 'This licence has expired';
    }
    if (_reg.zones.isEmpty) e['zones'] = 'Pick at least 1 zone';
    return e;
  }

  void _continue() {
    _sync();
    if (_errors.isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterDocumentsScreen()));
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _reg.licenceExpiry ?? DateTime(now.year + 2, now.month, now.day),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 15),
    );
    if (d != null) setState(() => _reg.licenceExpiry = d);
  }

  void _toggleZone(String z) {
    setState(() {
      if (_reg.zones.contains(z)) {
        _reg.zones.remove(z);
      } else if (_reg.zones.length >= RegisterState.maxZones) {
        showToast(context, 'You can pick up to 3 zones', icon: Icons.info_outline_rounded);
      } else {
        _reg.zones.add(z);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final err = _showErrors ? _errors : const <String, String>{};
    final years = [for (var y = DateTime.now().year; y >= DateTime.now().year - 15; y--) '$y'];
    return _regFrame(
      child: Column(children: [
          const _RegHeader(step: 'Step 2 of 3', title: 'Driver information', index: 1),
          Expanded(
            child: AuthScroll(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (err.isNotEmpty) ...[_FixBanner(err.length), const SizedBox(height: 14)],
                const FieldLabel('Vehicle type', required: true),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _vehicle(context, VehicleKind.motorbike, Icons.two_wheeler_outlined, 'Motorbike', 'Food & parcels'),
                    const SizedBox(width: 10),
                    _vehicle(context, VehicleKind.tuktuk, Icons.local_shipping_outlined, 'Tuk-tuk', 'Bulky orders'),
                    const SizedBox(width: 10),
                    _vehicle(context, VehicleKind.car, Icons.directions_car_outlined, 'Car', 'Large & fragile'),
                  ]),
                ),
                FieldMessage(message: err['vehicle']),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: AuthField(
                      label: 'Plate number',
                      required: true,
                      controller: _plate,
                      hint: '1AB-2345',
                      icon: Icons.tag_rounded,
                      capitalization: TextCapitalization.characters,
                      action: TextInputAction.next,
                      tone: err['plate'] != null ? FieldTone.error : FieldTone.normal,
                      message: err['plate'],
                      onChanged: (_) => _sync(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PickerField(
                      label: 'Year',
                      hint: 'Select',
                      value: _reg.year?.toString(),
                      onTap: () async {
                        final y = await _pickFromList(context, 'Year', years, _reg.year?.toString());
                        if (y != null) setState(() => _reg.year = int.parse(y));
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                AuthField(
                  label: 'Brand & model',
                  required: true,
                  controller: _brand,
                  hint: 'e.g. Honda Click 125',
                  icon: Icons.two_wheeler_outlined,
                  capitalization: TextCapitalization.words,
                  action: TextInputAction.next,
                  tone: err['brand'] != null ? FieldTone.error : FieldTone.normal,
                  message: err['brand'],
                  onChanged: (_) => _sync(),
                ),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: AuthField(
                      label: 'Licence number',
                      required: true,
                      controller: _licence,
                      hint: 'As on your licence',
                      icon: Icons.credit_card_outlined,
                      capitalization: TextCapitalization.characters,
                      action: TextInputAction.done,
                      tone: err['licence'] != null ? FieldTone.error : FieldTone.normal,
                      message: err['licence'],
                      onChanged: (_) => _sync(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PickerField(
                      label: 'Licence expiry',
                      required: true,
                      icon: Icons.calendar_today_outlined,
                      chevron: false,
                      hint: 'DD/MM/YYYY',
                      value: _reg.licenceExpiry == null ? null : dmySlash(_reg.licenceExpiry!).replaceAll(' ', ''),
                      error: err['expiry'],
                      onTap: _pickExpiry,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                const FieldLabel('Preferred zones', aside: 'Pick up to 3'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final z in RegisterState.zoneOptions) _zoneChip(context, z),
                ]),
                FieldMessage(message: err['zones']),
                const SizedBox(height: 24),
                const Spacer(),
                Row(children: [
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: Material(
                      color: AppColors.bgCanvas,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: AppColors.borderDefault, width: 1.5),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.maybePop(context),
                        child: Tooltip(message: tr(context, 'Back'), child: Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: AuthCta(label: 'Continue', onPressed: err.isNotEmpty ? null : _continue)),
                ]),
              ]),
            ),
          ),
        ]),
    );
  }

  Widget _vehicle(BuildContext context, VehicleKind k, IconData icon, String title, String sub) {
    final on = _reg.vehicle == k;
    return Expanded(
      child: Material(
        color: on ? AppColors.actionPrimarySubtle : AppColors.bgCanvas,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: on ? AppColors.actionPrimary : AppColors.borderDefault, width: on ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _reg.vehicle = k),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 22, color: on ? AppColors.actionPrimary : AppColors.textBody),
                const Spacer(),
                if (on)
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(color: AppColors.actionPrimary, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  ),
              ]),
              const SizedBox(height: 8),
              Text(tr(context, title), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(tr(context, sub), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _zoneChip(BuildContext context, String z) {
    final on = _reg.zones.contains(z);
    final fg = on ? AppColors.bgCanvas : AppColors.textPrimary;
    return Material(
      color: on ? AppColors.bgEmphasis : AppColors.bgCanvas,
      shape: StadiumBorder(side: BorderSide(color: on ? AppColors.bgEmphasis : AppColors.borderDefault)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _toggleZone(z),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (on) ...[Icon(Icons.check_rounded, size: 14, color: fg), const SizedBox(width: 6)],
            Text(z, style: AppText.label.copyWith(color: fg)),
          ]),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// R4 · Document upload — Step 3 of 3
// ══════════════════════════════════════════════════════════════════
class RegisterDocumentsScreen extends StatefulWidget {
  const RegisterDocumentsScreen({super.key});

  @override
  State<RegisterDocumentsScreen> createState() => _RegisterDocumentsScreenState();
}

class _RegisterDocumentsScreenState extends State<RegisterDocumentsScreen> {
  bool _submitting = false;

  Future<void> _add(RegDoc d) async {
    final shot = await _pickPhoto(context, d);
    if (shot != null) _reg.upload(d, shot);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    _reg.submit();
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const ApplicationSubmittedScreen()), (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => _regFrame(
          child: Column(children: [
            const _RegHeader(step: 'Step 3 of 3', title: 'Documents', index: 2),
            Expanded(
              child: ListenableBuilder(
                listenable: _reg,
                builder: (context, _) => AuthScroll(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(tr(context, 'Upload clear photos of each document.'), style: authBodyStyle)),
                      const SizedBox(width: 8),
                      Text(trn(context, '{n} of {m}', {'n': _reg.requiredDone, 'm': _reg.requiredCount}), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 14),
                    for (final d in _reg.docs) ...[_DocCard(doc: d, onAdd: () => _add(d)), const SizedBox(height: 10)],
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(14)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(context, 'Tips for a quick approval'), style: AppText.label.copyWith(color: AppColors.info, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        for (final t in const [(Icons.wb_sunny_outlined, 'Good light, no glare or shadows'), (Icons.crop_free_rounded, 'All four corners inside the frame')])
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              Icon(t.$1, size: 14, color: AppColors.info),
                              const SizedBox(width: 8),
                              Expanded(child: Text(tr(context, t.$2), style: AppText.caption.copyWith(color: AppColors.infoText))),
                            ]),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    const Spacer(),
                    AuthCheckbox(
                      value: _reg.confirmed,
                      label: 'I confirm these documents are mine and agree to the Driver Terms and background check.',
                      labelWidget: richTemplate(
                        context,
                        'I confirm these documents are mine and agree to the {terms} and background check.',
                        {'terms': tr(context, 'Driver Terms')},
                        style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSecondary),
                        boldStyle: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textLink),
                      ),
                      onChanged: (v) {
                        _reg.confirmed = v;
                        _reg.touch();
                      },
                    ),
                    const SizedBox(height: 12),
                    AuthCta(
                      label: 'Submit application',
                      arrow: false,
                      loading: _submitting,
                      loadingLabel: 'Submitting…',
                      onPressed: _reg.docsReady && _reg.confirmed ? _submit : null,
                    ),
                  ]),
                ),
              ),
            ),
          ]),
      );
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.onAdd});
  final RegDoc doc;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final d = doc;
    final rejected = d.state == DocState.rejected;
    final empty = d.state == DocState.empty;
    final uploaded = d.state == DocState.uploaded;

    final shot = d.shot;
    final Widget thumb = shot != null && !empty
        ? Container(
            width: 52,
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: AppColors.bgMuted,
              border: rejected ? Border.all(color: AppColors.danger, width: 1.5) : null,
            ),
            padding: d.selfie ? EdgeInsets.zero : const EdgeInsets.all(3),
            child: Opacity(
              opacity: d.state == DocState.uploading ? 0.5 : 1,
              child: Center(child: DocImage(docName: d.name, shot: shot, selfie: d.selfie, fit: d.selfie)),
            ),
          )
        : Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: rejected ? AppColors.dangerBg : (uploaded ? null : AppColors.bgCanvas),
        gradient: uploaded ? LinearGradient(colors: [AppColors.borderStrong, AppColors.bgMuted], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
        border: uploaded || rejected ? null : Border.all(color: AppColors.borderDefault),
      ),
      child: Icon(d.icon, size: 22, color: rejected ? AppColors.danger : (uploaded ? AppColors.bgCanvas : AppColors.textBody)),
    );

    final Widget sub = switch (d.state) {
      DocState.uploaded => Text(tr(context, d.doneSub), style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13)),
      DocState.rejected => Text(tr(context, 'Photo too blurry — make sure all text is readable'),
          style: AppText.caption.copyWith(color: AppColors.danger, fontWeight: FontWeight.w400, fontSize: 13)),
      DocState.uploading => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(context, 'Uploading…'), style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: d.progress, minHeight: 5, backgroundColor: AppColors.borderDefault, color: AppColors.actionPrimary),
          ),
        ]),
      DocState.empty => Text(tr(context, d.hint), style: AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: 13)),
    };

    final Widget trailing = switch (d.state) {
      DocState.uploaded => Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
        ),
      DocState.uploading => Text('${(d.progress * 100).round()}%', style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
      DocState.rejected => _SmallButton(label: 'Retake', icon: Icons.refresh_rounded, fg: AppColors.danger, bg: AppColors.dangerBg, onTap: onAdd),
      DocState.empty => _SmallButton(label: 'Add', icon: Icons.photo_camera_outlined, fg: AppColors.bgCanvas, bg: AppColors.bgEmphasis, onTap: onAdd),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: empty ? AppColors.bgSubtle : AppColors.bgCanvas,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: rejected ? AppColors.danger : (empty ? AppColors.borderStrong : AppColors.borderDefault),
          width: rejected ? 1.5 : 1,
        ),
      ),
      child: Row(children: [
        thumb,
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, d.name), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 2),
            sub,
          ]),
        ),
        const SizedBox(width: 10),
        trailing,
      ]),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.icon, required this.fg, required this.bg, required this.onTap});
  final String label;
  final IconData icon;
  final Color fg, bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Text(tr(context, label), style: AppText.label.copyWith(color: fg, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════════════
// Timeline (R5, R6)
// ══════════════════════════════════════════════════════════════════
enum _Step { done, current, error, pending }

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({required this.state, required this.n, required this.title, required this.sub, this.extra, this.last = false, this.lineDone = false});
  final _Step state;
  final int n;
  final String title, sub;
  final Widget? extra;
  final bool last, lineDone;

  @override
  Widget build(BuildContext context) {
    final Widget dot = switch (state) {
      _Step.done => Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
        ),
      _Step.error => Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
          child: const Icon(Icons.priority_high_rounded, size: 17, color: Colors.white),
        ),
      _Step.current => Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.warningBg,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.warning, width: 2),
          ),
          child: Container(width: 10, height: 10, decoration: BoxDecoration(color: AppColors.warning, shape: BoxShape.circle)),
        ),
      _Step.pending => Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.bgCanvas, shape: BoxShape.circle, border: Border.all(color: AppColors.borderStrong, width: 1.5)),
          child: Text('$n', style: AppText.caption.copyWith(color: AppColors.textDisabled, fontWeight: FontWeight.w700)),
        ),
    };
    final muted = state == _Step.pending;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          dot,
          if (!last) Expanded(child: Container(width: 2, color: lineDone ? AppColors.success : AppColors.borderDefault)),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 3, bottom: last ? 0 : 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(context, title),
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, fontSize: 15, color: muted ? AppColors.textDisabled : AppColors.textPrimary)),
              const SizedBox(height: 2),
              Text(sub, style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: muted ? AppColors.textDisabled : AppColors.textSecondary)),
              if (extra != null) ...[const SizedBox(height: 8), extra!],
            ]),
          ),
        ),
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// R5 · Application submitted
// ══════════════════════════════════════════════════════════════════
class ApplicationSubmittedScreen extends StatelessWidget {
  const ApplicationSubmittedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final first = _reg.nameEn.split(' ').first;
    final at = _reg.submittedAt ?? DateTime.now();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _toSignIn(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: AuthScroll(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: SuccessBadge(ring: AppColors.actionPrimarySubtle, disc: AppColors.actionPrimary, icon: Icons.send_outlined)),
              const SizedBox(height: 18),
              AuthHeading(
                'Application submitted!',
                center: true,
                bodyWidget: Text(
                  trn(context, 'Thanks, {name}. Our team will review your documents and get back to you within 1–2 working days.',
                      {'name': first.isEmpty ? tr(context, 'driver') : first}),
                  textAlign: TextAlign.center,
                  style: authBodyStyle,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderDefault),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(context, 'APPLICATION ID'), style: AppText.overline.copyWith(color: AppColors.textSecondary, letterSpacing: AppText.khmer ? 0 : 1)),
                      const SizedBox(height: 4),
                      Text(_reg.appId, style: mono(16, weight: FontWeight.w600)),
                    ]),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _reg.appId));
                      showToast(context, 'Application ID copied', icon: Icons.copy_rounded);
                    },
                    icon: Icon(Icons.copy_rounded, size: 16, color: AppColors.textLink),
                    label: Text(tr(context, 'Copy'), style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              Text(tr(context, 'What happens next'), style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              _TimelineStep(state: _Step.done, n: 1, title: 'Application received', sub: trn(context, 'Today, {t}', {'t': hhmm(at)}), lineDone: true),
              _TimelineStep(state: _Step.current, n: 2, title: 'Document review', sub: tr(context, 'Usually 1–2 working days')),
              _TimelineStep(state: _Step.pending, n: 3, title: 'Orientation session', sub: tr(context, '30-min online or at the Toul Kork hub')),
              _TimelineStep(
                  state: _Step.pending, n: 4, title: 'Get your gear & go online', sub: tr(context, 'Pick up your helmet box and start earning'), last: true),
              const SizedBox(height: 18),
              const Spacer(),
              const AuthAlert('We’ll notify you by SMS and in the app at each step.', icon: Icons.notifications_none_rounded),
              const SizedBox(height: 14),
              AuthCta(
                label: 'Check application status',
                onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ApplicationStatusScreen())),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// R6 · Application status
// ══════════════════════════════════════════════════════════════════
class ApplicationStatusScreen extends StatefulWidget {
  const ApplicationStatusScreen({super.key});

  @override
  State<ApplicationStatusScreen> createState() => _ApplicationStatusScreenState();
}

class _ApplicationStatusScreenState extends State<ApplicationStatusScreen> {
  bool _uploading = false;
  Timer? _tick;
  bool _shownCleared = false;

  @override
  void initState() {
    super.initState();
    // Refresh while the (mock) background check runs.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _reg.docsApprovedAt == null || _shownCleared) return;
      _shownCleared = _reg.checkCleared;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// [from] + [n] working days (Mon–Fri).
  static DateTime _addWorkingDays(DateTime from, int n) {
    var d = from;
    while (n > 0) {
      d = d.add(const Duration(days: 1));
      if (d.weekday <= DateTime.friday) n--;
    }
    return d;
  }

  Future<void> _book() async {
    final now = DateTime.now();
    final day1 = _addWorkingDays(now, 1), day2 = _addWorkingDays(now, 2);
    final slots = [
      DateTime(day1.year, day1.month, day1.day, 10),
      DateTime(day1.year, day1.month, day1.day, 14),
      DateTime(day2.year, day2.month, day2.day, 10),
    ];
    var pick = _reg.orientationAt == null ? 0 : slots.indexWhere((x) => x == _reg.orientationAt).clamp(0, 2);
    final ok = await showCardSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHeader('Book orientation', subtitle: 'A 30-min session: app tour, safety and your Red Ant bag.', icon: Icons.event_available_outlined, inline: true),
          const SizedBox(height: 14),
          for (final (i, t) in slots.indexed)
            OptionTile(
              label: '${dm(t)} · ${hhmm(t)}',
              sub: RegisterState.orientationPlace,
              icon: Icons.event_outlined,
              selected: i == pick,
              onTap: () => set(() => pick = i),
            ),
          const SizedBox(height: 6),
          AppButton(label: 'Confirm booking', onPressed: () => Navigator.pop(ctx, true)),
        ]),
      ),
    );
    if (ok != true || !mounted) return;
    _reg.orientationAt = slots[pick];
    _reg.touch();
    setState(() {});
    showToast(context, 'Orientation booked — we sent the details by SMS', icon: Icons.event_available_outlined);
  }

  Future<void> _reupload() async {
    final doc = _reg.docs.firstWhere((d) => d.name == 'Vehicle registration');
    final shot = await _pickPhoto(context, doc);
    if (shot == null) return;
    doc.shot = shot;
    setState(() => _uploading = true);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    for (final d in _reg.docs) {
      if (d.name == 'Vehicle registration') d.state = DocState.uploaded;
    }
    _reg.needsReupload = false;
    _reg.docsApprovedAt = DateTime.now();
    _reg.touch();
    setState(() => _uploading = false);
    showToast(context, 'New photo uploaded — review continues');
  }

  @override
  Widget build(BuildContext context) {
    final action = _reg.needsReupload;
    final at = _reg.submittedAt ?? DateTime.now();
    final cleared = !action && _reg.checkCleared;
    final booked = cleared ? _reg.orientationAt : null;
    final stepsDone = action ? 1 : (cleared ? 3 : 2);
    // Background check: 1–2 working days after the documents are approved.
    final est = _addWorkingDays(_reg.docsApprovedAt ?? at, 2);
    const amber = Color(0xFFF59E0B);
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Row(children: [
              SquareButton(icon: Icons.chevron_left_rounded, tooltip: 'Back', filled: false, onTap: () => _toSignIn(context)),
              Expanded(
                child: Text(tr(context, 'Application status'),
                    textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title.copyWith(fontWeight: FontWeight.w800)),
              ),
              SquareButton(icon: Icons.help_outline_rounded, tooltip: 'Help', onTap: () => showDriverSupport(context)),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              // Status card (dark navy → amber, same in both modes).
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(colors: [kNavy, kNavy, Color(0xFFD97706)], stops: [0, 0.5, 1]),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_reg.appId, style: mono(12, color: AppColors.slate400)),
                        const SizedBox(height: 4),
                        Text(
                            tr(context, !cleared ? 'Under review' : (booked == null ? 'Book your orientation' : 'Orientation booked')),
                            style: AppText.h2.copyWith(color: Colors.white)),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xCC3A2306), borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 7, height: 7, decoration: const BoxDecoration(color: amber, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(tr(context, 'IN PROGRESS'),
                            style: AppText.overline.copyWith(color: const Color(0xFFFBBF24), letterSpacing: AppText.khmer ? 0 : 0.6)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(value: stepsDone / 4, minHeight: 6, backgroundColor: kNavyBorder, color: amber),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: Text(trn(context, '{n} of 4 steps complete', {'n': stepsDone}),
                          style: AppText.caption.copyWith(color: AppColors.slate400)),
                    ),
                    Text(
                        booked != null
                            ? '${dm(booked)} · ${hhmm(booked)}'
                            : cleared
                                ? tr(context, 'Background check cleared')
                                : trn(context, 'Est. {d}', {'d': dm(est)}),
                        style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              if (action) ...[
                AppCard(
                  borderColor: AppColors.danger,
                  borderWidth: 1.5,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.error_outline_rounded, size: 18, color: AppColors.danger),
                      const SizedBox(width: 8),
                      Text(tr(context, 'Action needed'), style: AppText.bodyStrong.copyWith(color: AppColors.danger, fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 8),
                    Text(tr(context, 'Your vehicle registration photo is blurry. Upload a new one to keep your application moving.'),
                        style: AppText.body.copyWith(color: AppColors.textBody)),
                    const SizedBox(height: 12),
                    AppButton(
                      label: 'Re-upload document',
                      icon: Icons.upload_rounded,
                      size: ButtonSize.medium,
                      expand: false,
                      loading: _uploading,
                      onPressed: _reupload,
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
              ],
              AppCard(
                child: Column(children: [
                  _TimelineStep(
                    state: _Step.done,
                    n: 1,
                    title: 'Application received',
                    sub: '${dmy(at)}, ${hhmm(at)}',
                    lineDone: true,
                  ),
                  _TimelineStep(
                    state: action ? _Step.error : _Step.done,
                    n: 2,
                    title: 'Document review',
                    sub: action ? tr(context, '3 of 4 approved · 1 needs a new photo') : tr(context, '4 of 4 documents approved'),
                    lineDone: !action,
                    extra: Wrap(spacing: 6, runSpacing: 6, children: [
                      Pill.success('ID CARD', dot: true),
                      Pill.success('LICENCE', dot: true),
                      if (action) Pill.danger('VEHICLE REG.', dot: true) else Pill.success('VEHICLE REG.', dot: true),
                      Pill.success('SELFIE', dot: true),
                    ]),
                  ),
                  _TimelineStep(
                    state: action ? _Step.pending : (cleared ? _Step.done : _Step.current),
                    n: 3,
                    title: 'Background check',
                    lineDone: cleared,
                    sub: action
                        ? tr(context, 'Starts when all documents are approved')
                        : cleared
                            ? tr(context, 'Cleared · no issues found')
                            : tr(context, 'In progress · usually 1–2 working days'),
                    extra: !action && !cleared
                        ? Text(trn(context, 'Demo: clears in {s} s', {'s': _reg.checkSecondsLeft}),
                            style: AppText.caption.copyWith(color: AppColors.textDisabled, fontSize: 11))
                        : null,
                  ),
                  _TimelineStep(
                    state: cleared ? _Step.current : _Step.pending,
                    n: 4,
                    title: 'Orientation & activation',
                    sub: booked != null
                        ? trn(context, 'Booked · {when} · {place}', {'when': '${dm(booked)}, ${hhmm(booked)}', 'place': RegisterState.orientationPlace})
                        : tr(context, 'Book a 30-min session, then go online'),
                    extra: cleared
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: AppButton(
                              label: booked == null ? 'Book orientation' : 'Change time',
                              icon: Icons.event_available_outlined,
                              type: booked == null ? ButtonType.primary : ButtonType.secondary,
                              size: ButtonSize.medium,
                              expand: false,
                              onPressed: _book,
                            ),
                          )
                        : null,
                    last: true,
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              AppCard(
                onTap: () => showDriverSupport(context),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  IconTile(Icons.headset_mic_outlined, fg: AppColors.textPrimary, bg: AppColors.bgMuted, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(context, 'Questions about your application?'), style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)),
                      Text(tr(context, 'Driver onboarding · 8:00–20:00 daily'), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppColors.textDisabled),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
