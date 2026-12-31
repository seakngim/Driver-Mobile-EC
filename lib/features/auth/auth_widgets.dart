import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/red_ant_logo.dart';
import '../../data/app_settings.dart';
import '../profile/help_center_screens.dart' show openSupportChat, openSupportCall, openHelpCenter;

/// Shared pieces for the Driver auth screens (Figma 01–07, F1–F5, R1–R6, FI1–FI6).

// ── Mock session (front-end only) ─────────────────────────────────
/// Wrong-password counter, lock-out and Face ID state, kept in memory.
/// "Device trusted" and "Face ID enabled" live in [AppSettings].
/// Mock test accounts (no server) that sign straight in — no 2-step code —
/// as if this device were already verified. Any other email / phone still
/// gets the new-device check the first time. Not real accounts.
abstract final class TestAccounts {
  static const password = 'RedAnt@2026';
  static const emails = {'test.driver@redant.app', 'sokha.chan@redant.app'};

  /// Digits after +855 (leading 0 optional).
  static const phones = {'12345678', '98765432'};

  static bool matches({required bool phone, required String id, required String pw}) =>
      pw == password && isTestId(phone: phone, id: id);

  /// The email / phone belongs to a test account (whatever password was typed).
  static bool isTestId({required bool phone, required String id}) {
    if (phone) {
      final d = id.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0'), '');
      return phones.contains(d);
    }
    return emails.contains(id.trim().toLowerCase());
  }
}

class AuthSession {
  AuthSession._();
  static const maxAttempts = 5;
  static const lockDuration = Duration(minutes: 15);

  static int failedAttempts = 0;
  static DateTime? lockedUntil;

  /// "Remember me" of the last sign-in (07 footer).
  static bool rememberMe = false;

  static bool get isLocked => lockedUntil != null && DateTime.now().isBefore(lockedUntil!);

  static void reset() {
    failedAttempts = 0;
    lockedUntil = null;
  }

  /// A correct password unlocks everything again.
  static void passwordAccepted() {
    reset();
  }
}

/// Mock device / account details shown on the security screens.
const kMockDevice = 'Samsung Galaxy A54';
const kMockCity = 'Phnom Penh';
const kMockPhoneMasked = '+855 12 ••• 678';
const kMockEmailMasked = 's•••••@redant.app';

/// Dark hero surfaces are dark in BOTH light and dark mode (Figma), so they
/// use literal navy instead of the flipping tokens.
const kNavy = Color(0xFF0F172A);
const kNavyRaised = Color(0xFF1E293B);
const kNavyBorder = Color(0xFF334155);
const kGlowRed = Color(0xFFDC2626);
const kGlowBlue = Color(0xFF0EA5E9);
const kGlowGreen = Color(0xFF16A34A);

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// 42 → "00:42", 899 → "14:59".
String clock(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// 23 Sep 2026
String dmy(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// 23 Sep
String dm(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// 14 / 03 / 1996
String dmySlash(DateTime d) => '${d.day.toString().padLeft(2, '0')} / ${d.month.toString().padLeft(2, '0')} / ${d.year}';

/// National digits without the leading trunk 0.
String nationalDigits(String typed) {
  var d = typed.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('0')) d = d.substring(1);
  return d;
}

/// 8–10 digits as typed (a leading 0 is allowed).
bool validPhone(String typed) {
  final d = typed.replaceAll(RegExp(r'\D'), '');
  return d.length >= 8 && d.length <= 10;
}

/// "+855 12 ••• 678" from what the user typed (falls back to the mock number).
String maskPhone(String code, String typed) {
  final d = nationalDigits(typed);
  if (d.length < 6) return kMockPhoneMasked;
  return '$code ${d.substring(0, 2)} ••• ${d.substring(d.length - 3)}';
}

/// "s•••••@redant.app" from what the user typed.
String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at < 1) return kMockEmailMasked;
  return '${email[0]}•••••${email.substring(at)}';
}

final emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// Driver Support (signed out too): chat, call 1234 or help articles.
Future<void> showDriverSupport(BuildContext context, {String topic = 'Driver application'}) => showCardSheet<void>(
      context,
      builder: (ctx) {
        Widget row(IconData icon, String label, String sub, VoidCallback go) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.bgCanvas,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.borderDefault)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(ctx);
                    go();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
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
          SheetHeader('Driver Support', subtitle: 'Driver onboarding · 8:00–20:00 daily', icon: Icons.headset_mic_outlined, inline: true),
          const SizedBox(height: 16),
          row(Icons.chat_bubble_outline_rounded, 'Chat with us', 'Usually replies in 2 min', () => openSupportChat(context, topic: topic)),
          row(Icons.call_outlined, 'Call 1234', 'Free from any Cambodian number', () => openSupportCall(context)),
          row(Icons.menu_book_outlined, 'Help center', 'Answers to common questions', () => openHelpCenter(context)),
          const SizedBox(height: 4),
          AppButton(label: 'Close', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
        ]);
      },
    );

// ── Layout ────────────────────────────────────────────────────────
/// Full-height scroll body: children can use Spacer() to push the CTA down,
/// and the page still scrolls when the keyboard is up.
class AuthScroll extends StatelessWidget {
  const AuthScroll({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(24, 16, 24, 16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(padding: padding, child: child),
          ),
        ],
      );
}

/// Nav bar of the light auth screens: [back]  (Step pill)  [help].
class AuthNavBar extends StatelessWidget {
  const AuthNavBar({super.key, required this.step, this.onBack, this.showBack = true});
  final String step;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          if (showBack)
            SquareButton(icon: Icons.chevron_left_rounded, tooltip: 'Back', onTap: onBack ?? () => Navigator.maybePop(context))
          else
            const SizedBox(width: 40),
          const SizedBox(width: 8),
          Expanded(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: AppColors.actionPrimarySubtle, borderRadius: BorderRadius.circular(999)),
                child: Text(tr(context, step),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SquareButton(
            icon: Icons.help_outline_rounded,
            tooltip: 'Help',
            onTap: () => showToast(context, 'Driver Support is available 24/7 in the app', icon: Icons.support_agent_rounded),
          ),
        ]),
      );
}

/// 64×64 round tinted icon badge above the screen title.
class AuthIconBadge extends StatelessWidget {
  const AuthIconBadge(this.icon, {super.key, Color? fg, Color? bg, this.size = 64}) : _bg = bg, _fg = fg;
  final IconData icon;
  final Color? _bg;
  Color get bg => _bg ?? AppColors.actionPrimarySubtle;
  final Color? _fg;
  Color get fg => _fg ?? AppColors.actionPrimary;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: fg, size: size * 0.4),
      );
}

/// Title (26 extra-bold) + body (15 / 22 secondary).
class AuthHeading extends StatelessWidget {
  const AuthHeading(this.title, {super.key, this.body, this.bodyWidget, this.center = false, this.titleSize = 26});
  final String title;
  final String? body;
  final Widget? bodyWidget;
  final bool center;
  final double titleSize;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(tr(context, title),
              style: AppText.h1.copyWith(fontSize: titleSize), textAlign: center ? TextAlign.center : TextAlign.start),
          if (body != null || bodyWidget != null) const SizedBox(height: 8),
          if (body != null)
            Text(tr(context, body!), style: authBodyStyle, textAlign: center ? TextAlign.center : TextAlign.start),
          ?bodyWidget,
        ],
      );
}

TextStyle get authBodyStyle => AppText.bodyLarge.copyWith(color: AppColors.textSecondary, height: AppText.khmer ? 1.6 : 22 / 15);

/// Translates [template] and renders `{name}` slots in bold primary text:
/// "We sent a 6-digit code to **+855 12 ••• 678**."
Widget richTemplate(BuildContext context, String template, Map<String, String> args,
    {TextStyle? style, TextStyle? boldStyle, List<InlineSpan> trailing = const [], TextAlign textAlign = TextAlign.start}) {
  final base = style ?? authBodyStyle;
  final bold = boldStyle ?? base.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600);
  final text = tr(context, template);
  final spans = <InlineSpan>[];
  final re = RegExp(r'\{(\w+)\}');
  var last = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    spans.add(TextSpan(text: args[m.group(1)] ?? m.group(0), style: bold));
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  spans.addAll(trailing);
  return Text.rich(TextSpan(style: base, children: spans), textAlign: textAlign);
}

