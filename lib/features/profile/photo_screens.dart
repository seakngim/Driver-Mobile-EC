import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/utils/photo_pick.dart';
import '../../core/widgets/common.dart';
import 'profile_state.dart';
import 'profile_widgets.dart';

/// P7a · Change photo sheet → P7b take photo / P7c choose photo.
Future<void> showChangePhotoSheet(BuildContext context) async {
  final choice = await showCardSheet<int>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHeader('Profile photo', subtitle: 'Customers see this photo when you deliver. New photos are checked before they go live.'),
      const SizedBox(height: 16),
      MenuCard(radius: 16, children: [
        MenuRow(
          icon: Icons.photo_camera_outlined,
          label: 'Take photo',
          sub: 'Use your camera',
          fg: AppColors.actionPrimary,
          bg: AppColors.actionPrimarySubtle,
          onTap: () => Navigator.pop(ctx, 0),
        ),
        MenuRow(
          icon: Icons.image_outlined,
          label: 'Choose from library',
          sub: PhotoPicker.supported ? 'From your photos or files' : 'Pick a recent photo',
          fg: AppColors.info,
          bg: AppColors.infoBg,
          onTap: () => Navigator.pop(ctx, 1),
        ),
      ]),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Pill('Face visible', icon: Icons.check_rounded, fg: AppColors.success, bg: AppColors.successBg),
        Pill('Plain background', icon: Icons.check_rounded, fg: AppColors.success, bg: AppColors.successBg),
        Pill('No sunglasses', icon: Icons.close_rounded, fg: AppColors.danger, bg: AppColors.dangerBg),
      ]),
      const SizedBox(height: 16),
      AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(ctx)),
    ]),
  );
  if (choice == null || !context.mounted) return;
  // Each photo screen returns the chosen photo (or null) back down the
  // stack, so "Use photo" always lands back here on Edit profile.
  // Web: real camera (P7b) / the system file picker → P7d review.
  // Elsewhere: the mock camera / gallery screens.
  final ProfilePhoto? picked;
  if (choice == 1 && PhotoPicker.supported) {
    picked = await pickRealPhoto(context);
  } else {
    picked = await Navigator.push<ProfilePhoto>(
      context,
      MaterialPageRoute<ProfilePhoto>(builder: (_) => choice == 0 ? const TakePhotoScreen() : const ChoosePhotoScreen()),
    );
  }
  if (picked == null || !context.mounted) return;
  ProfileState.instance.submitPhoto(picked);
  showToast(context, 'Photo uploaded · we’ll review it shortly');
}

/// Web "Choose from library": system file picker → checks (image, ≤10 MB,
/// ≥400 px) → P7d Move and scale. Null if cancelled or not usable.
Future<ProfilePhoto?> pickRealPhoto(BuildContext context) async {
  final bytes = await PhotoPicker.pickFile();
  if (bytes == null || !context.mounted) return null;
  final problem = await PhotoPicker.validate(bytes);
  if (!context.mounted) return null;
  if (problem != null) {
    showToast(context, problem, icon: Icons.error_outline_rounded);
    return null;
  }
  return Navigator.push<ProfilePhoto>(
    context,
    MaterialPageRoute<ProfilePhoto>(builder: (_) => ReviewPhotoScreen(photo: ProfilePhoto.real(bytes), fromLibrary: true)),
  );
}

/// Pushes [screen] and, when it returns a photo, closes [context]'s screen
/// with the same result (passes the choice back down the stack).
Future<void> _pushAndForward(BuildContext context, Widget screen) async {
  final r = await Navigator.push<ProfilePhoto>(context, MaterialPageRoute<ProfilePhoto>(builder: (_) => screen));
  if (r != null && context.mounted) Navigator.pop(context, r);
}

// Camera / review screens are dark in both modes (literal colours).
const _camBg = Color(0xFF0B1120);
const _camRaised = Color(0xFF1E293B);

/// Round translucent icon button on the dark camera screens.
class _CamButton extends StatelessWidget {
  const _CamButton({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  static const size = 40.0;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr(context, tooltip),
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: size, height: size, child: Icon(icon, color: Colors.white, size: size * 0.5)),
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          _CamButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: () => Navigator.pop(context)),
          Expanded(
            child: T(title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(color: Colors.white)),
          ),
          trailing ?? const SizedBox(width: 40),
        ]),
      );
}

/// P7b · Take profile photo (mock camera).
class TakePhotoScreen extends StatefulWidget {
  const TakePhotoScreen({super.key});

  @override
  State<TakePhotoScreen> createState() => _TakePhotoScreenState();
}

class _TakePhotoScreenState extends State<TakePhotoScreen> {
  bool _flash = false, _front = true;

