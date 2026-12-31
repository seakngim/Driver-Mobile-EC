import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import 'orders_widgets.dart';

/// Photo at the door (O6): mock camera → review → back to proof of delivery.
/// Front-end only — no real camera; [DoorPhoto] paints a stand-in picture.
/// Gallery photos are not offered on purpose: proof must be taken on the spot.

/// A photo kept as proof: which mock shot and when it was taken ("09:22").
typedef ProofShot = ({int shot, String time});

/// What the driver chose in the full-screen photo viewer.
enum ProofPhotoAction { retake, delete }

// Camera screens are dark in both modes (literal colours).
const _camBg = Color(0xFF0B1120);
const _camRaised = Color(0xFF1E293B);
const _gpsMetres = '12 m';

/// Opens the door camera. Returns the photo to keep, or null if closed.
Future<ProofShot?> takeProofPhoto(BuildContext context, {String? address}) =>
    Navigator.push<ProofShot>(context, MaterialPageRoute(builder: (_) => DoorCameraScreen(address: address)));

/// Full-screen view of the kept photo with Retake / Delete.
Future<ProofPhotoAction?> showProofPhotoViewer(BuildContext context, ProofShot shot, {String? address}) =>
    Navigator.push<ProofPhotoAction>(
      context,
      MaterialPageRoute(builder: (_) => _ProofPhotoViewer(shot: shot, address: address)),
    );

// ── Camera ────────────────────────────────────────────────────────
class DoorCameraScreen extends StatefulWidget {
  const DoorCameraScreen({super.key, this.address});
  final String? address;

  @override
  State<DoorCameraScreen> createState() => _DoorCameraScreenState();
}

class _DoorCameraScreenState extends State<DoorCameraScreen> {
  static int _nextShot = 0;
  bool _flash = false, _shutter = false;

  Future<void> _capture() async {
    if (_shutter) return;
    setState(() => _shutter = true);
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _shutter = false);
    final shot = (shot: _nextShot++ % 3, time: hhmmOf(DateTime.now()));
    final keep = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _ReviewProofPhoto(shot: shot, address: widget.address)),
    );
    if (keep == true && mounted) Navigator.pop(context, shot);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _camBg,
        body: SafeArea(
          child: Column(children: [
            _CamHeader(
              title: 'Photo at the door',
              trailing: _CamButton(
                icon: _flash ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                tooltip: 'Flash',
                onTap: () => setState(() => _flash = !_flash),
              ),
            ),
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                DoorPhoto(_nextShot % 3, live: true),
                const IgnorePointer(child: CustomPaint(painter: _FrameCorners())),
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: Center(child: _GpsChip(text: trn(context, 'GPS · {d} from drop-off', {'d': _gpsMetres}))),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _shutter ? 1 : 0,
                  child: const IgnorePointer(child: ColoredBox(color: Colors.white)),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            T('Keep the bag and the door in the frame',
                textAlign: TextAlign.center, style: AppText.bodyStrong.copyWith(color: Colors.white)),
            const SizedBox(height: 4),
            T('Gallery photos aren’t accepted as proof',
                textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.slate400)),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 18, 32, 20),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const SizedBox(width: 40),
                Semantics(
                  button: true,
                  label: tr(context, 'Take photo'),
                  child: Tooltip(
                    message: tr(context, 'Take photo'),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _capture,
                      child: Container(
                        width: 76,
                        height: 76,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                        child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 40),
              ]),
            ),
          ]),
        ),
      );
}

// ── Review ────────────────────────────────────────────────────────
class _ReviewProofPhoto extends StatelessWidget {
  const _ReviewProofPhoto({required this.shot, this.address});
  final ProofShot shot;
  final String? address;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _camBg,
        body: SafeArea(
          child: Column(children: [
            const _CamHeader(title: 'Check the photo'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(fit: StackFit.expand, children: [
                    DoorPhoto(shot.shot),
                    Positioned(left: 10, right: 10, bottom: 10, child: _Stamp(shot: shot, address: address)),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: _camRaised.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  for (final t in [
                    tr(context, 'Bag is visible'),
                    tr(context, 'Door or gate is visible'),
                    trn(context, 'Location matched · {d}', {'d': _gpsMetres}),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.green400),
                        const SizedBox(width: 10),
                        Expanded(child: Text(t, style: AppText.body.copyWith(color: Colors.white))),
                      ]),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(children: [
                Expanded(
                  child: _DarkButton(icon: Icons.refresh_rounded, label: 'Retake', onTap: () => Navigator.pop(context, false)),
                ),
                const SizedBox(width: 10),
                Expanded(child: AppButton(label: 'Use photo', icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, true))),
              ]),
            ),
          ]),
        ),
      );
}

