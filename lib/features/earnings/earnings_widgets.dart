import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import 'earnings_data.dart';

/// Shared Earnings building blocks (stat tiles, bar charts, key/value cards…).

// ── Dark hero colours (dark in both modes) ──────────────────────────────────
abstract final class HC {
  static const bg = Color(0xFF0F172A);
  static const raised = Color(0xFF1E293B);
  static const stroke = Color(0xFF334155);
  static const muted = Color(0xFF94A3B8);
  static const soft = Color(0xFFCBD5E1);
  static const sky = Color(0xFF7DD3FC);
  static const green = Color(0xFF50CD89);
  static const greenBg = Color(0xFF14532D);
  static const redSoft = Color(0xFFFCA5A5);
}

/// Soft radial glow behind the dark heroes (Figma "Ellipse" blur).
class Glow extends StatelessWidget {
  const Glow({super.key, this.size = 260, this.color = const Color(0xFFDC2626), this.opacity = 0.8});
  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

/// Dark rounded card with a red glow (E5 hero, E11 cash to return, E13c code).
class DarkCard extends StatelessWidget {
  const DarkCard({super.key, required this.child, this.glow = true, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final bool glow;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Container(
      color: HC.bg,
      child: Stack(
        children: [
          if (glow) const Positioned(right: -90, top: -110, child: Glow(size: 300, opacity: 0.75)),
          Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}

// ── Small text helpers ───────────────────────────────────────────────────────
/// Uppercase grey section label ("EARNINGS", "BY DELIVERY").
class Overline extends StatelessWidget {
  const Overline(this.text, {super.key, this.color, this.padding = const EdgeInsets.fromLTRB(2, 4, 2, 8)});
  final String text;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(tr(context, text).toUpperCase(), style: AppText.overline.copyWith(color: color ?? AppColors.textSecondary, letterSpacing: 0.6)),
  );
}

/// Card title row: "By hour ............ Peak 11:00–12:00"
class CardTitle extends StatelessWidget {
  const CardTitle(this.title, {super.key, this.trailing, this.action, this.onAction});
  final String title;
  final String? trailing; // already translated / data
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: T(title, style: AppText.title.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      if (trailing != null)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Text(
            trailing!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      if (action != null)
        InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: T(
              action!,
              style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
            ),
          ),
        ),
    ],
  );
}

/// Up/down change pill ("+14% vs last Wed").
class ChangePill extends StatelessWidget {
  const ChangePill(this.text, {super.key, required this.up, this.onDark = true, this.neutral = false});
  final String text; // translated
  final bool up, onDark, neutral;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = neutral
        ? (onDark ? HC.soft : AppColors.textSecondary, onDark ? HC.raised : AppColors.bgMuted)
        : up
        ? (onDark ? HC.green : AppColors.success, onDark ? HC.greenBg : AppColors.successBg)
        : (onDark ? HC.redSoft : AppColors.danger, onDark ? const Color(0xFF450A0A) : AppColors.dangerBg);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!neutral) ...[Icon(up ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 14, color: fg), const SizedBox(width: 1)],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.overline.copyWith(color: fg, letterSpacing: 0, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String signedPct(int pct) => pct >= 0 ? '+$pct%' : '−${pct.abs()}%';

// ── Stat tile (Figma "Stat tile") ───────────────────────────────────────────
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.value, required this.label, required this.fg, required this.bg, this.onTap});
  final IconData icon;
  final String value, label; // label is English
  final Color fg, bg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    radius: 14,
    padding: const EdgeInsets.all(12),
    onTap: onTap,
    child: Row(
      children: [
        IconTile(icon, fg: fg, bg: bg, size: 34, iconSize: 17, radius: 10),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title.copyWith(fontSize: 15)),
              T(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 2 × 2 grid of stat tiles.
class StatGrid extends StatelessWidget {
  const StatGrid(this.tiles, {super.key});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < tiles.length; r += 2) ...[
        if (r > 0) const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: tiles[r]),
            const SizedBox(width: 10),
            Expanded(child: r + 1 < tiles.length ? tiles[r + 1] : const SizedBox()),
          ],
        ),
      ],
    ],
  );
}

/// Small "value / label" box (E1d "4.5 km Avg / delivery", E3 tiles).
class MiniStat extends StatelessWidget {
  const MiniStat(this.value, this.label, {super.key, this.valueColor});
  final String value, label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => AppCard(
    radius: 14,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Money never truncates: shrinks to fit the tile instead.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, maxLines: 1, style: AppText.title.copyWith(fontSize: 16, color: valueColor)),
        ),
        const SizedBox(height: 2),
        T(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 11)),
      ],
    ),
  );
}

class MiniStatRow extends StatelessWidget {
  const MiniStatRow(this.items, {super.key});
  final List<MiniStat> items;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, s) in items.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: s)],
      ],
    ),
  );
}

