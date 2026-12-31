import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../../data/models.dart';
import 'active_job_screen.dart';
import 'call_screen.dart';
import 'chat_screen.dart';
import 'drive_sim.dart';

/// Shared building blocks of the Orders module (AO1 order card, route
/// timeline, countdown ring, stepper, swipe-to-confirm, map + sheet layout).

// ── Actions ───────────────────────────────────────────────────────
/// Accept [job] and open the active job (O4). Refuses while another job is
/// still in progress.
void acceptJob(BuildContext context, DeliveryJob job, {bool replace = false}) {
  final store = DriverStore.instance;
  final cur = store.current;
  if (cur != null && cur.id != job.id && cur.active) {
    showToast(context, 'Finish your current order first', icon: Icons.info_outline_rounded);
    return;
  }
  if (job.status != JobStatus.offered) {
    showToast(context, 'This order is no longer available', icon: Icons.info_outline_rounded);
    return;
  }
  store.accept(job.id);
  showToast(context, 'Order accepted');
  final route = MaterialPageRoute<void>(builder: (_) => const ActiveJobScreen());
  replace ? Navigator.pushReplacement(context, route) : Navigator.push(context, route);
}

void openChat(BuildContext context, DeliveryJob job) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(jobId: job.id)));

void callCustomer(BuildContext context, DeliveryJob job) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => CallScreen(jobId: job.id, name: job.customer, initials: job.customerInitials),
  ),
);

void callStore(BuildContext context, DeliveryJob job) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => CallScreen(jobId: job.id, name: job.store, initials: initialsOf(job.store), isStore: true),
  ),
);

String initialsOf(String name) {
  final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty && RegExp(r'[A-Za-z]').hasMatch(p[0])).toList();
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

// ── Text helpers ──────────────────────────────────────────────────
String itemsText(BuildContext context, DeliveryJob j) {
  final n = j.itemCount;
  if (j.weight.isNotEmpty) return trn(context, n == 1 ? '{n} bag · {w}' : '{n} bags · {w}', {'n': n, 'w': j.weight});
  return trn(context, n == 1 ? '{n} item' : '{n} items', {'n': n});
}

String bonusText(BuildContext context, DeliveryJob j) {
  if (j.bonusLabel.isEmpty) return '';
  final v = money(j.peakBonus);
  return trn(context, j.bonusLabel.contains('BUSY') ? '+{v} busy zone' : '+{v} peak', {'v': v});
}

String customerFirst(DeliveryJob j) => j.customer.split(' ').first;

/// Minutes / km still to drive once picked up — the live drive (DriveSim)
/// while this job is being delivered, else the full store → customer road.
int remainingMin(DeliveryJob j) {
  final s = DriveSim.instance;
  return s.isFor(j, JobStatus.delivering) ? s.remainingMin : j.etaMin;
}

double remainingKm(DeliveryJob j) {
  final s = DriveSim.instance;
  return s.isFor(j, JobStatus.delivering) ? s.remainingKm : j.dropoffKm;
}

