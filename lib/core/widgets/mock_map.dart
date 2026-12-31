import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// A pin on [MockMap]. [at] is a fraction of the map size (0–1, 0–1).
class MapPin {
  const MapPin({required this.at, required this.icon, this.color, this.label, this.sub, this.dark = false});
  final Offset at;
  final IconData icon;

  /// Pin fill; defaults to action red.
  final Color? color;

  /// Optional white callout next to the pin ("Hera Co. Bakery  0.8 km").
  final String? label, sub;

  /// Dark callout (Figma customer pin uses a slate chip).
  final bool dark;
}

/// Front-end-only street map (no map SDK): light street grid, a park, a main
/// road, the red route and pins — matches the Figma map placeholders used on
/// O1 / O4 / O5 / T1 / Hot zones. Works in light and dark mode.
class MockMap extends StatelessWidget {
  const MockMap({
    super.key,
    this.route = const [],
    this.pins = const [],
    this.driver,
    this.driverHeading = 0,
    this.progress = 1,
    this.zones = const [],
    this.gpsLost = false,
  });

  /// Route polyline as fractions of the map (drawn in action red).
  final List<Offset> route;
  final List<MapPin> pins;

  /// Blue driver puck (fraction), with a heading in radians.
  final Offset? driver;
  final double driverHeading;

  /// 0–1: part of the route already driven (drawn faded).
  final double progress;

  /// Hot-zone circles: (centre fraction, radius fraction of width, colour).
  final List<(Offset, double, Color)> zones;

  /// T4 — grey the map and hide the driver puck.
  final bool gpsLost;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight.isFinite ? box.maxHeight : 300);
      Offset px(Offset f) => Offset(f.dx * size.width, f.dy * size.height);
      return ClipRect(
        child: SizedBox.fromSize(
          size: size,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MapPainter(dark: AppColors.dark, route: route, progress: progress, zones: zones, gpsLost: gpsLost),
              ),
            ),
            if (driver != null && !gpsLost)
              Positioned(
                left: px(driver!).dx - 26,
                top: px(driver!).dy - 26,
                child: DriverPuck(heading: driverHeading),
              ),
            for (final p in pins) ...[
              Positioned(left: px(p.at).dx - 18, top: px(p.at).dy - 44, child: MapPinBadge(p)),
              if (p.label != null)
                Positioned(
                  left: (px(p.at).dx + 22).clamp(4.0, math.max(4.0, size.width - 170)),
                  top: px(p.at).dy - 44,
                  child: MapCallout(p),
                ),
            ],
          ]),
        ),
      );
    });
  }
}

class DriverPuck extends StatelessWidget {
  const DriverPuck({super.key, this.heading = 0});
  final double heading;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 52,
        height: 52,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(color: const Color(0xFF0EA5E9).withValues(alpha: 0.18), shape: BoxShape.circle)),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFF0EA5E9),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 8, offset: Offset(0, 2))],
            ),
            child: Transform.rotate(angle: heading, child: const Icon(Icons.navigation_rounded, size: 15, color: Colors.white)),
          ),
        ]),
      );
}

class MapPinBadge extends StatelessWidget {
  const MapPinBadge(this.p, {super.key});
  final MapPin p;

  @override
  Widget build(BuildContext context) {
    final c = p.color ?? AppColors.actionPrimary;
    return SizedBox(
      width: 36,
      height: 46,
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned(top: 30, child: Transform.rotate(angle: math.pi / 4, child: Container(width: 12, height: 12, color: c))),
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Color(0x330F172A), blurRadius: 8, offset: Offset(0, 3))],
          ),
          child: Icon(p.icon, size: 18, color: Colors.white),
        ),
      ]),
    );
  }
}

class MapCallout extends StatelessWidget {
  const MapCallout(this.p, {super.key});
  final MapPin p;

