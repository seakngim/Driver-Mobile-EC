import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/skeleton.dart';
import 'profile_state.dart';
import '../../data/mock_data.dart';

/// Shared building blocks for the Profile module (Figma "Menu item",
/// "Alert", setting toggles, mock portraits).

/// Small uppercase group label: ACCOUNT / PREFERENCES … (translated).
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 8),
        child: Text(tr(context, text).toUpperCase(),
            style: AppText.overline.copyWith(color: AppColors.textDisabled, letterSpacing: AppText.khmer ? 0 : 1.2)),
      );
}

/// White rounded card holding rows separated by 1px dividers.
class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.children, this.radius = 18});
  final List<Widget> children;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.bgCanvas,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: AppColors.borderDefault),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppColors.borderDefault),
            c,
          ],
        ]),
      );
}

/// Figma "Menu item": icon tile · label · spacer · value / badge · chevron.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
    this.value,
    this.translateValue = true,
    this.badge,
    this.trailing,
    this.onTap,
    this.sub,
  });
  final IconData icon;
  final String label;
  final String? value, sub;
  final bool translateValue;
  final Widget? badge, trailing;
  final Color fg, bg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.bgCanvas,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              IconTile(icon, fg: fg, bg: bg, size: 36, iconSize: 18, radius: 10),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(context, label), style: AppText.bodyStrong.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (sub != null) Text(tr(context, sub!), style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                // Value sits flush against the chevron (a Flexible here would
                // take half the row and leave a gap before the chevron).
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(translateValue ? tr(context, value!) : value!,
                      style: AppText.label.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
              if (badge != null) ...[const SizedBox(width: 8), badge!],
              if (trailing != null)
                trailing!
              else if (onTap != null) ...[
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textDisabled),
              ],
            ]),
          ),
        ),
      );
}

/// Green iOS-style toggle used on P1 / P5.
class ProfileToggle extends StatelessWidget {
  const ProfileToggle({super.key, required this.value, this.onChanged, this.locked = false});
  final bool value, locked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: locked ? 0.5 : 1,
        child: Switch(
          value: value,
          onChanged: locked ? (_) {} : onChanged,
          thumbColor: const WidgetStatePropertyAll(Colors.white),
          trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.success : AppColors.borderStrong),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      );
}

enum AlertTone { info, warning, success, danger }

/// Figma "Alert": tinted inline banner with icon + text (translated).
class InfoAlert extends StatelessWidget {
  const InfoAlert(this.text, {super.key, this.tone = AlertTone.info, this.icon, this.args});
  final String text;
  final AlertTone tone;
  final IconData? icon;
  final Map<String, Object>? args;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData ic) = switch (tone) {
      AlertTone.info => (AppColors.info, AppColors.infoBg, Icons.info_outline_rounded),
      AlertTone.warning => (AppColors.warning, AppColors.warningBg, Icons.error_outline_rounded),
      AlertTone.success => (AppColors.success, AppColors.successBg, Icons.check_circle_outline_rounded),
      AlertTone.danger => (AppColors.danger, AppColors.dangerBg, Icons.error_outline_rounded),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon ?? ic, size: 16, color: fg)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(args == null ? tr(context, text) : trn(context, text, args!),
              style: AppText.caption.copyWith(color: fg, fontSize: 12.5, height: AppText.khmer ? 1.6 : 1.4)),
        ),
      ]),
    );
  }
}

/// Label ··· value row (vehicle details, document fields).
class KvRow extends StatelessWidget {
  const KvRow(this.label, this.value, {super.key, this.translateValue = false});
  final String label, value;
  final bool translateValue;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Label and value share the row; both wrap to 2 lines, never overflow.
          Flexible(
            child: Text(tr(context, label), maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(translateValue ? tr(context, value) : value,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right, style: AppText.bodyStrong.copyWith(color: AppColors.textPrimary)),
          ),
        ]),
      );
}

/// Tappable field that looks like [AppTextField] (date / dropdown pickers).
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.label, required this.value, required this.onTap, this.icon, this.translateValue = false, this.chevron = true});
  final String label, value;
  final IconData? icon;
  final VoidCallback onTap;
  final bool translateValue, chevron;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(tr(context, label), style: AppText.label.copyWith(color: AppColors.textBody), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Material(
          color: AppColors.bgCanvas,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.borderDefault)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                if (icon != null) ...[Icon(icon, size: 20, color: AppColors.textSecondary), const SizedBox(width: 10)],
                Expanded(
                  child: Text(translateValue ? tr(context, value) : value,
                      style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (chevron) Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: AppColors.textSecondary),
              ]),
            ),
          ),
        ),
      ]);
}

/// Thin progress bar (Gold card, performance metrics).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, required this.color, Color? track, this.height = 6}) : _track = track;
  final double value, height;
  final Color color;
  final Color? _track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: _track ?? AppColors.bgMuted)),
            FractionallySizedBox(widthFactor: value.clamp(0, 1).toDouble(), child: Container(color: color)),
          ]),
        ),
      );
}

/// Red / blue radial glow behind the dark hero cards (P1 header, P2 card).
class HeroGlow extends StatelessWidget {
  const HeroGlow({super.key, required this.size, this.color = const Color(0xFFDC2626), this.opacity = 0.75});
  final double size, opacity;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)]),
          ),
        ),
      );
}