// ── Bar chart (E1 by hour, E2 daily, E2d/E2t/E2h, E3 months) ─────────────────
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.highlight,
    this.topLabels,
    this.height = 96,
    this.showAllTopLabels = false,
    this.target,
    this.targetLabel,
    this.onTap,
  });
  final List<double> values;
  final List<String> labels; // already translated
  final int highlight; // -1 = none
  final List<String>? topLabels; // value labels above bars
  final double height;
  final bool showAllTopLabels;
  final double? target; // dashed green line
  final String? targetLabel;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final maxV = math.max(values.fold(0.0, math.max), target ?? 0);
    final hasTop = topLabels != null;
    return LayoutBuilder(
      builder: (context, c) {
        final chart = Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap == null ? null : () => onTap!(i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTop)
                        SizedBox(
                          height: 18,
                          child: (showAllTopLabels || i == highlight) && values[i] > 0
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    topLabels![i],
                                    style: AppText.overline.copyWith(
                                      letterSpacing: 0,
                                      fontSize: 11,
                                      color: i == highlight ? AppColors.textLink : AppColors.textSecondary,
                                      fontWeight: i == highlight ? FontWeight.w700 : FontWeight.w600,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: maxV == 0 || values[i] <= 0 ? 4 : math.max(4, values[i] / maxV * height),
                        decoration: BoxDecoration(
                          color: i == highlight ? AppColors.actionPrimary : (values[i] <= 0 ? AppColors.bgMuted : AppColors.borderDefault),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          style: AppText.caption.copyWith(
                            fontSize: 11,
                            color: i == highlight ? AppColors.textPrimary : AppColors.textDisabled,
                            fontWeight: i == highlight ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
        if (target == null || maxV == 0) return chart;
        // Dashed target line, measured from the bottom of the bars.
        final fromBottom = 6 + 16 + target! / maxV * height;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            chart,
            Positioned(
              left: 0,
              right: 0,
              bottom: fromBottom,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (targetLabel != null)
                    Text(
                      targetLabel!,
                      style: AppText.caption.copyWith(color: AppColors.success, fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  CustomPaint(size: const Size(double.infinity, 1.5), painter: _DashPainter(AppColors.success)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 4, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Horizontal progress bar (E1d per delivery, E1h compare).
class HBar extends StatelessWidget {
  const HBar({super.key, required this.fraction, required this.color, this.height = 6});
  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: AppColors.bgMuted)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fraction.clamp(0, 1).toDouble(),
            child: ColoredBox(color: color),
          ),
        ],
      ),
    ),
  );
}

/// Circular goal ring (E2 weekly goal).
class GoalRing extends StatelessWidget {
  const GoalRing({super.key, required this.fraction, this.size = 68});
  final double fraction;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: fraction.clamp(0, 1).toDouble(),
            strokeWidth: 7,
            strokeCap: StrokeCap.round,
            backgroundColor: AppColors.bgMuted,
            color: AppColors.success,
          ),
        ),
        Text('${(fraction * 100).round()}%', style: AppText.title.copyWith(fontSize: 15)),
      ],
    ),
  );
}

// ── Key / value card ("Delivery fees ........ $33.75") ───────────────────────
class KV {
  const KV(this.label, this.value, {this.color, this.bold = false, this.translateValue = false, this.labelRaw = false});
  final String label; // English (translated) unless labelRaw
  final String value;
  final Color? color;
  final bool bold, translateValue, labelRaw;
}

/// Bordered card of rows separated by hairlines (E4d earnings, E8 summary…).
class KVCard extends StatelessWidget {
  const KVCard(this.rows, {super.key, this.color});
  final List<KV> rows;
  final Color? color;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    radius: 16,
    color: color,
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.borderDefault),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    r.labelRaw ? r.label : tr(context, r.label),
                    style: r.bold ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700) : AppText.body.copyWith(color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 210),
                  child: Text(
                    r.translateValue ? tr(context, r.value) : r.value,
                    textAlign: TextAlign.right,
                    style: AppText.bodyStrong.copyWith(color: r.color, fontWeight: r.bold ? FontWeight.w800 : FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Simple "label ...... value" line used inside cards (E1 breakdown).
class LineRow extends StatelessWidget {
  const LineRow(this.label, this.value, {super.key, this.color, this.bold = false, this.labelRaw = false});
  final String label, value;
  final Color? color;
  final bool bold, labelRaw;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          labelRaw ? label : tr(context, label),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: bold
              ? AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700)
              : AppText.body.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
        ),
      ),
      const SizedBox(width: 12),
      // Value keeps its natural width up to 60 % of the row, then shrinks.
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            maxLines: 1,
            style: AppText.bodyStrong.copyWith(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
          ),
        ),
      ),
    ],
  );
}

// ── Alerts ───────────────────────────────────────────────────────────────────
enum AlertTone { info, success, warning }