  @override
  Widget build(BuildContext context) {
    if (PhotoPicker.supported) return const _RealCameraScreen();
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(children: [
          _CamHeader(
            title: 'Take profile photo',
            trailing: _CamButton(
              icon: _flash ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              tooltip: 'Flash',
              onTap: () => setState(() => _flash = !_flash),
            ),
          ),
          Expanded(
            flex: 5,
            child: Stack(fit: StackFit.expand, children: [
              Transform.flip(
                flipX: !_front,
                child: const ColorFiltered(
                  colorFilter: ColorFilter.mode(Color(0x8C1F2937), BlendMode.srcATop),
                  child: MockPortrait(5, radius: 0),
                ),
              ),
              const Center(child: FractionallySizedBox(widthFactor: 0.62, heightFactor: 0.82, child: CustomPaint(painter: _DashedOval()))),
            ]),
          ),
          const SizedBox(height: 24),
          T('Fit your face inside the oval', textAlign: TextAlign.center, style: AppText.bodyStrong.copyWith(color: Colors.white)),
          const SizedBox(height: 4),
          T('Good light · look at the camera · no helmet', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.slate400)),
          const Spacer(flex: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Tooltip(
                message: tr(context, 'Choose from library'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pushAndForward(context, const ChoosePhotoScreen()),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 2)),
                    child: const MockPortrait(0, radius: 8),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: tr(context, 'Take photo'),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _pushAndForward(context, const ReviewPhotoScreen(photo: ProfilePhoto.mock(2))),
                  child: Container(
                    width: 76,
                    height: 76,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
                    child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                  ),
                ),
              ),
              _CamButton(icon: Icons.cameraswitch_outlined, tooltip: 'Switch camera', onTap: () => setState(() => _front = !_front)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DashedOval extends CustomPainter {
  const _DashedOval();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path()..addOval(Offset.zero & size);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 10), paint);
        d += 18;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOval old) => false;
}

/// P7c · Choose photo — Recents / Selfies / Favourites (mock gallery).
class ChoosePhotoScreen extends StatefulWidget {
  const ChoosePhotoScreen({super.key});

  @override
  State<ChoosePhotoScreen> createState() => _ChoosePhotoScreenState();
}

class _ChoosePhotoScreenState extends State<ChoosePhotoScreen> {
  int _tab = 0;
  int? _selected;

  static const _tabs = ['Recents', 'Selfies', 'Favourites'];
  static const _albums = <List<int>>[
    [0, 1, 2, 3, 4, 5, 6, 7, 8],
    [2, 5, 7, 1],
    [],
  ];

  void _pick(int portrait) {
    setState(() => _selected = portrait);
    _pushAndForward(context, ReviewPhotoScreen(photo: ProfilePhoto.mock(portrait)));
  }

