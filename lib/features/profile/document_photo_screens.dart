import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import 'profile_widgets.dart';

/// Document photos for P8 (renew licence / any document): camera with a card
/// frame → or pick from recent photos → check the photo → back to P8, which
/// shows the upload progress and a thumbnail. Front-end only: [DocCard]
/// draws a stand-in card instead of a real camera image.

/// A captured / chosen document photo.
typedef DocShot = ({bool front, bool blurry, int tilt});

enum DocPhotoAction { retake, delete }

const _camBg = Color(0xFF0B1120);
const _camRaised = Color(0xFF1E293B);
const _cardRatio = 85.6 / 54; // ID-1 card

/// Opens the camera for one side. Returns the photo the driver kept, or null.
/// [selfie]: a portrait of the driver holding the ID (oval frame) instead of
/// a card. [title]: camera title (defaults to Front side / Back side).
Future<DocShot?> takeDocPhoto(BuildContext context, {required String docName, required bool front, bool selfie = false, String? title}) =>
    Navigator.push<DocShot>(
      context,
      MaterialPageRoute(builder: (_) => _DocCamera(docName: docName, front: front, selfie: selfie, title: title)),
    );

/// "Choose from gallery": recent photos → check the photo. Retake there
/// opens the camera instead. Returns the photo kept, or null.
Future<DocShot?> pickDocFromGallery(BuildContext context, {required String docName, required bool front, bool selfie = false, String? title}) async {
  final shot = await Navigator.push<DocShot>(
    context,
    MaterialPageRoute(builder: (_) => _DocLibrary(docName: docName, front: front, selfie: selfie)),
  );
  if (shot == null || !context.mounted) return null;
  final keep = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => _DocReview(docName: docName, shot: shot, expectFront: front, selfie: selfie)),
  );
  if (keep == true) return shot;
  if (keep == false && context.mounted) return takeDocPhoto(context, docName: docName, front: front, selfie: selfie, title: title);
  return null;
}

/// The stand-in photo for a shot: a card, or a selfie holding the card.
class DocImage extends StatelessWidget {
  const DocImage({super.key, required this.docName, required this.shot, this.selfie = false, this.fit = false});
  final String docName;
  final DocShot shot;
  final bool selfie;

  /// Fill the parent (thumbnails) instead of keeping the photo's shape.
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final img = selfie
        ? _Selfie(docName: docName, blurry: shot.blurry, tilt: shot.tilt)
        : DocCard(docName: docName, front: shot.front, tilt: shot.tilt, blurry: shot.blurry);
    if (fit) return selfie ? FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: 240, height: 320, child: img)) : img;
    return AspectRatio(aspectRatio: selfie ? 3 / 4 : _cardRatio, child: img);
  }
}

/// Mock selfie: the driver's portrait with the ID held up beside the face.
class _Selfie extends StatelessWidget {
  const _Selfie({required this.docName, required this.blurry, required this.tilt});
  final String docName;
  final bool blurry;
  final int tilt;

  @override
  Widget build(BuildContext context) {
    final img = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(fit: StackFit.expand, children: [
        const MockPortrait(3, radius: 0),
        Align(
          alignment: Alignment(0.95, 0.75 - tilt * 0.08),
          child: FractionallySizedBox(
            widthFactor: 0.5,
            child: Transform.rotate(
              angle: -0.12 + tilt * 0.04,
              child: const AspectRatio(aspectRatio: _cardRatio, child: DocCard(docName: 'National ID card', front: true)),
            ),
          ),
        ),
      ]),
    );
    return blurry ? ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6), child: img) : img;
  }
}

/// Full-screen view of an uploaded side with Retake / Delete.
Future<DocPhotoAction?> showDocPhoto(BuildContext context, {required String docName, required DocShot shot}) =>
    Navigator.push<DocPhotoAction>(context, MaterialPageRoute(builder: (_) => _DocViewer(docName: docName, shot: shot)));

// ── Camera ────────────────────────────────────────────────────────
class _DocCamera extends StatefulWidget {
  const _DocCamera({required this.docName, required this.front, this.selfie = false, this.title});
  final String docName;
  final String? title;
  final bool front, selfie;

  @override
  State<_DocCamera> createState() => _DocCameraState();
}

class _DocCameraState extends State<_DocCamera> {
  bool _flash = false, _shutter = false;
  static int _tilt = 0;