/// Primary CTA with the soft red drop shadow from the Figma Button.
class CtaShadow extends StatelessWidget {
  const CtaShadow({super.key, required this.child, this.on = true});
  final Widget child;
  final bool on;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: on ? const [BoxShadow(color: Color(0x4DDB2626), blurRadius: 22, offset: Offset(0, 10), spreadRadius: -6)] : null,
        ),
        child: child,
      );
}

/// "New to Red Ant? Apply to drive" style row: grey text + red link.
class AuthLinkRow extends StatelessWidget {
  const AuthLinkRow({super.key, required this.text, required this.link, required this.onTap, this.icon, this.size = 14, this.enabled = true});
  final String text, link;
  final VoidCallback onTap;
  final IconData? icon;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          if (icon != null) Icon(icon, size: 16, color: AppColors.textSecondary),
          Text(tr(context, text), style: AppText.body.copyWith(fontSize: size, color: AppColors.textSecondary)),
          InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(tr(context, link),
                  style: AppText.body.copyWith(
                      fontSize: size,
                      fontWeight: size >= 14 ? FontWeight.w700 : FontWeight.w600,
                      color: enabled ? AppColors.textLink : AppColors.textDisabled)),
            ),
          ),
        ],
      );
}

/// Inline info / tip banner (Figma Alert · Info).
class AuthAlert extends StatelessWidget {
  const AuthAlert(this.text, {super.key, this.icon = Icons.lock_outline_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 16, color: AppColors.info)),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(context, text), style: AppText.caption.copyWith(color: AppColors.infoText))),
        ]),
      );
}

/// Red (03 wrong password) or amber (FI4 Face ID locked) banner.
/// [title] is translated, [body] is already translated.
class AuthBanner extends StatelessWidget {
  const AuthBanner({super.key, required this.title, required this.body, this.warning = false, this.leading});
  final String title, body;
  final bool warning;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final bg = warning ? AppColors.warningBg : AppColors.dangerBg;
    final strong = warning ? AppColors.warningText : AppColors.dangerText;
    final soft = warning ? AppColors.warning : AppColors.danger;
    final border = warning
        ? (AppColors.dark ? const Color(0xFF78350F) : const Color(0xFFFDE68A))
        : (AppColors.dark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: leading ?? Icon(Icons.error_outline_rounded, size: 18, color: soft),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(context, title), style: AppText.label.copyWith(color: strong, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(body, style: AppText.caption.copyWith(color: soft, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }
}

/// Square red checkbox + label (Figma Checkbox).
class AuthCheckbox extends StatelessWidget {
  const AuthCheckbox({super.key, required this.value, required this.onChanged, required this.label, this.sub, this.enabled = true, this.labelWidget});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? sub;
  final bool enabled;

  /// Replaces the label text (rich text with a link).
  final Widget? labelWidget;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: enabled ? () => onChanged(!value) : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: sub == null && labelWidget == null ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: sub == null && labelWidget == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: value ? AppColors.actionPrimary : AppColors.bgCanvas,
                  borderRadius: BorderRadius.circular(6),
                  border: value ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
                ),
                child: value ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: labelWidget ??
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(tr(context, label),
                          style: sub == null ? AppText.body.copyWith(fontWeight: FontWeight.w500) : AppText.bodyStrong),
                      if (sub != null) ...[
                        const SizedBox(height: 2),
                        Text(tr(context, sub!), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
                      ],
                    ]),
              ),
            ],
          ),
        ),
      );
}

