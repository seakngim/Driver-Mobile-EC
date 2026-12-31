import 'package:flutter/widgets.dart';

/// One set of breakpoints for the whole driver app.
abstract final class Breakpoints {
  /// Phone < 600 dp ≤ tablet.
  static const tablet = 600.0;

  /// Two side-by-side columns only from here (each keeps ≥ ~340 dp).
  static const twoColumn = 900.0;

  /// Readable max width of a single form column on tablets.
  static const formMax = 720.0;
}

bool isTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.tablet;
bool isTwoColumn(BuildContext context) => MediaQuery.sizeOf(context).width >= Breakpoints.twoColumn;
