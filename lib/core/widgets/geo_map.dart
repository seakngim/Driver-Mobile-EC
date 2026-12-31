import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../i18n/tr.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'mock_map.dart';

/// A pin at a real position. Same look as [MapPin] (badge + optional callout).
class GeoPin {
  const GeoPin({required this.at, required this.icon, this.color, this.label, this.sub, this.dark = false});
  final LatLng at;
  final IconData icon;
  final Color? color;
  final String? label, sub;
  final bool dark;

  MapPin get _style => MapPin(at: Offset.zero, icon: icon, color: color, label: label, sub: sub, dark: dark);
}

/// Real street map of Phnom Penh (OpenStreetMap tiles — no API key). Draws the red route, pins with callouts, the blue driver puck and
/// optional hot-zone circles, and fits the camera to everything shown.
///
/// Needs internet for the tiles; there is no routing API, so [route] is
/// drawn exactly as given (see data/geo.dart).
class _GeoMapView extends StatelessWidget {
  const _GeoMapView({
    required this.controller,
    required this.onUserMove,
    required this.following,
    this.route = const [],
    this.approach = const [],
    this.pins = const [],
    this.driver,
    this.driverHeading = 0,
    this.zones = const [],
    this.markers = const [],
    this.gpsLost = false,
    this.interactive = true,
    this.padding = const EdgeInsets.fromLTRB(48, 96, 48, 64),
    this.maxZoom = 17,
    this.fitTo,
  });

  final MapController controller;
  final VoidCallback onUserMove;
  final bool following;

  /// Main route (red), e.g. store → customer.
  final List<LatLng> route;

  /// Secondary leg drawn dashed grey, e.g. driver → store.
  final List<LatLng> approach;
  final List<GeoPin> pins;
  final LatLng? driver;
  final double driverHeading;

  /// Hot-zone circles: (centre, radius in metres, colour).
  final List<(LatLng, double, Color)> zones;

  /// Extra custom markers (e.g. hot-zone labels).
  final List<Marker> markers;

  /// T4 — greyed map, no driver puck.
  final bool gpsLost;

  /// false for small previews (no pan / zoom).
  final bool interactive;

  /// Space kept free around the fitted points (top bar, side buttons, sheet edge).
  final EdgeInsets padding;
  final double maxZoom;

  /// Points to fit; defaults to everything drawn.
  final List<LatLng>? fitTo;

  List<LatLng> get _all => fitTo ?? [...route, ...approach, for (final p in pins) p.at, ?driver, for (final z in zones) z.$1];

