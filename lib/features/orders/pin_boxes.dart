import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

enum PinState { typing, wrong, ok }

/// Four PIN boxes driven by one real (transparent) text field, so typing,
/// backspace, paste and the number keyboard all work. The box being typed
/// into shows a blinking caret; wrong → red + shake; ok → green.
class PinBoxes extends StatefulWidget {
  const PinBoxes({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.state,
    required this.onChanged,
    this.shakeKey = 0,
    this.enabled = true,
    this.length = 4,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final PinState state;
  final ValueChanged<String> onChanged;

  /// Change it to shake the boxes (e.g. the wrong-attempt count).
  final int shakeKey;
  final bool enabled;
  final int length;

  @override
  State<PinBoxes> createState() => _PinBoxesState();
}

class _PinBoxesState extends State<PinBoxes> with TickerProviderStateMixin {
  late final _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(PinBoxes old) {
    super.didUpdateWidget(old);
    if (widget.shakeKey != old.shakeKey && widget.shakeKey > 0) {
      _shake.forward(from: 0);
      HapticFeedback.mediumImpact();
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_refresh);
    widget.controller.removeListener(_refresh);
    _caret.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final focused = widget.focusNode.hasFocus;
    final st = widget.state;

    Widget box(int i) {
      final filled = i < text.length;
      final current = focused && st == PinState.typing && i == math.min(text.length, widget.length - 1) && !(filled && i == widget.length - 1);
      final (Color border, double width, Color bg) = switch (st) {
        PinState.ok => (AppColors.success, 1.5, AppColors.successBg),
        PinState.wrong => (AppColors.danger, 1.5, AppColors.dangerBg),
        PinState.typing when current => (AppColors.textPrimary, 2.0, AppColors.bgCanvas),
        PinState.typing when filled => (AppColors.borderStrong, 1.5, AppColors.bgCanvas),
        _ => (AppColors.borderDefault, 1.5, widget.enabled ? AppColors.bgCanvas : AppColors.bgMuted),
      };
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border, width: width),
        ),
        child: filled
            ? Text(text[i], style: AppText.h2.copyWith(fontWeight: FontWeight.w700, color: st == PinState.wrong ? AppColors.danger : AppColors.textPrimary))
            : current
                ? FadeTransition(
                    opacity: _caret.drive(TweenSequence([
                      TweenSequenceItem(tween: ConstantTween(1.0), weight: 1),
                      TweenSequenceItem(tween: ConstantTween(0.0), weight: 1),
                    ])),
                    child: Container(width: 2, height: 24, color: AppColors.textPrimary),
                  )
                : null,
      );
    }

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 6) * 10 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Stack(children: [
        Row(children: [
          for (var i = 0; i < widget.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: box(i)),
          ],
        ]),
        // The real input on top: invisible text, no caret, catches taps.
        Positioned.fill(
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            enabled: widget.enabled,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: widget.length,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: widget.onChanged,
            showCursor: false,
            enableInteractiveSelection: false,
            style: const TextStyle(color: Colors.transparent, fontSize: 1),
            cursorColor: Colors.transparent,
            decoration: const InputDecoration(
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              isCollapsed: true,
            ),
          ),
        ),
      ]),
    );
  }
}