// ── Viewer (tap the thumbnail) ────────────────────────────────────
class _ProofPhotoViewer extends StatelessWidget {
  const _ProofPhotoViewer({required this.shot, this.address});
  final ProofShot shot;
  final String? address;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _camBg,
        body: SafeArea(
          child: Column(children: [
            const _CamHeader(title: 'Photo at the door'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(fit: StackFit.expand, children: [
                    InteractiveViewer(minScale: 1, maxScale: 4, child: DoorPhoto(shot.shot)),
                    Positioned(left: 10, right: 10, bottom: 10, child: IgnorePointer(child: _Stamp(shot: shot, address: address))),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(children: [
                Expanded(
                  child: _DarkButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete photo',
                    color: AppColors.red300,
                    onTap: () => Navigator.pop(context, ProofPhotoAction.delete),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DarkButton(
                    icon: Icons.photo_camera_outlined,
                    label: 'Retake',
                    onTap: () => Navigator.pop(context, ProofPhotoAction.retake),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );
}

// ── Pieces ────────────────────────────────────────────────────────
class _CamButton extends StatelessWidget {
  const _CamButton({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr(context, tooltip),
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Icon(icon, color: Colors.white, size: 20)),
          ),
        ),
      );
}

class _CamHeader extends StatelessWidget {
  const _CamHeader({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(children: [
          _CamButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: () => Navigator.pop(context)),
          Expanded(
            child: T(title,
                textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title.copyWith(color: Colors.white)),
          ),
          trailing ?? const SizedBox(width: 40),
        ]),
      );
}

/// 48-high button for the dark camera screens.
class _DarkButton extends StatelessWidget {
  const _DarkButton({required this.icon, required this.label, required this.onTap, this.color = Colors.white});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
        color: _camRaised,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(child: T(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong.copyWith(color: color))),
            ]),
          ),
        ),
      );
}

class _GpsChip extends StatelessWidget {
  const _GpsChip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.my_location_rounded, size: 14, color: AppColors.green400),
          const SizedBox(width: 6),
          Text(text, style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Time + place stamp burnt into the proof photo.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.shot, this.address});
  final ProofShot shot;
  final String? address;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(Icons.location_on_rounded, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              [shot.time, ?address, 'GPS ±$_gpsMetres'].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}

/// Corner guides on the viewfinder.
class _FrameCorners extends CustomPainter {
  const _FrameCorners();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final r = Rect.fromLTRB(s.width * 0.1, s.height * 0.1, s.width * 0.9, s.height * 0.9);
    const l = 26.0;
    for (final (c, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(c, c + Offset(l * dx, 0), p);
      canvas.drawLine(c, c + Offset(0, l * dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Stand-in photo of the customer's blue gate with the Red Ant bag in front
/// (mock — there is no real camera). [shot] 0–2 shifts the angle and light.
class DoorPhoto extends StatelessWidget {
  const DoorPhoto(this.shot, {super.key, this.live = false});
  final int shot;

  /// Viewfinder: slightly darker, like a live preview.
  final bool live;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DoorPainter(shot, live), child: const SizedBox.expand());
}

class _DoorPainter extends CustomPainter {
  const _DoorPainter(this.shot, this.live);
  final int shot;
  final bool live;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final dx = (shot - 1) * 0.04 * w;
    // Wall and floor.
    canvas.drawRect(Offset.zero & s, Paint()..color = const [Color(0xFFE9DCC5), Color(0xFFE4D3B6), Color(0xFFEFE4D0)][shot % 3]);
    final floorTop = h * 0.8;
    canvas.drawRect(Rect.fromLTRB(0, floorTop, w, h), Paint()..color = const Color(0xFFB9B2A6));
    final grout = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = 1;
    for (var x = -w; x < 2 * w; x += w / 6) {
      canvas.drawLine(Offset(x, floorTop), Offset(x + (x - w / 2) * 0.35, h), grout);
    }
    // Blue gate.
    final gate = Rect.fromLTRB(w * 0.24 + dx, h * 0.12, w * 0.76 + dx, floorTop);
    canvas.drawRect(gate.inflate(w * 0.025), Paint()..color = const Color(0xFF9C8B70));
    canvas.drawRect(gate, Paint()..color = const Color(0xFF2563EB));
    final bar = Paint()
      ..color = const Color(0xFF1D4ED8)
      ..strokeWidth = (w * 0.012).clamp(1, 6);
    for (var i = 1; i < 8; i++) {
      final x = gate.left + gate.width * i / 8;
      canvas.drawLine(Offset(x, gate.top), Offset(x, gate.bottom), bar);
    }
    canvas.drawLine(Offset(gate.left, gate.top + gate.height * 0.45), Offset(gate.right, gate.top + gate.height * 0.45), bar);
    canvas.drawLine(Offset(gate.center.dx, gate.top), Offset(gate.center.dx, gate.bottom), bar..color = const Color(0xFF1E3A8A));
    // House number plate "24B".
    final plate = Rect.fromLTWH(gate.right + w * 0.04, h * 0.2, w * 0.12, h * 0.07);
    canvas.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(w * 0.01)), Paint()..color = Colors.white);
    final tp = TextPainter(
      text: TextSpan(text: '24B', style: TextStyle(color: const Color(0xFF1E3A8A), fontSize: plate.height * 0.55, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: plate.width);
    tp.paint(canvas, plate.center - Offset(tp.width / 2, tp.height / 2));
    // Paper bag with the red band, standing in front of the gate.
    final bag = Rect.fromLTRB(w * 0.52 + dx * 1.6, h * 0.6, w * 0.7 + dx * 1.6, h * 0.9);
    canvas.drawOval(Rect.fromLTRB(bag.left - w * 0.02, bag.bottom - h * 0.02, bag.right + w * 0.03, bag.bottom + h * 0.025), Paint()..color = const Color(0x40000000));
    canvas.drawRect(bag, Paint()..color = const Color(0xFFC9A26B));
    canvas.drawRect(Rect.fromLTRB(bag.left, bag.top + bag.height * 0.35, bag.right, bag.top + bag.height * 0.55), Paint()..color = const Color(0xFFDC2626));
    canvas.drawArc(
      Rect.fromLTRB(bag.left + bag.width * 0.25, bag.top - bag.height * 0.18, bag.right - bag.width * 0.25, bag.top + bag.height * 0.18),
      3.14159,
      3.14159,
      false,
      Paint()
        ..color = const Color(0xFF8B6A3E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.01).clamp(1, 4),
    );
    // Light: evening on shot 2, and a darker live preview.
    final shade = (shot == 2 ? 0.18 : 0.0) + (live ? 0.12 : 0.0);
    if (shade > 0) canvas.drawRect(Offset.zero & s, Paint()..color = Colors.black.withValues(alpha: shade));
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.shot != shot || old.live != live;
}