/// "10:02" — arrival estimate from now.
String arriveBy(int minutes) => hhmmOf(DateTime.now().add(Duration(minutes: minutes)));
String hhmmOf(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

// ── Small atoms ───────────────────────────────────────────────────
/// "PICKUP", "YOU EARNED" … translated, then upper-cased.
class Overline extends StatelessWidget {
  const Overline(this.en, {super.key, this.color, this.args});
  final String en;
  final Color? color;
  final Map<String, Object>? args;

  @override
  Widget build(BuildContext context) => Text(
    (args == null ? tr(context, en) : trn(context, en, args!)).toUpperCase(),
    style: AppText.overline.copyWith(color: color ?? AppColors.textDisabled, letterSpacing: 1.2, fontWeight: FontWeight.w800),
  );
}

enum AlertTone { success, warning, info, neutral }

/// Figma "Alert" — inline tinted banner with icon.
class AlertBox extends StatelessWidget {
  const AlertBox(this.text, {super.key, this.tone = AlertTone.warning, this.icon, this.translate = true});
  final String text;
  final AlertTone tone;
  final IconData? icon;
  final bool translate;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData ic) = switch (tone) {
      AlertTone.success => (AppColors.successBg, AppColors.success, Icons.payments_outlined),
      AlertTone.warning => (AppColors.warningBg, AppColors.warning, Icons.sticky_note_2_outlined),
      AlertTone.info => (AppColors.infoBg, AppColors.infoText, Icons.info_outline_rounded),
      AlertTone.neutral => (AppColors.bgMuted, AppColors.textBody, Icons.visibility_outlined),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? ic, size: 16, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              translate ? tr(context, text) : text,
              style: AppText.caption.copyWith(color: fg, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small rounded tag (NEW / FOOD / +$0.50 PEAK).
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.fg, required this.bg});
  final String text;
  final Color fg, bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: Text(text.toUpperCase(), style: AppText.overline.copyWith(color: fg, letterSpacing: 0.3, fontSize: 11)),
  );
}

/// Icon + short text in the order card meta row.
class MetaItem extends StatelessWidget {
  const MetaItem(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.textSecondary),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption.copyWith(color: AppColors.textBody),
        ),
      ),
    ],
  );
}

