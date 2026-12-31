import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'red_ant_mark_data.dart';

/// Red Ant ant mark, drawn from the brand SVG path (61 × 76.6 artboard).
/// No SVG package needed. Use [RedAntLogoTile] for the white-on-red tile.
class RedAntMark extends StatelessWidget {
  const RedAntMark({super.key, this.height = 24, Color? color}) : _color = color;
  final double height;
  final Color? _color;
  Color get color => _color ?? AppColors.brandLogo;

  static const double _w = 61, _h = 76.6;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: height * _w / _h,
        height: height,
        child: CustomPaint(painter: _MarkPainter(color)),
      );
}

/// Rounded brand-red tile with the white ant mark (Figma logo lock-up).
class RedAntLogoTile extends StatelessWidget {
  const RedAntLogoTile({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: AppColors.brandLogo, borderRadius: BorderRadius.circular(size * 0.25)),
        child: RedAntMark(height: size * 0.62, color: Colors.white),
      );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);
  final Color color;

  static final Path _path = () {
    final p = Path()..fillType = PathFillType.nonZero;
    for (final c in redAntMarkPath) {
      switch (c[0]) {
        case 0:
          p.moveTo(c[1], c[2]);
        case 1:
          p.lineTo(c[1], c[2]);
        case 2:
          p.cubicTo(c[1], c[2], c[3], c[4], c[5], c[6]);
        default:
          p.close();
      }
    }
    return p;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / RedAntMark._w, size.height / RedAntMark._h);
    canvas.drawPath(_path, Paint()..color = color..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.color != color;
}
