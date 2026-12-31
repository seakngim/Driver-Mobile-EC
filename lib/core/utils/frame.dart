import 'package:flutter/material.dart';

/// Web / desktop framing. Phones (< 600 dp) use the whole width. Wider
/// windows centre every screen at [DriverFrame.contentWidth] on the app
/// surface colour (see main.dart). A screen wrapped in [FullBleed] uses the whole
/// window while it is the top route (e.g. Sign in, Become a driver on
/// tablets); screens pushed over it keep the phone column.
abstract final class DriverFrame {
  static final fullBleed = ValueNotifier<bool>(false);

  /// Phone column width (kept for reference / narrow previews).
  static const phoneWidth = 430.0;

  /// Tablet / desktop content width for every screen that isn't
  /// [FullBleed]: full width up to here, then centred with the page's own
  /// surface colour on both sides (no dark side bars).
  static const contentWidth = 880.0;

  static final _active = <Object>{};

  static void _report(Object owner, bool on) {
    on ? _active.add(owner) : _active.remove(owner);
    final v = _active.isNotEmpty;
    if (fullBleed.value != v) fullBleed.value = v;
  }
}

/// Asks for the full-window frame while this route is current.
class FullBleed extends StatefulWidget {
  const FullBleed({super.key, required this.child});
  final Widget child;

  @override
  State<FullBleed> createState() => _FullBleedState();
}

class _FullBleedState extends State<FullBleed> {
  final _token = Object();

  @override
  Widget build(BuildContext context) {
    // ModalRoute.of rebuilds this when the route stops / starts being current.
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    // After the frame: the app frame can't rebuild mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) DriverFrame._report(_token, current);
    });
    return widget.child;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) => DriverFrame._report(_token, false));
    super.dispose();
  }
}