  @override
  Widget build(BuildContext context) {
    final items = _albums[_tab];
    return Scaffold(
      backgroundColor: AppColors.bgMuted,
      appBar: const AppTopBar('Choose photo'),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(top: 14, bottom: 24),
          children: [
            FilterChips(labels: _tabs, selected: _tab, dark: true, onSelected: (i) => setState(() => _tab = i)),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const EmptyState(icon: Icons.favorite_border_rounded, title: 'No favourites yet', body: 'Tap ♡ on any photo in your gallery to see it here.')
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  children: [
                    for (final i in items)
                      Semantics(
                        button: true,
                        selected: _selected == i,
                        child: GestureDetector(
                          onTap: () => _pick(i),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _selected == i ? AppColors.actionPrimary : Colors.transparent, width: 3),
                            ),
                            child: MockPortrait(i, radius: _selected == i ? 9 : 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: InfoAlert('Use a recent photo of just you, facing the camera. Customers see it when you deliver.'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// P7d · Review photo — move and scale inside the circle, then submit.
class ReviewPhotoScreen extends StatelessWidget {
  const ReviewPhotoScreen({super.key, required this.photo, this.fromLibrary = false});
  final ProfilePhoto photo;

  /// Opened from the file picker: the second button is "Choose another".
  final bool fromLibrary;

  /// Returns the photo to the screen that opened the review; the chain pops
  /// back to Edit profile, which saves it and shows the toast (P7f).
  void _use(BuildContext context) => Navigator.pop(context, photo);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(children: [
          const _CamHeader(title: 'Move and scale'),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final d = (c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight) * 0.82;
              return Stack(alignment: Alignment.center, children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 3,
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.mode(Color(0x66000000), BlendMode.darken),
                      child: ProfilePhotoView(photo, radius: 0, fit: BoxFit.contain),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Container(
                    width: d,
                    height: d,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                    child: ProfilePhotoView(photo, circle: true),
                  ),
                ),
              ]);
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _camRaised.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                for (final t in const ['Face clearly visible', 'Good lighting', 'No sunglasses, mask or helmet'])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.green400),
                      const SizedBox(width: 10),
                      Expanded(child: T(t, style: AppText.body.copyWith(color: Colors.white))),
                    ]),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(children: [
              AppButton(label: 'Use photo', onPressed: () => _use(context)),
              const SizedBox(height: 10),
              AppButton(
                label: fromLibrary ? 'Choose another' : 'Retake',
                type: ButtonType.ghost,
                onPressed: fromLibrary
                    ? () async {
                        // Pick again; a new choice replaces this review.
                        final again = await pickRealPhoto(context);
                        if (again != null && context.mounted) Navigator.pop(context, again);
                      }
                    : () => Navigator.pop(context),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// P7b on web — the real camera (getUserMedia) with the face oval. The first
/// time, the browser asks for camera permission. Shutter → P7d review;
/// Retake comes back here with the camera on again.
class _RealCameraScreen extends StatefulWidget {
  const _RealCameraScreen();

  @override
  State<_RealCameraScreen> createState() => _RealCameraScreenState();
}

class _RealCameraScreenState extends State<_RealCameraScreen> {
  final _cam = PhotoPicker.createCamera();
  CameraStart? _state; // null = starting
  bool _front = true, _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _cam.stop();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _state = null);
    final r = await _cam.start(front: _front);
    if (mounted) setState(() => _state = r);
  }

  Future<void> _shoot() async {
    if (_busy || _state != CameraStart.ok) return;
    setState(() => _busy = true);
    final bytes = await _cam.capture();
    if (!mounted) return;
    setState(() => _busy = false);
    if (bytes == null) {
      showToast(context, 'Camera isn’t ready yet · try again', icon: Icons.info_outline_rounded);
      return;
    }
    _cam.stop(); // light off while reviewing
    final r = await Navigator.push<ProfilePhoto>(
      context,
      MaterialPageRoute<ProfilePhoto>(builder: (_) => ReviewPhotoScreen(photo: ProfilePhoto.real(bytes))),
    );
    if (!mounted) return;
    if (r != null) {
      Navigator.pop(context, r);
    } else {
      _start(); // Retake
    }
  }

  Future<void> _library() async {
    _cam.stop();
    final r = await pickRealPhoto(context);
    if (!mounted) return;
    if (r != null) {
      Navigator.pop(context, r);
    } else {
      _start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = _state == CameraStart.ok;
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(children: [
          const _CamHeader(title: 'Take profile photo'),
          Expanded(
            flex: 5,
            child: Stack(fit: StackFit.expand, children: [
              if (_state != CameraStart.denied && _state != CameraStart.noCamera && _state != CameraStart.failed) _cam.view(),
              if (ok)
                const IgnorePointer(
                  child: Center(child: FractionallySizedBox(widthFactor: 0.62, heightFactor: 0.82, child: CustomPaint(painter: _DashedOval()))),
                ),
              if (_state == null) const Center(child: CircularProgressIndicator(color: Colors.white)),
              if (_state != null && !ok) _problem(),
            ]),
          ),
          const SizedBox(height: 24),
          T(ok ? 'Fit your face inside the oval' : 'Camera is off', textAlign: TextAlign.center, style: AppText.bodyStrong.copyWith(color: Colors.white)),
          const SizedBox(height: 4),
          T('Good light · look at the camera · no helmet', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.slate400)),
          const Spacer(flex: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _CamButton(icon: Icons.photo_library_outlined, tooltip: 'Choose from library', onTap: _library),
              Semantics(
                button: true,
                label: tr(context, 'Take photo'),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: ok && !_busy ? _shoot : null,
                  child: Opacity(
                    opacity: ok ? 1 : 0.4,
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
              _CamButton(
                icon: Icons.cameraswitch_outlined,
                tooltip: 'Switch camera',
                onTap: () {
                  _front = !_front;
                  _start();
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Permission denied / no camera / other error — with a way forward.
  Widget _problem() {
    final (title, body) = switch (_state) {
      CameraStart.denied => (
          'Camera access is blocked',
          'Allow the camera for this site (lock icon in the address bar), then try again — or choose a photo instead.'
        ),
      CameraStart.noCamera => ('No camera found', 'Connect a camera, or choose a photo from your files instead.'),
      _ => ('Camera didn’t start', 'Close other apps using the camera and try again, or choose a photo instead.'),
    };
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.no_photography_outlined, size: 44, color: AppColors.slate400),
        const SizedBox(height: 14),
        T(title, textAlign: TextAlign.center, style: AppText.title.copyWith(color: Colors.white)),
        const SizedBox(height: 6),
        T(body, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.slate400)),
        const SizedBox(height: 18),
        AppButton(label: 'Choose from library', icon: Icons.photo_library_outlined, onPressed: _library),
        const SizedBox(height: 10),
        AppButton(label: 'Try again', type: ButtonType.ghost, onPressed: _start),
      ]),
    );
  }
}
