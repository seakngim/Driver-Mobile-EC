import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/common.dart';
import 'chat_screen.dart';

/// C2 · Order — Calling customer (masked call, timer, mute / speaker / end).
/// Dark in both modes. Mock: connects after 3 s.
class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.jobId, required this.name, required this.initials, this.isStore = false});
  final String jobId, name, initials;
  final bool isStore;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  static const _bg = Color(0xFF0F172A);
  static const _raised = Color(0xFF1E293B);
  static const _muted = Color(0xFF94A3B8);
  static const _green = Color(0xFF16A34A);

  late final Timer _timer;
  int _ticks = 0;
  bool _mute = false, _speaker = false;

  static const _ringFor = 3;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _ticks++));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  bool get _connected => _ticks >= _ringFor;
  int get _talk => _connected ? _ticks - _ringFor : 0;

  void _end() {
    final talked = _talk;
    Navigator.pop(context);
    showToast(context, talked > 0 ? trn(context, 'Call ended · {t}', {'t': _mmss(talked)}) : tr(context, 'Call cancelled'), icon: Icons.call_end_rounded);
  }

  String _mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    Widget control(IconData icon, String label, bool on, VoidCallback onTap) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: on ? Colors.white : _raised,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 64, height: 64, child: Icon(icon, size: 24, color: on ? _bg : Colors.white)),
          ),
        ),
        const SizedBox(height: 8),
        T(
          label,
          style: AppText.label.copyWith(color: _muted, fontWeight: FontWeight.w500),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 60,
            child: Center(
              child: IgnorePointer(
                child: Container(
                  width: 460,
                  height: 460,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [_green.withValues(alpha: 0.28), _green.withValues(alpha: 0)]),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                Container(
                  width: 132,
                  height: 132,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _green, width: 2),
                  ),
                  child: Container(
                    width: 108,
                    height: 108,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: widget.isStore ? const Color(0xFFFEF2F2) : const Color(0xFFE0F2FE), shape: BoxShape.circle),
                    child: Text(
                      widget.initials,
                      style: AppText.display.copyWith(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: widget.isStore ? AppColors.actionPrimary : const Color(0xFF0EA5E9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    widget.name,
                    textAlign: TextAlign.center,
                    style: AppText.h1.copyWith(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _connected ? _mmss(_talk) : tr(context, 'Calling… · via Red Ant'),
                  style: AppText.bodyLarge.copyWith(color: _green, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 14),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: _raised, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified_user_outlined, size: 14, color: _muted),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          trn(context, 'Your number is hidden · Order {id}', {'id': widget.jobId}),
                          maxLines: 2,
                          style: AppText.caption.copyWith(color: _muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      control(_mute ? Icons.mic_off_outlined : Icons.mic_none_rounded, 'Mute', _mute, () => setState(() => _mute = !_mute)),
                      control(Icons.volume_up_outlined, 'Speaker', _speaker, () => setState(() => _speaker = !_speaker)),
                      control(Icons.chat_bubble_outline_rounded, 'Message', false, () {
                        Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => ChatScreen(jobId: widget.jobId)));
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                Material(
                  color: const Color(0xFFDC2626),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _end,
                    child: const SizedBox(width: 72, height: 72, child: Icon(Icons.call_end_rounded, size: 30, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 8),
                T(
                  'End call',
                  style: AppText.label.copyWith(color: _muted, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