// ── Text field (Figma Text field: Default / Focus / Filled / Error / Success / Disabled) ──
enum FieldTone { normal, error, success }

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.icon,
    this.password = false,
    this.keyboard,
    this.tone = FieldTone.normal,
    this.message,
    this.helper,
    this.prefix,
    this.trailing,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.formatters,
    this.autofill,
    this.action,
    this.required = false,
    this.aside,
    this.capitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final IconData? icon;

  /// Obscured with an eye / eye-off toggle.
  final bool password;
  final TextInputType? keyboard;
  final FieldTone tone;

  /// Error / success line under the box (translated).
  final String? message;

  /// Grey helper under the box (translated).
  final String? helper;

  /// Widget before the input (country code picker).
  final Widget? prefix;
  final Widget? trailing;
  final bool enabled, autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofill;
  final TextInputAction? action;

  /// Red "*" after the label.
  final bool required;

  /// Grey text at the right of the label row ("Optional").
  final String? aside;
  final TextCapitalization capitalization;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  final _focus = FocusNode();
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus && widget.enabled;
    final error = widget.tone == FieldTone.error;
    final success = widget.tone == FieldTone.success;
    final hasText = widget.controller.text.isNotEmpty;

    final Color border = error
        ? AppColors.danger
        : focused
            ? AppColors.actionPrimary
            : success
                ? AppColors.success
                : AppColors.borderDefault;
    final double borderW = (error || focused) ? 1.5 : 1;
    final Color fill = !widget.enabled
        ? AppColors.bgMuted
        : error
            ? AppColors.dangerBg
            : (focused || hasText || success)
                ? AppColors.bgCanvas
                : AppColors.bgSubtle;
    final Color iconColor = !widget.enabled
        ? AppColors.textDisabled
        : (error || focused)
            ? AppColors.actionPrimary
            : AppColors.textPrimary;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(widget.label, required: widget.required, aside: widget.aside, enabled: widget.enabled),
      AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border, width: borderW),
          boxShadow: (focused || error) && widget.enabled ? const [BoxShadow(color: Color(0x24DB2626), spreadRadius: 4)] : null,
        ),
        child: Row(children: [
          if (widget.icon != null) ...[Icon(widget.icon, size: 20, color: iconColor), const SizedBox(width: 10)],
          ?widget.prefix,
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              autofocus: widget.autofocus,
              obscureText: widget.password && _hidden,
              obscuringCharacter: '•',
              keyboardType: widget.keyboard,
              textInputAction: widget.action,
              textCapitalization: widget.capitalization,
              inputFormatters: widget.formatters,
              autofillHints: widget.autofill,
              enableSuggestions: !widget.password,
              autocorrect: false,
              onChanged: (v) {
                setState(() {});
                widget.onChanged?.call(v);
              },
              onSubmitted: widget.onSubmitted,
              cursorColor: AppColors.actionPrimary,
              cursorWidth: 2,
              style: AppText.bodyLarge.copyWith(
                color: widget.enabled ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: FontWeight.w500,
                letterSpacing: widget.password && _hidden ? 2 : 0,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                hintText: widget.hint == null ? null : tr(context, widget.hint!),
                hintStyle: AppText.bodyLarge.copyWith(color: AppColors.textDisabled),
              ),
            ),
          ),
          if (widget.password)
            InkResponse(
              radius: 20,
              onTap: widget.enabled ? () => setState(() => _hidden = !_hidden) : null,
              child: Tooltip(
                message: tr(context, _hidden ? 'Show password' : 'Hide password'),
                child: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    size: 20, color: focused || error ? AppColors.textSecondary : AppColors.textPrimary),
              ),
            ),
          if (widget.trailing != null) ...[const SizedBox(width: 8), widget.trailing!],
        ]),
      ),
      FieldMessage(message: widget.message, helper: widget.helper, success: success),
    ]);
  }
}

/// "Full name (English) *                Optional"
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.required = false, this.aside, this.enabled = true});
  final String label;
  final bool required, enabled;
  final String? aside;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: tr(context, label)),
                if (required) TextSpan(text: ' *', style: TextStyle(color: AppColors.danger)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label.copyWith(color: enabled ? AppColors.textBody : AppColors.textDisabled),
            ),
          ),
          if (aside != null) Text(tr(context, aside!), style: AppText.caption.copyWith(color: AppColors.textDisabled, fontWeight: FontWeight.w400)),
        ]),
      );
}

/// Error (red, !) / success (green, ✓) line or grey helper under a field.
class FieldMessage extends StatelessWidget {
  const FieldMessage({super.key, this.message, this.helper, this.success = false});
  final String? message, helper;
  final bool success;