/// Inline banner (Figma "Alert / Frame"). [text] is already translated.
class InfoAlert extends StatelessWidget {
  const InfoAlert(this.text, {super.key, this.tone = AlertTone.info, this.icon});
  final String text;
  final AlertTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, Color txt, IconData ic) = switch (tone) {
      AlertTone.info => (AppColors.info, AppColors.infoBg, AppColors.dark ? AppColors.infoText : AppColors.textPrimary, Icons.info_outline_rounded),
      AlertTone.success => (
        AppColors.success,
        AppColors.successBg,
        AppColors.dark ? AppColors.successText : AppColors.textPrimary,
        Icons.verified_user_outlined,
      ),
      AlertTone.warning => (AppColors.warning, AppColors.warningBg, AppColors.dark ? AppColors.warningText : AppColors.textPrimary, Icons.schedule_rounded),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon ?? ic, size: 16, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppText.caption.copyWith(fontSize: 13, color: txt, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Success / result header (E8, E10, E13, E13b) ─────────────────────────────
class ResultHeader extends StatelessWidget {
  const ResultHeader({super.key, required this.title, required this.body, this.icon = Icons.check_rounded, this.fg, this.bg});
  final String title, body; // translated
  final IconData icon;
  final Color? fg, bg;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(color: bg ?? AppColors.successBg, shape: BoxShape.circle),
        child: Icon(icon, size: 40, color: fg ?? AppColors.success),
      ),
      const SizedBox(height: 16),
      Text(title, textAlign: TextAlign.center, style: AppText.h2),
      const SizedBox(height: 8),
      Text(
        body,
        textAlign: TextAlign.center,
        style: AppText.body.copyWith(color: AppColors.textSecondary),
      ),
    ],
  );
}

/// Bottom action area for pushed screens (big red CTA pinned to the bottom).
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 10), c],
        ],
      ),
    ),
  );
}

// ── Segmented control (light, E7 currency / E1s format / E4f payment) ────────
class Segmented extends StatelessWidget {
  const Segmented({super.key, required this.labels, required this.selected, required this.onSelected, this.subs});
  final List<String> labels; // English
  final List<String>? subs; // English
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: AppColors.bgMuted, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.symmetric(vertical: subs == null ? 9 : 7),
                decoration: BoxDecoration(
                  color: i == selected ? AppColors.bgCanvas : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: i == selected ? const [BoxShadow(color: Color(0x140F172A), blurRadius: 4, offset: Offset(0, 1))] : null,
                ),
                child: Column(
                  children: [
                    Text(
                      tr(context, labels[i]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        fontSize: 14,
                        fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                        color: i == selected ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                    ),
                    if (subs != null) Text(tr(context, subs![i]), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Outline chip that turns dark when selected (E1s period, E2e quick pick, E4f show only).
class ChoiceChipBox extends StatelessWidget {
  const ChoiceChipBox(this.label, {super.key, required this.selected, required this.onTap, this.translate = true, this.red = false, this.height = 44});
  final String label;
  final bool selected, translate, red;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = selected
        ? (red
              ? (AppColors.actionPrimarySubtle, AppColors.actionPrimary, AppColors.actionPrimary)
              : (AppColors.bgEmphasis, AppColors.bgCanvas, AppColors.bgEmphasis))
        : (AppColors.bgCanvas, AppColors.textPrimary, AppColors.borderDefault);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            translate ? tr(context, label) : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label.copyWith(fontSize: 14, color: fg, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Bank / wallet logo tile ("ABA", "AC", "CNB" on brand colour).
class BankLogo extends StatelessWidget {
  const BankLogo(this.bank, {super.key, this.size = 40, this.faded = false});
  final BankOption bank;
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: faded ? 0.55 : 1,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bank.color, borderRadius: BorderRadius.circular(size * 0.25)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            bank.code,
            style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.33),
          ),
        ),
      ),
    ),
  );
}

/// Delivery tags ("TIP PENDING", "+$2.00 TIP", "PEAK", "CASH").
class TagPill extends StatelessWidget {
  const TagPill(this.text, {super.key, required this.fg, required this.bg});
  final String text; // translated
  final Color fg, bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: AppText.overline.copyWith(color: fg, letterSpacing: 0.3, fontSize: 11)),
  );
}

/// Translated weekday short name.
String wd(BuildContext context, String en) => tr(context, en);

/// "M T W T F S S" initials in English, short names otherwise.
String weekdayInitial(BuildContext context, int i) {
  final code = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
  return code == 'en' ? 'MTWTFSS'[i] : tr(context, '${weekdays[i]} (initial)');
}

/// "Something wrong with this payout? Contact support"-style red link.
class LinkText extends StatelessWidget {
  const LinkText(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: T(
        text,
        textAlign: TextAlign.center,
        style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

void comingSoon(BuildContext context) => showToast(context, 'Coming soon', icon: Icons.schedule_rounded);

// ── Flow routes (wallet / settle cash) ───────────────────────────────────────
const _flowName = 'earnings-flow';

/// Pushes a step of a wallet flow; [popFlow] returns to the screen the flow
/// started from (Payment details, Completed deliveries…).
Route<R> flowRoute<R>(Widget screen) => MaterialPageRoute<R>(
  builder: (_) => screen,
  settings: const RouteSettings(name: _flowName),
);

void popFlow(BuildContext context) => Navigator.popUntil(context, (r) => r.settings.name != _flowName);