  @override
  Widget build(BuildContext context) {
    final bg = p.dark ? const Color(0xFF334155) : Colors.white;
    final fg = p.dark ? Colors.white : const Color(0xFF0F172A);
    return Container(
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x260F172A), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(p.label!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: fg)),
        ),
        if (p.sub != null) ...[
          const SizedBox(width: 6),
          Text(p.sub!, style: AppText.caption.copyWith(fontSize: 11, color: p.dark ? const Color(0xFF7DD3FC) : const Color(0xFF64748B))),
        ],
      ]),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.dark, required this.route, required this.progress, required this.zones, required this.gpsLost});
  final bool dark, gpsLost;
  final List<Offset> route;
  final double progress;
  final List<(Offset, double, Color)> zones;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = dark ? const Color(0xFF111A2B) : const Color(0xFFEEF1F5);
    final block = dark ? const Color(0xFF1A2438) : const Color(0xFFF8FAFC);
    final street = dark ? const Color(0xFF243247) : Colors.white;
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);

    // City blocks on a 6×8 grid with white streets between them.
    const cols = 5, rows = 7;
    final bw = size.width / cols, bh = size.height / rows;
    final blockPaint = Paint()..color = block;
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < rows; r++) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(c * bw + 7, r * bh + 7, bw - 14, bh - 14), const Radius.circular(6)), blockPaint);
      }
    }
    final streetPaint = Paint()
      ..color = street
      ..strokeWidth = 9;
    for (var c = 0; c <= cols; c++) {
      canvas.drawLine(Offset(c * bw, 0), Offset(c * bw, size.height), streetPaint);
    }
    for (var r = 0; r <= rows; r++) {
      canvas.drawLine(Offset(0, r * bh), Offset(size.width, r * bh), streetPaint);
    }

    // Park + river.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(2 * bw + 7, 1 * bh + 7, bw * 1.0 - 14, bh * 2 - 14), const Radius.circular(8)),
      Paint()..color = dark ? const Color(0xFF14321F) : const Color(0xFFD9F2DE),
    );
    final river = Path()
      ..moveTo(size.width * 0.86, 0)
      ..quadraticBezierTo(size.width * 0.78, size.height * 0.35, size.width * 0.98, size.height * 0.6)
      ..lineTo(size.width, size.height * 0.6)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(river, Paint()..color = dark ? const Color(0xFF0E2A44) : const Color(0xFFD6ECFB));

    // Main road (yellow diagonal).
    canvas.drawLine(
      Offset(size.width * 0.35, size.height),
      Offset(size.width, size.height * 0.38),
      Paint()
        ..color = dark ? const Color(0xFF4A3F1C) : const Color(0xFFFCEFC4)
        ..strokeWidth = 16,
    );

    for (final (c, r, col) in zones) {
      final o = Offset(c.dx * size.width, c.dy * size.height);
      canvas.drawCircle(o, r * size.width, Paint()..color = col.withValues(alpha: 0.18));
      canvas.drawCircle(
        o,
        r * size.width,
        Paint()
          ..color = col.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    if (route.length >= 2) {
      final pts = [for (final p in route) Offset(p.dx * size.width, p.dy * size.height)];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final red = gpsLost ? const Color(0xFF94A3B8) : const Color(0xFFDC2626);
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: dark ? 0.25 : 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      if (progress < 1) {
        // Fade the part already driven.
        final metric = path.computeMetrics().toList();
        var total = 0.0;
        for (final m in metric) {
          total += m.length;
        }
        var left = total * progress.clamp(0, 1);
        for (final m in metric) {
          final take = math.min(left, m.length);
          if (take <= 0) break;
          canvas.drawPath(
            m.extractPath(0, take),
            Paint()
              ..color = (dark ? const Color(0xFF475569) : const Color(0xFFCBD5E1))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5
              ..strokeCap = StrokeCap.round,
          );
          left -= take;
        }
      }
    }

    if (gpsLost) {
      canvas.drawRect(Offset.zero & size, Paint()..color = (dark ? Colors.black : Colors.white).withValues(alpha: 0.45));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.dark != dark || old.route != route || old.progress != progress || old.zones != zones || old.gpsLost != gpsLost;
}