  @override
  Widget build(BuildContext context) {
    if (message != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(success ? Icons.check_rounded : Icons.error_outline_rounded, size: 14, color: success ? AppColors.success : AppColors.danger),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(tr(context, message!), style: AppText.caption.copyWith(color: success ? AppColors.success : AppColors.danger)),
          ),
        ]),
      );
    }
    if (helper != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(tr(context, helper!), style: AppText.caption.copyWith(fontWeight: FontWeight.w400)),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Tap-to-pick box styled like [AuthField] (date, gender, city, year).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onTap,
    this.icon,
    this.required = false,
    this.error,
    this.chevron = true,
  });
  final String label, hint;
  final String? value, error;
  final IconData? icon;
  final VoidCallback onTap;
  final bool required, chevron;

  @override
  Widget build(BuildContext context) {
    final err = error != null;
    final has = value != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(label, required: required),
      Material(
        color: err ? AppColors.dangerBg : (has ? AppColors.bgCanvas : AppColors.bgSubtle),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: err ? AppColors.danger : AppColors.borderDefault, width: err ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: err ? AppColors.actionPrimary : (has ? AppColors.textPrimary : AppColors.textDisabled)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(has ? value! : tr(context, hint),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyLarge.copyWith(
                          color: has ? AppColors.textPrimary : AppColors.textDisabled, fontWeight: has ? FontWeight.w500 : FontWeight.w400)),
                ),
                if (chevron) Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textSecondary),
              ]),
            ),
          ),
        ),
      ),
      FieldMessage(message: error),
    ]);
  }
}

/// "+855 ⌄ |" country-code prefix for phone fields. Tap opens a card sheet.
class CountryCodePrefix extends StatelessWidget {
  const CountryCodePrefix({super.key, required this.code, required this.onChanged, this.enabled = true});
  final String code;
  final ValueChanged<String> onChanged;
  final bool enabled;

  static const codes = [
    ('+855', 'Cambodia'),
    ('+66', 'Thailand'),
    ('+84', 'Vietnam'),
    ('+86', 'China'),
  ];

  Future<void> _pick(BuildContext context) async {
    final picked = await showCardSheet<String>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeader('Country code'),
        const SizedBox(height: 14),
        for (final c in codes)
          OptionTile(
            label: c.$2,
            sub: c.$1,
            selected: c.$1 == code,
            onTap: () => Navigator.pop(ctx, c.$1),
          ),
      ]),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: enabled ? () => _pick(context) : null,
        borderRadius: BorderRadius.circular(8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(code, style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textDisabled),
          const SizedBox(width: 8),
          Container(width: 1, height: 22, color: AppColors.borderDefault),
          const SizedBox(width: 10),
        ]),
      );
}

/// Email | Phone number segmented control (Figma Segmented).
class AuthSegmented extends StatelessWidget {
  const AuthSegmented({super.key, required this.phone, required this.onChanged, this.enabled = true});
  final bool phone;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  Widget _tab(BuildContext context, {required bool active, required IconData icon, required String label, required VoidCallback onTap}) {
    final fg = !enabled
        ? AppColors.textDisabled
        : active
            ? AppColors.textPrimary
            : AppColors.textSecondary;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 38,
          decoration: BoxDecoration(
            color: active ? AppColors.bgCanvas : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? const [
                    BoxShadow(color: Color(0x0F0F172A), blurRadius: 8, offset: Offset(0, 2)),
                    BoxShadow(color: Color(0x140F172A), blurRadius: 3, offset: Offset(0, 1)),
                  ]
                : null,
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: active && enabled ? AppColors.actionPrimary : (active ? AppColors.red400 : fg)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(tr(context, label), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(color: fg)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          _tab(context, active: !phone, icon: Icons.mail_outline_rounded, label: 'Email', onTap: () => onChanged(false)),
          const SizedBox(width: 4),
          _tab(context, active: phone, icon: Icons.phone_outlined, label: 'Phone number', onTap: () => onChanged(true)),
        ]),
      );
}

// ── Dark header bits ──────────────────────────────────────────────
/// Soft blurred colour blob (Figma "Glow").
class Glow extends StatelessWidget {
  const Glow({super.key, required this.color, required this.size, this.opacity = 0.9});
  final Color color;
  final double size, opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.55),
              color.withValues(alpha: 0),
            ], stops: const [0, 0.45, 1]),
          ),
        ),
      );
}

/// Dark pill on navy (language switch, shift chips, 07 badges).
class DarkPill extends StatelessWidget {
  const DarkPill({super.key, required this.children, this.padding = const EdgeInsets.fromLTRB(10, 6, 12, 6)});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: kNavyRaised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: kNavyBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
}