/// Rebuilds every second (waiting timers, call timer, last-seen).
class Tick extends StatefulWidget {
  const Tick({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  State<Tick> createState() => _TickState();
}

class _TickState extends State<Tick> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

// ── Route timeline (store → drop-off) ─────────────────────────────
class RouteTimeline extends StatelessWidget {
  const RouteTimeline({super.key, required this.pickupTitle, required this.pickupSub, required this.dropTitle, required this.dropSub, this.large = false});
  final String pickupTitle, pickupSub, dropTitle, dropSub;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final dot = large ? 26.0 : 24.0;
    final titleStyle = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, fontSize: large ? 15 : 14);
    final subStyle = AppText.caption.copyWith(fontWeight: FontWeight.w400, fontSize: large ? 13 : 12);
    Widget text(String t, String s) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t, style: titleStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 1),
        Text(s, style: subStyle, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(top: large ? 2 : 4),
            child: Column(
              children: [
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(color: AppColors.actionPrimarySubtle, borderRadius: BorderRadius.circular(8)),
                  child: Icon(Icons.storefront_outlined, size: 14, color: AppColors.actionPrimary),
                ),
                Expanded(
                  child: Container(width: 2, constraints: const BoxConstraints(minHeight: 22), color: AppColors.borderStrong),
                ),
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(color: AppColors.bgEmphasis, shape: BoxShape.circle),
                  child: Icon(large ? Icons.home_outlined : Icons.place_outlined, size: 13, color: AppColors.bgCanvas),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [text(pickupTitle, pickupSub), const SizedBox(height: 14), text(dropTitle, dropSub)],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Countdown ring ────────────────────────────────────────────────
class CountdownRing extends StatelessWidget {
  const CountdownRing({super.key, required this.seconds, required this.total, this.size = 52, this.onRed = false, this.suffix = 's'});
  final int seconds, total;
  final double size;

  /// White ring inside the red Accept button (AO1).
  final bool onRed;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final f = total <= 0 ? 0.0 : (seconds / total).clamp(0.0, 1.0);
    final fg = onRed ? Colors.white : AppColors.actionPrimary;
    final track = onRed ? Colors.white.withValues(alpha: 0.3) : AppColors.actionPrimarySubtle;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(f, fg, track, onRed ? 2 : 5),
        child: Center(
          child: Text(
            onRed ? '$seconds' : '$seconds$suffix',
            style: (onRed ? AppText.overline : AppText.bodyStrong).copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
              fontSize: onRed ? 11 : 14,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.f, this.fg, this.track, this.stroke);
  final double f, stroke;
  final Color fg, track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * f,
      false,
      Paint()
        ..color = fg
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.f != f || o.fg != fg || o.track != track;
}

// ── AO1 order card ────────────────────────────────────────────────
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.job, this.onTap, this.onAccept, this.onDecline, this.total = 25});
  final DeliveryJob job;
  final VoidCallback? onTap, onAccept, onDecline;

  /// Countdown length for the ring on the highlighted (NEW) card.
  final int total;

  @override
  Widget build(BuildContext context) {
    final j = job;
    final hi = j.isNew && j.status == JobStatus.offered;
    final bonus = bonusText(context, j);
    final card = Material(
      color: AppColors.bgCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: hi ? AppColors.actionPrimary : AppColors.borderDefault, width: hi ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (hi) Tag(tr(context, 'New'), fg: Colors.white, bg: AppColors.actionPrimary),
                        Tag(tr(context, j.kindLabel), fg: AppColors.textBody, bg: AppColors.bgMuted),
                        if (bonus.isNotEmpty) Tag(bonus, fg: AppColors.warning, bg: AppColors.warningBg),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(money(j.fee), style: AppText.h2.copyWith(fontSize: 20, letterSpacing: -0.4)),
                      T('delivery fee', style: AppText.caption.copyWith(fontSize: 11, color: AppColors.textDisabled)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              RouteTimeline(
                pickupTitle: j.store,
                pickupSub: [
                  tr(context, 'Pickup'),
                  trn(context, '{km} away', {'km': km(j.pickupKm)}),
                  tr(context, j.readyIn),
                ].join(' · '),
                dropTitle: j.dropoff,
                dropSub: [
                  tr(context, 'Drop-off'),
                  km(j.dropoffKm),
                  trn(context, 'ETA {m} min', {'m': j.etaMin}),
                ].join(' · '),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.borderDefault)),
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    MetaItem(Icons.inventory_2_outlined, itemsText(context, j)),
                    j.cash
                        ? MetaItem(Icons.payments_outlined, trn(context, 'Cash {v}', {'v': money(j.cashToCollect)}))
                        : MetaItem(Icons.account_balance_wallet_outlined, tr(context, 'Paid online')),
                    if (j.deliverBy.isNotEmpty) MetaItem(Icons.schedule_rounded, trn(context, 'Deliver by {t}', {'t': j.deliverBy})),
                  ],
                ),
              ),
              if (hi) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    SizedBox(
                      width: 112,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: onDecline,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.borderDefault, width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          foregroundColor: AppColors.textBody,
                          padding: EdgeInsets.zero,
                        ),
                        child: T(
                          'Decline',
                          style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: AppColors.textBody),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Material(
                        color: AppColors.actionPrimary,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onAccept,
                          child: SizedBox(
                            height: 48,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: T(
                                    'Accept order',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.bodyStrong.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                CountdownRing(seconds: j.acceptWithin, total: total, size: 28, onRed: true),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!hi) return card;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x1FDC2626), blurRadius: 24, spreadRadius: -4, offset: Offset(0, 8))],
      ),
      child: card,
    );
  }
}

// ── Customer contact card (Style=Card / Plain) ────────────────────
class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, required this.job, this.sub, this.bordered = true});
  final DeliveryJob job;
  final String? sub;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.infoBg, shape: BoxShape.circle),
          child: Text(job.customerInitials, style: AppText.title.copyWith(color: AppColors.info, fontSize: 15)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(job.customer, style: AppText.title.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                sub ?? [job.dropoffDetail, job.dropoff].where((s) => s.isNotEmpty).join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RoundAction(icon: Icons.chat_bubble_outline_rounded, tooltip: 'Message', onTap: () => openChat(context, job)),
        const SizedBox(width: 8),
        RoundAction(icon: Icons.call_outlined, tooltip: 'Call', green: true, onTap: () => callCustomer(context, job)),
      ],
    );
    if (!bordered) return row;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: row,
    );
  }
}