  Future<void> _review(DocShot shot) async {
    final keep = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _DocReview(docName: widget.docName, shot: shot, expectFront: widget.front, selfie: widget.selfie)),
    );
    if (keep == true && mounted) Navigator.pop(context, shot);
  }

  Future<void> _capture() async {
    if (_shutter) return;
    setState(() => _shutter = true);
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _shutter = false);
    await _review((front: widget.front, blurry: false, tilt: _tilt++ % 3));
  }

  Future<void> _library() async {
    final shot = await Navigator.push<DocShot>(
      context,
      MaterialPageRoute(builder: (_) => _DocLibrary(docName: widget.docName, front: widget.front, selfie: widget.selfie)),
    );
    if (shot != null && mounted) await _review(shot);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _camBg,
        body: SafeArea(
          child: Column(children: [
            _CamHeader(
              title: widget.title ?? (widget.front ? 'Front side' : 'Back side'),
              trailing: _CamButton(
                icon: _flash ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                tooltip: 'Flash',
                onTap: () => setState(() => _flash = !_flash),
              ),
            ),
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                if (widget.selfie) ...[
                  // Front camera: the driver holding the ID.
                  Opacity(opacity: 0.9, child: _Selfie(docName: widget.docName, blurry: false, tilt: _tilt % 3)),
                  const IgnorePointer(child: CustomPaint(painter: _OvalFrame())),
                ] else ...[
                  // Table-top "live" preview behind the frame.
                  const ColoredBox(color: Color(0xFF3F3A33)),
                  Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.86,
                      child: AspectRatio(
                        aspectRatio: _cardRatio,
                        child: Opacity(opacity: 0.85, child: DocCard(docName: widget.docName, front: widget.front, tilt: _tilt % 3)),
                      ),
                    ),
                  ),
                  // Dim everything outside the card frame.
                  const IgnorePointer(child: CustomPaint(painter: _CardFrame())),
                ],
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _shutter ? 1 : 0,
                  child: const IgnorePointer(child: ColoredBox(color: Colors.white)),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: T(
                widget.selfie
                    ? 'Fit your face in the oval and hold your ID next to it'
                    : (widget.front ? 'Fit the front of the card inside the frame' : 'Fit the back of the card inside the frame'),
                textAlign: TextAlign.center,
                style: AppText.bodyStrong.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(height: 4),
            T(widget.selfie ? 'No hat or sunglasses · ID text readable' : 'All 4 corners visible · no glare · text readable',
                textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.slate400)),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 18, 32, 20),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Tooltip(
                  message: tr(context, 'Choose from library'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _library,
                    child: Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 2)),
                      child: const Icon(Icons.photo_library_outlined, color: Colors.white, size: 20),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: tr(context, 'Take photo'),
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
                const SizedBox(width: 44),
              ]),
            ),
          ]),
        ),
      );
}

// ── Recent photos (library) ───────────────────────────────────────
class _DocLibrary extends StatelessWidget {
  const _DocLibrary({required this.docName, required this.front, this.selfie = false});
  final String docName;
  final bool front, selfie;

  @override
  Widget build(BuildContext context) {
    // The photo of the other side, a blurry one and a good one.
    final shots = <DocShot>[
      (front: front, blurry: false, tilt: 1),
      (front: front, blurry: true, tilt: 2),
      // A selfie has no "other side".
      (front: selfie ? front : !front, blurry: false, tilt: 0),
      (front: front, blurry: false, tilt: 0),
    ];
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _CamHeader(title: 'Recent photos'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: T(selfie ? 'Pick a clear selfie with your ID.' : 'Pick a clear photo of the right side.', style: AppText.caption.copyWith(color: AppColors.slate400)),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1,
              children: [
                for (final s in shots)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.pop(context, s),
                    child: Container(
                      decoration: BoxDecoration(color: const Color(0xFF3F3A33), borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.all(12),
                      alignment: Alignment.center,
                      child: DocImage(docName: docName, shot: s, selfie: selfie),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Review ────────────────────────────────────────────────────────
class _DocReview extends StatelessWidget {
  const _DocReview({required this.docName, required this.shot, required this.expectFront, this.selfie = false});
  final String docName;
  final DocShot shot;
  final bool selfie;

  /// The side the driver is uploading (a library photo may show the other one).
  final bool expectFront;

  @override
  Widget build(BuildContext context) {
    final rightSide = shot.front == expectFront;
    final checks = selfie
        ? <(String, bool)>[
            ('Face clearly visible', !shot.blurry),
            ('ID held next to your face', true),
            ('Text on the ID is readable', !shot.blurry),
          ]
        : <(String, bool)>[
            (expectFront ? 'Shows the front side' : 'Shows the back side', rightSide),
            ('All 4 corners visible', true),
            ('Text is readable', !shot.blurry),
            ('No glare or shadow', !shot.blurry),
          ];
    final ok = checks.every((c) => c.$2);
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(children: [
          const _CamHeader(title: 'Check the photo'),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DocImage(docName: docName, shot: shot, selfie: selfie),
              ),
            ),
          ),
          if (!ok)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0x33DC2626), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(rightSide ? Icons.blur_on_rounded : Icons.flip_rounded, color: AppColors.red300, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: T(
                        !rightSide
                            ? (expectFront ? 'This is the back of the card. Take a photo of the front.' : 'This is the front of the card. Take a photo of the back.')
                            : 'This photo is too blurry to read. Retake it in good light and hold the phone still.',
                        style: AppText.label.copyWith(color: Colors.white, fontWeight: FontWeight.w500)),
                  ),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _camRaised.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                for (final (t, good) in checks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Icon(good ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
                          size: 18, color: good ? AppColors.green400 : AppColors.red300),
                      const SizedBox(width: 10),
                      Expanded(child: T(t, style: AppText.body.copyWith(color: Colors.white))),
                    ]),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              Expanded(child: _DarkButton(icon: Icons.refresh_rounded, label: 'Retake', onTap: () => Navigator.pop(context, false))),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(label: 'Use photo', icon: Icons.check_rounded, onPressed: ok ? () => Navigator.pop(context, true) : null),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Viewer ────────────────────────────────────────────────────────
class _DocViewer extends StatelessWidget {
  const _DocViewer({required this.docName, required this.shot});
  final String docName;
  final DocShot shot;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _camBg,
        body: SafeArea(
          child: Column(children: [
            _CamHeader(title: shot.front ? 'Front side' : 'Back side'),
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AspectRatio(aspectRatio: _cardRatio, child: DocCard(docName: docName, front: shot.front, tilt: shot.tilt)),
                  ),
                ),
              ),
            ),
            T('Pinch to zoom', style: AppText.caption.copyWith(color: AppColors.slate400)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(children: [
                Expanded(
                  child: _DarkButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete photo',
                    color: AppColors.red300,
                    onTap: () => Navigator.pop(context, DocPhotoAction.delete),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DarkButton(icon: Icons.photo_camera_outlined, label: 'Retake', onTap: () => Navigator.pop(context, DocPhotoAction.retake)),
                ),
              ]),
            ),
          ]),
        ),
      );
}

