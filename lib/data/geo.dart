import 'package:latlong2/latlong.dart';

import 'geo_routes.dart';

/// Real Phnom Penh coordinates for the mock data (front-end only — no
/// geocoding / routing API at runtime). Paths follow the real roads: they
/// were fetched once from OSRM and stored in geo_routes.dart.
abstract final class Geo {
  /// Driver's mock GPS position: Sihanouk Blvd near Independence Monument, BKK1.
  static const driver = LatLng(11.55653, 104.92717);

  // ── Places ─────────────────────────────────────────────────────
  static const heraBakery = LatLng(11.55278, 104.92469); // St. 278, BKK1
  static const st315ToulKork = LatLng(11.57371, 104.90024); // St. 315, Toul Kork
  static const luckySihanouk = LatLng(11.55501, 104.92257); // Lucky Supermarket, Sihanouk Blvd
  static const senSokBlkC = LatLng(11.59966, 104.88377); // Sen Sok City
  static const brownCoffeeBkk1 = LatLng(11.55601, 104.92620); // St. 57, BKK1
  static const st51Bkk1 = LatLng(11.55975, 104.92567); // St. 51 (Pasteur), BKK1

  // ── Store → customer paths (road-following, see geo_routes.dart) ──
  static const heraToToulKork = GeoRoutes.heraToToulKork;
  static const luckyToSenSok = GeoRoutes.luckyToSenSok;
  static const brownToSt51 = GeoRoutes.brownToSt51;

  /// Driver → store along the roads; a simple corner path for other places.
  static List<LatLng> approach(LatLng store) {
    if (store == heraBakery) return GeoRoutes.driverToHera;
    if (store == luckySihanouk) return GeoRoutes.driverToLucky;
    if (store == brownCoffeeBkk1) return GeoRoutes.driverToBrown;
    return [driver, LatLng(driver.latitude, store.longitude), store];
  }

  // ── Hot zones (HZ1) ────────────────────────────────────────────
  static const zoneBkk1 = LatLng(11.55450, 104.92550);
  static const zoneToulKork = LatLng(11.57400, 104.90200);
  static const zoneDaunPenh = LatLng(11.57050, 104.92650);
  static const zoneSenSok = LatLng(11.59500, 104.88600);

  /// Road route from the driver to a hot-zone centre (null = a straight
  /// corner path is used, e.g. for a zone the driver is already in).
  static List<LatLng> toZone(LatLng zone) {
    if (zone == zoneToulKork) return GeoRoutes.driverToToulKork;
    if (zone == zoneDaunPenh) return GeoRoutes.driverToDaunPenh;
    if (zone == zoneSenSok) return GeoRoutes.driverToSenSok;
    return [driver, LatLng(driver.latitude, zone.longitude), zone];
  }

  // ── Red Ant cash hubs (E13c Pay at a hub → Directions) ─────────
  /// St. 278 corner, BKK1 — the road route ends just before Hera Co. Bakery.
  static final hubBkk1Route = GeoRoutes.driverToHera.sublist(0, GeoRoutes.driverToHera.length - 1);
  static LatLng get hubBkk1 => hubBkk1Route.last;

  /// Tuol Kork, off St. 315 — the hot-zone road route.
  static const hubToulKorkRoute = GeoRoutes.driverToToulKork;
  static LatLng get hubToulKork => hubToulKorkRoute.last;
}

/// Average door-to-door motorbike speed in Phnom Penh traffic, incl. lights
/// and turns. Every ETA in the app uses it (the live drive averages about this).
const avgCityKmh = 22.0;

/// Minutes to ride [km] in city traffic (at least 1).
int driveMin(double km) => km <= 0 ? 0 : (km / avgCityKmh * 60).round().clamp(1, 999);

const _dist = Distance();

/// Point [t] (0–1) of the way along [path], by distance.
LatLng alongPath(List<LatLng> path, double t) => splitPath(path, t).$1.last;

/// [path] split at [t] (0–1): (driven part, part still ahead). Both include the split point.
(List<LatLng>, List<LatLng>) splitPath(List<LatLng> path, double t) {
  if (path.length < 2) return (path, path);
  final legs = [for (var i = 1; i < path.length; i++) _dist.as(LengthUnit.Meter, path[i - 1], path[i])];
  var left = legs.fold(0.0, (a, b) => a + b) * t.clamp(0.0, 1.0);
  for (var i = 0; i < legs.length; i++) {
    if (left <= legs[i] || i == legs.length - 1) {
      final f = legs[i] == 0 ? 0.0 : (left / legs[i]).clamp(0.0, 1.0);
      final a = path[i], b = path[i + 1];
      final p = LatLng(a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f);
      return ([...path.sublist(0, i + 1), p], [p, ...path.sublist(i + 1)]);
    }
    left -= legs[i];
  }
  return (path, [path.last]);
}

/// Length of [path] in km, rounded to 0.1.
double pathKm(List<LatLng> path) {
  var m = 0.0;
  for (var i = 1; i < path.length; i++) {
    m += _dist.as(LengthUnit.Meter, path[i - 1], path[i]);
  }
  return (m / 100).round() / 10;
}