/// 40×40 round action (message grey / call green).
class RoundAction extends StatelessWidget {
  const RoundAction({super.key, required this.icon, required this.onTap, this.green = false, this.tooltip, this.size = 40});
  final IconData icon;
  final VoidCallback onTap;
  final bool green;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip == null ? '' : tr(context, tooltip!),
    child: Material(
      color: green ? AppColors.success : AppColors.bgMuted,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 18, color: green ? Colors.white : AppColors.textPrimary),
        ),
      ),
    ),
  );
}

// ── Stepper (Accepted · Pickup · Deliver · Done) ──────────────────
class JobStepper extends StatelessWidget {
  const JobStepper({super.key, required this.step});

  /// 1 Accepted … 4 Done (current step).
  final int step;

  static const _labels = ['Accepted', 'Pickup', 'Deliver', 'Done'];

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < 4; i++) {
      final n = i + 1;
      final done = n < step;
      final cur = n == step;
      if (i > 0) {
        children.add(
          Expanded(
            // Centred on the 26 px step circles (Row aligns to the top).
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 11.5, 2, 0),
              child: Container(
                height: 3,
                decoration: BoxDecoration(color: n <= step ? AppColors.success : AppColors.borderDefault, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        );
      }
      children.add(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? AppColors.success : (cur ? AppColors.actionPrimary : AppColors.bgCanvas),
                shape: BoxShape.circle,
                border: done || cur ? null : Border.all(color: AppColors.borderStrong, width: 1.5),
                boxShadow: cur ? const [BoxShadow(color: Color(0x40DC2626), spreadRadius: 4)] : null,
              ),
              child: done
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : Text(
                      '$n',
                      style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: cur ? Colors.white : AppColors.textDisabled),
                    ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 64,
              child: Text(
                tr(context, _labels[i]),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  fontSize: 11,
                  fontWeight: cur ? FontWeight.w700 : FontWeight.w500,
                  color: done ? AppColors.success : (cur ? AppColors.textPrimary : AppColors.textDisabled),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}

// ── Swipe to confirm ──────────────────────────────────────────────
class SwipeToConfirm extends StatefulWidget {
  const SwipeToConfirm({super.key, required this.label, required this.onConfirm});
  final String label;

  /// Return false to snap the knob back (e.g. checklist not complete).
  final bool Function() onConfirm;

  @override
  State<SwipeToConfirm> createState() => _SwipeToConfirmState();
}

class _SwipeToConfirmState extends State<SwipeToConfirm> with SingleTickerProviderStateMixin {
  double _dx = 0;
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Animation<double>? _back;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _snapBack() {
    _back = Tween(begin: _dx, end: 0.0).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOut))..addListener(() => setState(() => _dx = _back!.value));
    _anim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final max = box.maxWidth - 60;
        final f = (max <= 0 ? 0 : _dx / max).clamp(0.0, 1.0);
        return Semantics(
          button: true,
          label: tr(context, widget.label),
          onTap: () => widget.onConfirm(),
          child: Container(
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.actionPrimary,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0x4DDC2626), blurRadius: 22, spreadRadius: -6, offset: Offset(0, 10))],
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 60, right: 18),
                  child: Opacity(
                    opacity: 1 - f * 0.8,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(context, widget.label),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.button.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ),
                        for (final a in const [0.35, 0.6, 1.0])
                          Align(
                            widthFactor: 0.55,
                            child: Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white.withValues(alpha: a)),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 5 + _dx,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) => setState(() => _dx = (_dx + d.delta.dx).clamp(0, max)),
                    onHorizontalDragEnd: (_) {
                      if (_dx >= max * 0.85) {
                        setState(() => _dx = max);
                        if (!widget.onConfirm()) _snapBack();
                      } else {
                        _snapBack();
                      }
                    },
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Icon(Icons.arrow_forward_rounded, size: 22, color: AppColors.actionPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Map + bottom sheet layout (O1 / O4 / O5 / T1 / T3 / T4) ───────
class MapSheetLayout extends StatelessWidget {
  const MapSheetLayout({super.key, required this.map, required this.sheet, this.overlays = const [], this.topFade = true});
  final Widget map;
  final List<Widget> overlays;
  final List<Widget> sheet;
  final bool topFade;

  @override
  Widget build(BuildContext context) {
    final maxSheet = MediaQuery.sizeOf(context).height * 0.74;
    return Column(
      children: [
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(left: 0, right: 0, top: 0, bottom: -28, child: map),
              if (topFade)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 110,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [AppColors.bgCanvas.withValues(alpha: 0.95), AppColors.bgCanvas.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                ),
              ...overlays,
            ],
          ),
        ),
        Container(
          constraints: BoxConstraints(maxHeight: maxSheet),
          decoration: BoxDecoration(
            color: AppColors.bgCanvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: AppColors.dark ? Border(top: BorderSide(color: AppColors.borderDefault)) : null,
            boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 30, offset: Offset(0, -8))],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  for (final w in sheet) ...[const SizedBox(height: 14), w],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 44×44 white map control (back, recenter, layers).
class MapControl extends StatelessWidget {
  const MapControl({super.key, required this.icon, required this.onTap, this.tooltip, this.dark = false});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool dark;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip == null ? '' : tr(context, tooltip!),
    child: Material(
      color: dark ? AppColors.bgEmphasis : AppColors.bgCanvas,
      elevation: 3,
      shadowColor: const Color(0x400F172A),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: dark ? AppColors.bgCanvas : AppColors.textPrimary)),
      ),
    ),
  );
}