/// Mock gallery / camera photo: a flat illustrated head-and-shoulders
/// portrait (Figma image fills can't be downloaded).
class MockPortrait extends StatelessWidget {
  const MockPortrait(this.index, {super.key, this.radius = 12, this.circle = false});
  final int index;
  final double radius;
  final bool circle;

  static const palette = <(Color, Color, Color)>[
    (Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFF1D4ED8)),
    (Color(0xFFBFDBFE), Color(0xFF60A5FA), Color(0xFFDC2626)),
    (Color(0xFFEAD7C3), Color(0xFFD6B79A), Color(0xFFDC2626)),
    (Color(0xFFBBF7D0), Color(0xFF34D399), Color(0xFF0F172A)),
    (Color(0xFFFBCFE8), Color(0xFFF472B6), Color(0xFF334155)),
    (Color(0xFFE2E8F0), Color(0xFF94A3B8), Color(0xFFDC2626)),
    (Color(0xFFFED7AA), Color(0xFFFB923C), Color(0xFF0F766E)),
    (Color(0xFFDDD6FE), Color(0xFFA78BFA), Color(0xFFDC2626)),
    (Color(0xFFCFFAFE), Color(0xFF22D3EE), Color(0xFF1E293B)),
  ];

  @override
  Widget build(BuildContext context) {
    final (top, bottom, shirt) = palette[index % palette.length];
    final child = DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom])),
      child: CustomPaint(painter: _PortraitPainter(shirt), size: Size.infinite),
    );
    return circle ? ClipOval(child: child) : ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.shirt);
  final Color shirt;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final s = math.min(w, h);
    final cx = w / 2;
    // Shoulders
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 1.02), width: s * 1.0, height: s * 0.62), Paint()..color = shirt);
    // Neck
    canvas.drawRect(Rect.fromCenter(center: Offset(cx, h * 0.66), width: s * 0.17, height: s * 0.18), Paint()..color = const Color(0xFFC08552));
    // Face
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.45), width: s * 0.38, height: s * 0.46), Paint()..color = const Color(0xFFCD9365));
    // Hair
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.29), width: s * 0.42, height: s * 0.22), Paint()..color = const Color(0xFF1F1A17));
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.shirt != shirt;
}

/// Light page scaffold used by pushed profile screens: AppTopBar + scroll
/// body + optional pinned bottom button.
class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.title,
    required this.children,
    this.bottom,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 24),
    this.skeleton,
    this.loading = true,
    this.side,
  });
  final String title;

  /// Second column on tablets (≥ 600 dp): [children] left, [side] right,
  /// top-aligned. On phones it follows [children] in one column.
  final List<Widget>? side;

  /// Skeleton shown the first time this page opens (default: settings rows).
  final Widget? skeleton;

  /// false for forms / flow steps that must open instantly.
  final bool loading;
  final List<Widget> children;
  final Widget? bottom;
  final List<Widget> actions;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final two = side != null && isTablet(context);
    final items = side == null
        ? children
        : two
            ? <Widget>[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
                  const SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side!)),
                ]),
              ]
            : <Widget>[...children, const SizedBox(height: 12), ...side!];
    return Scaffold(
        backgroundColor: AppColors.bgMuted,
        appBar: AppTopBar(title, actions: actions),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: loading
                  ? LoadingGate(
                      id: 'page:$title',
                      skeleton: skeleton ?? const SectionsSkeleton(),
                      child: ListView(padding: padding, children: items),
                    )
                  : ListView(padding: padding, children: items),
            ),
            // Sticky action: white band full width, button ≤ 560 dp centred.
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: bottom)),
              ),
          ]),
        ),
      );
  }
}

/// Driver avatar: the new profile photo once one is sent (P7f), else the
/// initials of the current name. Rebuilds when the profile changes.
class DriverAvatar extends StatelessWidget {
  const DriverAvatar({super.key, required this.size, this.border, this.textStyle});
  final double size;

  /// Ring around the avatar (Home hero / Profile hero).
  final Border? border;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ProfileState.instance,
        builder: (context, _) {
          final photo = ProfileState.instance.photoInReview;
          return Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: border,
              gradient: photo != null
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: [0, 0.71],
                      colors: [Color(0xFF0EA5E9), Color(0xFF0369A1)],
                    ),
            ),
            child: photo != null
                ? SizedBox.expand(child: ProfilePhotoView(photo, circle: true))
                : Text(Mock.initials, style: textStyle ?? AppText.h1.copyWith(fontSize: size / 3, color: Colors.white)),
          );
        },
      );
}

/// Shows a [ProfilePhoto]: the real image (cover-fit) or the mock portrait.
class ProfilePhotoView extends StatelessWidget {
  const ProfilePhotoView(this.photo, {super.key, this.circle = false, this.radius = 12, this.fit = BoxFit.cover});
  final ProfilePhoto photo;
  final bool circle;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final b = photo.bytes;
    if (b == null) return MockPortrait(photo.portrait ?? 0, circle: circle, radius: radius);
    final img = Image.memory(b, fit: fit, gaplessPlayback: true, width: double.infinity, height: double.infinity);
    return circle ? ClipOval(child: img) : ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
  }
}
