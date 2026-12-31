import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import '../orders/new_order_screen.dart';

// The camera view is dark in both modes (Figma SQ1).
const _camBg = Color(0xFF0B1120);
const _red = Color(0xFFEF4444);

/// SQ1 · Scan order QR — mock camera. Tap the frame (or "Scan from photo") to
/// simulate a scan; "Enter order code instead" looks the order up by id.
class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> with SingleTickerProviderStateMixin {
  late final _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  bool _flash = false, _scanning = false;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  /// Mock scan: matches the current job if there is one, else the newest offer.
  Future<void> _scan() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _scanning = false);
    final s = DriverStore.instance;
    final id = s.current?.id ?? s.offers.firstOrNull?.id;
    if (id == null) {
      showToast(context, 'No order found for this QR code', icon: Icons.error_outline_rounded);
      return;
    }
    _openOrder(id);
  }

  void _openOrder(String id) {
    final s = DriverStore.instance;
    if (s.current?.id == id) {
      showToast(context, trn(context, 'Order {id} confirmed — it matches your pickup', {'id': id}));
      Navigator.pop(context);
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => NewOrderScreen(jobId: id)));
  }

  Future<void> _enterCode() async {
    final id = await showCardSheet<String>(context, builder: (_) => const _CodeSheet());
    if (id != null && mounted) _openOrder(id);
  }

  @override
  Widget build(BuildContext context) {
    final round = BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle);
    return Scaffold(
      backgroundColor: _camBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -0.2), radius: 0.9, colors: [Color(0xFF353B4A), _camBg]),
        ),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                Tooltip(
                  message: tr(context, 'Close'),
                  child: InkResponse(
                    onTap: () => Navigator.maybePop(context),
                    child: Container(width: 44, height: 44, decoration: round, child: const Icon(Icons.close_rounded, color: Colors.white, size: 20)),
                  ),
                ),
                Expanded(child: T('Scan order QR', textAlign: TextAlign.center, style: AppText.title.copyWith(color: Colors.white))),
                Tooltip(
                  message: tr(context, _flash ? 'Flash on' : 'Flash off'),
                  child: InkResponse(
                    onTap: () => setState(() => _flash = !_flash),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: _flash ? const BoxDecoration(color: Color(0xFFFACC15), shape: BoxShape.circle) : round,
                      child: Icon(_flash ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: _flash ? _camBg : Colors.white, size: 20),
                    ),
                  ),
                ),
              ]),
            ),
            const Spacer(flex: 2),
            Semantics(
              button: true,
              label: tr(context, 'Tap to scan'),
              child: GestureDetector(
                onTap: _scan,
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: CustomPaint(
                    painter: _CornersPainter(),
                    child: _scanning
                        ? const Center(child: SizedBox(width: 36, height: 36, child: CircularProgressIndicator(color: _red, strokeWidth: 3)))
                        : AnimatedBuilder(
                            animation: _line,
                            builder: (context, _) => Align(
                              alignment: Alignment(0, -0.75 + 1.5 * _line.value),
                              child: Container(
                                height: 3,
                                margin: const EdgeInsets.symmetric(horizontal: 18),
                                decoration: BoxDecoration(
                                  color: _red,
                                  borderRadius: BorderRadius.circular(2),
                                  boxShadow: const [BoxShadow(color: Color(0x99EF4444), blurRadius: 10)],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(children: [
                T(_scanning ? 'Scanning…' : 'Point the camera at the QR code on the order bag',
                    textAlign: TextAlign.center, style: AppText.bodyStrong.copyWith(color: Colors.white, fontSize: 15)),
                const SizedBox(height: 6),
                T('Used at pickup to confirm you have the right order', textAlign: TextAlign.center, style: AppText.label.copyWith(color: const Color(0xFF94A3B8), fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                T('Tap the frame to scan', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: const Color(0xFF64748B))),
              ]),
            ),
            const Spacer(flex: 3),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _enterCode,
                  child: SizedBox(
                    height: 54,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.key_outlined, color: _camBg, size: 20),
                      const SizedBox(width: 10),
                      Flexible(child: T('Enter order code instead', style: AppText.button.copyWith(color: _camBg), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                showToast(context, 'Reading QR code from photo…', icon: Icons.image_outlined);
                _scan();
              },
              icon: const Icon(Icons.image_outlined, size: 16, color: Color(0xFF94A3B8)),
              label: T('Scan from photo', style: AppText.label.copyWith(color: const Color(0xFF94A3B8), fontWeight: FontWeight.w500)),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}

class _CornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const len = 46.0, r = 18.0;
    final p = Paint()
      ..color = _red
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    final path = Path()
      // top-left
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..lineTo(len, 0)
      // top-right
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, len)
      // bottom-right
      ..moveTo(w, h - len)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(w - len, h)
      // bottom-left
      ..moveTo(len, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, h - len);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_CornersPainter old) => false;
}

/// Manual order code entry (field always opens empty).
class _CodeSheet extends StatefulWidget {
  const _CodeSheet();

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _find() {
    var code = _ctrl.text.trim().toUpperCase().replaceAll('#', '');
    if (RegExp(r'^\d+$').hasMatch(code)) code = 'RA-$code';
    final job = DriverStore.instance.job(code);
    if (job == null) {
      setState(() => _error = 'No order found with this code');
      return;
    }
    Navigator.pop(context, job.id);
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetHeader('Enter order code', subtitle: 'The code is printed under the QR on the order bag.', icon: Icons.key_outlined, inline: true),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Order code',
          hint: 'e.g. RA-48231',
          controller: _ctrl,
          error: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 16),
        AppButton(label: 'Find order', onPressed: _find),
        const SizedBox(height: 10),
        AppButton(label: 'Cancel', type: ButtonType.ghost, onPressed: () => Navigator.pop(context)),
      ]);
}