/// Dark turn-by-turn banner (O5 / T1) — dark in both modes.
class TurnBanner extends StatelessWidget {
  const TurnBanner({super.key, required this.distance, required this.instruction, this.onTap, this.icon = Icons.turn_right_rounded});
  final String distance, instruction;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF0F172A),
    elevation: 6,
    shadowColor: const Color(0x4D0F172A),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0xFF16A34A), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    distance,
                    style: AppText.h3.copyWith(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    instruction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(color: const Color(0xFFCBD5E1), fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: const Color(0xFF334155), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.volume_up_outlined, color: Colors.white, size: 18),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Label chip on the map ("8 min  2.4 km").
class MapChip extends StatelessWidget {
  const MapChip(this.title, {super.key, this.sub, this.color, this.fg});
  final String title;
  final String? sub;
  final Color? color, fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color ?? const Color(0xFF0F172A),
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: AppText.caption.copyWith(color: fg ?? Colors.white, fontWeight: FontWeight.w700),
        ),
        if (sub != null) ...[const SizedBox(width: 6), Text(sub!, style: AppText.caption.copyWith(color: AppColors.sky300, fontSize: 11))],
      ],
    ),
  );
}

/// Grey "Call store / Chat / Report issue" buttons.
class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.icon, required this.label, required this.onTap, this.dark = false, this.height = 44});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool dark;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.bgCanvas : AppColors.textBody;
    return Material(
      color: dark ? AppColors.bgEmphasis : AppColors.bgMuted,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tr(context, label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label.copyWith(color: fg, fontWeight: FontWeight.w600),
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

/// Map overlay: [back]  + optional expanded child (banner) at the top.
class MapTopBar extends StatelessWidget {
  const MapTopBar({super.key, this.child, this.onBack});
  final Widget? child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 16,
    right: 16,
    top: 0,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MapControl(icon: Icons.chevron_left_rounded, tooltip: 'Back', onTap: onBack ?? () => Navigator.maybePop(context)),
            if (child != null) ...[const SizedBox(width: 8), Expanded(child: child!)],
          ],
        ),
      ),
    ),
  );
}