  /// Camera identity: changes refit the map. The moving driver is left out so
  /// live tracking doesn't reset the camera every tick.
  List<LatLng> get _cameraKey => fitTo ?? [...route, ...approach, for (final p in pins) p.at, for (final z in zones) z.$1];

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final pts = _all;
    final single = pts.length <= 1 || pts.toSet().length <= 1;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final bg = dark ? const Color(0xFF1B2433) : const Color(0xFFF2EFE9);
        // Fit only once the real size is known (a 0-size first frame would
        // fit the whole world), and refit when the size changes.
        if (!w.isFinite || !h.isFinite || w < 40 || h < 40) return ColoredBox(color: bg);
        // Never let the padding eat more than ~60% of the map.
        final sx = ((w * 0.6) / (padding.horizontal == 0 ? 1 : padding.horizontal)).clamp(0.0, 1.0);
        final sy = ((h * 0.6) / (padding.vertical == 0 ? 1 : padding.vertical)).clamp(0.0, 1.0);
        final pad = EdgeInsets.fromLTRB(padding.left * sx, padding.top * sy, padding.right * sx, padding.bottom * sy);
        return ClipRect(
          child: Stack(
            children: [
              FlutterMap(
                // Rebuild the camera when the route, theme or size changes.
                key: ValueKey(Object.hashAll([..._cameraKey, dark, (w / 24).round(), (h / 24).round()])),
                mapController: controller,
                options: MapOptions(
                  initialCenter: pts.isEmpty ? const LatLng(11.5564, 104.9282) : pts.first,
                  initialZoom: 16,
                  initialCameraFit: single ? null : CameraFit.coordinates(coordinates: pts, padding: pad, maxZoom: maxZoom),
                  backgroundColor: bg,
                  onPositionChanged: (_, hasGesture) {
                    if (hasGesture) onUserMove();
                  },
                  interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    // Standard OpenStreetMap tiles (no API key). Dark mode = the same
                    // tiles through flutter_map's dark filter.
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.redant.driver',
                    maxNativeZoom: 19,
                    tileBuilder: dark ? darkModeTileBuilder : null,
                  ),
                  if (zones.isNotEmpty)
                    CircleLayer(
                      circles: [
                        for (final (c, r, col) in zones)
                          CircleMarker(
                            point: c,
                            radius: r,
                            useRadiusInMeter: true,
                            color: col.withValues(alpha: 0.20),
                            borderColor: col.withValues(alpha: 0.65),
                            borderStrokeWidth: 2,
                          ),
                      ],
                    ),
                  PolylineLayer(
                    polylines: [
                      if (approach.length >= 2)
                        Polyline(
                          points: approach,
                          strokeWidth: 4,
                          color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          pattern: StrokePattern.dashed(segments: const [8, 7]),
                        ),
                      if (route.length >= 2)
                        Polyline(
                          points: route,
                          strokeWidth: 5,
                          color: gpsLost ? const Color(0xFF94A3B8) : const Color(0xFFDC2626),
                          borderStrokeWidth: 3,
                          borderColor: Colors.white.withValues(alpha: dark ? 0.35 : 0.95),
                        ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      ...markers,
                      for (final p in pins)
                        Marker(
                          point: p.at,
                          width: 220,
                          height: 48,
                          // Pin tip (x 18, y 46 inside the child) sits on the point.
                          alignment: Marker.computePixelAlignment(width: 220, height: 48, left: 18, top: 46),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MapPinBadge(p._style),
                              if (p.label != null) ...[const SizedBox(width: 4), Flexible(child: MapCallout(p._style))],
                            ],
                          ),
                        ),
                      if (driver != null && !gpsLost)
                        Marker(
                          point: driver!,
                          width: 52,
                          height: 52,
                          child: DriverPuck(heading: driverHeading),
                        ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: (dark ? Colors.black : Colors.white).withValues(alpha: 0.7), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: AppText.caption.copyWith(fontSize: 9, color: dark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
                      ),
                    ),
                  ),
                ],
              ),
              if (gpsLost)
                Positioned.fill(
                  child: IgnorePointer(child: ColoredBox(color: (dark ? Colors.black : Colors.white).withValues(alpha: 0.45))),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Real street map of Phnom Penh — see [_GeoMapView] for what it draws.
///
/// With [follow] on, the camera keeps the moving [driver] centred (live
/// tracking while driving). Dragging the map pauses following and shows a
/// "Re-center" button.
class GeoMap extends StatefulWidget {
  const GeoMap({
    super.key,
    this.route = const [],
    this.approach = const [],
    this.pins = const [],
    this.driver,
    this.driverHeading = 0,
    this.zones = const [],
    this.markers = const [],
    this.gpsLost = false,
    this.interactive = true,
    this.padding = const EdgeInsets.fromLTRB(48, 96, 48, 64),
    this.maxZoom = 17,
    this.fitTo,
    this.follow = false,
    this.followZoom = 16,
    this.recenterBottom = 16,
  });

  final List<LatLng> route, approach;
  final List<GeoPin> pins;
  final LatLng? driver;
  final double driverHeading;
  final List<(LatLng, double, Color)> zones;
  final List<Marker> markers;
  final bool gpsLost, interactive;
  final EdgeInsets padding;
  final double maxZoom;
  final List<LatLng>? fitTo;

  /// Keep the camera on [driver] as it moves.
  final bool follow;
  final double followZoom;

  /// Distance of the "Re-center" button from the bottom of the map.
  final double recenterBottom;

  @override
  State<GeoMap> createState() => _GeoMapState();
}

class _GeoMapState extends State<GeoMap> {
  final _controller = MapController();
  bool _userMoved = false;
  bool _ready = false;

  bool get _following => widget.follow && !_userMoved && widget.driver != null && !widget.gpsLost;

  @override
  void didUpdateWidget(GeoMap old) {
    super.didUpdateWidget(old);
    if (_following && widget.driver != old.driver) _moveToDriver();
  }

  void _moveToDriver({bool first = false}) {
    final d = widget.driver;
    if (d == null) return;
    // The map may not be laid out yet on the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final z = first ? widget.followZoom : _controller.camera.zoom;
        _controller.move(d, z);
        _ready = true;
      } catch (_) {
        // Controller not attached yet — the next update will try again.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_following && !_ready) _moveToDriver(first: true);
    return Stack(children: [
      Positioned.fill(
        child: _GeoMapView(
          controller: _controller,
          following: _following,
          onUserMove: () {
            if (widget.follow && !_userMoved) setState(() => _userMoved = true);
          },
          route: widget.route,
          approach: widget.approach,
          pins: widget.pins,
          driver: widget.driver,
          driverHeading: widget.driverHeading,
          zones: widget.zones,
          markers: widget.markers,
          gpsLost: widget.gpsLost,
          interactive: widget.interactive,
          padding: widget.padding,
          maxZoom: widget.maxZoom,
          fitTo: widget.fitTo,
        ),
      ),
      if (widget.follow && _userMoved && widget.driver != null)
        Positioned(
          left: 12,
          bottom: widget.recenterBottom,
          child: Material(
            color: AppColors.bgCanvas,
            elevation: 3,
            shadowColor: const Color(0x400F172A),
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () {
                setState(() => _userMoved = false);
                _moveToDriver(first: true);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.navigation_rounded, size: 16, color: AppColors.info),
                  const SizedBox(width: 6),
                  Text(tr(context, 'Re-center'), style: AppText.label.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