/// Red Ant tile + "RED ANT / DRIVER NETWORK" (brand lock-up, not translated).
class DriverLogoLockup extends StatelessWidget {
  const DriverLogoLockup({super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.brandLogo,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [BoxShadow(color: Color(0x66AB2126), blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)],
          ),
          child: const RedAntMark(height: 26.5, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('RED ANT', style: AppText.title.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 0.6, height: 1.2)),
          const SizedBox(height: 1),
          Text('DRIVER NETWORK',
              style: AppText.overline.copyWith(color: AppColors.sky300, fontSize: 9, letterSpacing: 1.6, height: 1.2, fontFamily: AppText.family)),
        ]),
      ]);
}

/// Header language picker: 🌐 EN ⌄ → English / ខ្មែរ / 中文.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  static String short(AppLanguage l) => switch (l) { AppLanguage.en => 'EN', AppLanguage.km => 'ខ្មែរ', AppLanguage.zh => '中文' };

  @override
  Widget build(BuildContext context) {
    final current = AppSettings.instance.language;
    return PopupMenuButton<AppLanguage>(
      tooltip: tr(context, 'Language'),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: AppColors.bgCanvas,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.borderDefault)),
      onSelected: AppSettings.instance.setLanguage,
      itemBuilder: (_) => [
        for (final l in AppLanguage.values)
          PopupMenuItem<AppLanguage>(
            value: l,
            height: 44,
            child: Row(children: [
              Expanded(
                child: Text(l.label, style: AppText.bodyStrong.copyWith(color: l == current ? AppColors.actionPrimary : AppColors.textPrimary)),
              ),
              if (l == current) Icon(Icons.check_rounded, size: 18, color: AppColors.actionPrimary),
            ]),
          ),
      ],
      child: DarkPill(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        children: [
          Icon(Icons.language_rounded, size: 14, color: AppColors.sky300),
          const SizedBox(width: 6),
          Text(short(current), style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: AppColors.slate400),
        ],
      ),
    );
  }
}

/// 112 success badge: light ring + green disc + check.
class SuccessBadge extends StatelessWidget {
  const SuccessBadge({super.key, Color? ring, this.icon = Icons.check_rounded, Color? disc}) : _ring = ring, _disc = disc;
  final Color? _ring;
  Color get ring => _ring ?? AppColors.successBg;
  final Color? _disc;
  Color get disc => _disc ?? AppColors.success;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 112,
        height: 112,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: disc,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: disc.withValues(alpha: 0.5), blurRadius: 30, offset: const Offset(0, 10), spreadRadius: -6)],
          ),
          child: Icon(icon, size: 42, color: Colors.white),
        ),
      );
}

/// Primary CTA of the auth screens: red with drop shadow, optional trailing
/// arrow, and a "spinner + label" loading state (04 "Verifying credentials…").
class AuthCta extends StatelessWidget {
  const AuthCta({super.key, required this.label, this.onPressed, this.loading = false, this.loadingLabel, this.arrow = true, this.icon});
  final String label;
  final String? loadingLabel;
  final VoidCallback? onPressed;
  final bool loading, arrow;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Container(
        height: 54,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.actionPrimary, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(tr(context, loadingLabel ?? label),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.button.copyWith(color: Colors.white)),
          ),
        ]),
      );
    }
    return CtaShadow(
      on: onPressed != null,
      child: SizedBox(
        height: 54,
        child: AppButton(label: label, onPressed: onPressed, icon: icon, trailingIcon: arrow ? Icons.arrow_forward_rounded : null),
      ),
    );
  }
}

/// Outlined 54-high button with a custom leading widget (Face ID button).
class OutlineCta extends StatelessWidget {
  const OutlineCta({super.key, required this.label, required this.leading, this.onPressed});
  final String label;
  final Widget leading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return Material(
      color: AppColors.bgCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.borderDefault, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            leading,
            const SizedBox(width: 10),
            Flexible(
              child: Text(tr(context, label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.button.copyWith(color: on ? AppColors.textPrimary : AppColors.textDisabled)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Shows a national number as "12 345 678" while typing (digits only).
class PhoneGroupFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = newValue.text.replaceAll(RegExp(r'\D'), '');
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 2 || i == 5) b.write(' ');
      b.write(d[i]);
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