// ── Stand-in document card ────────────────────────────────────────
/// A generic mock ID-style card (not a real government design): front has a
/// photo, name and number lines; back has categories and a barcode.
class DocCard extends StatelessWidget {
  const DocCard({super.key, required this.docName, required this.front, this.tilt = 0, this.blurry = false});
  final String docName;
  final bool front, blurry;
  final int tilt;

  @override
  Widget build(BuildContext context) {
    final card = FittedBox(
      child: SizedBox(
        width: 342,
        height: 216,
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE0F2FE), Color(0xFFF8FAFC), Color(0xFFFCE7F3)],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 4))],
          ),
          clipBehavior: Clip.antiAlias,
          child: front ? _front() : _back(),
        ),
      ),
    );
    final turned = Transform.rotate(angle: (tilt - 1) * 0.02, child: card);
    return blurry ? ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6), child: turned) : turned;
  }

  Widget _bar(double w, {double h = 7, Color c = const Color(0xFF94A3B8)}) =>
      Container(width: w, height: h, margin: const EdgeInsets.only(bottom: 7), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)));

  Widget _front() => Column(children: [
        Container(
          height: 34,
          color: const Color(0xFF1E3A8A),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          child: Text(docName.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(width: 92, height: 118, child: MockPortrait(2, radius: 6)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('SOKHA CHAN', style: TextStyle(color: Color(0xFF0F172A), fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text('DL-0417 2291', style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1)),
                  const SizedBox(height: 10),
                  _bar(150),
                  _bar(120),
                  _bar(160),
                  const Spacer(),
                  Row(children: [
                    _bar(60, h: 18, c: const Color(0xFFCBD5E1)),
                    const SizedBox(width: 8),
                    _bar(60, h: 18, c: const Color(0xFFCBD5E1)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ]);

  Widget _back() => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (final c in ['A1', 'A', 'B1', 'B'])
              Container(
                width: 48,
                height: 30,
                margin: const EdgeInsets.only(right: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFF94A3B8)), borderRadius: BorderRadius.circular(4)),
                child: Text(c, style: const TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.w800, fontSize: 13)),
              ),
          ]),
          const SizedBox(height: 14),
          _bar(260),
          _bar(220),
          _bar(240),
          const Spacer(),
          // Barcode.
          SizedBox(
            height: 40,
            child: Row(children: [
              for (var i = 0; i < 46; i++)
                Container(width: (i * 7) % 3 + 1.0, height: 40, margin: const EdgeInsets.only(right: 3), color: const Color(0xFF0F172A)),
            ]),
          ),
        ]),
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

/// Darkens the viewfinder outside a card-shaped window and draws its corners.
class _CardFrame extends CustomPainter {
  const _CardFrame();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * 0.86, h = w / _cardRatio;
    final r = Rect.fromCenter(center: s.center(Offset.zero), width: w, height: h).inflate(8);
    final hole = RRect.fromRectAndRadius(r, const Radius.circular(16));
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), Path()..addRRect(hole)),
      Paint()..color = const Color(0x99000000),
    );
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 26.0;
    for (final (c, dx, dy) in [(r.topLeft, 1.0, 1.0), (r.topRight, -1.0, 1.0), (r.bottomLeft, 1.0, -1.0), (r.bottomRight, -1.0, -1.0)]) {
      canvas.drawLine(c, c + Offset(l * dx, 0), p);
      canvas.drawLine(c, c + Offset(0, l * dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Selfie frame: darkens around an oval for the face.
class _OvalFrame extends CustomPainter {
  const _OvalFrame();

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromCenter(center: Offset(s.width * 0.42, s.height * 0.42), width: s.width * 0.56, height: s.height * 0.56);
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), Path()..addOval(r)),
      Paint()..color = const Color(0x59000000),
    );
    canvas.drawOval(
      r,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
