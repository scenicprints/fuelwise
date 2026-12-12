import 'package:geolocator/geolocator.dart';

/// Where a fill-up happened.
///
/// FuelWise only *collects* this for now — the map that reads it comes later —
/// so the job here is to get a reading or a plain reason why not, quickly, and
/// never to block the person logging a fill-up at a pump.
class Spot {
  final double? lat;
  final double? lon;
  final double? accuracy; // metres
  final String? error;

  const Spot({this.lat, this.lon, this.accuracy, this.error});

  bool get ok => lat != null && lon != null;

  const Spot.failed(String why)
      : lat = null,
        lon = null,
        accuracy = null,
        error = why;
}

/// Asks for a fix, requesting permission if it has not been granted yet.
/// Gives up after [timeout] rather than leaving a spinner running at a pump.
Future<Spot> grabSpot({
  Duration timeout = const Duration(seconds: 12),
}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const Spot.failed('Location is off on this phone.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      return const Spot.failed('Location permission was declined.');
    }
    if (perm == LocationPermission.deniedForever) {
      return const Spot.failed(
          'Location is blocked for FuelWise in Android settings.');
    }

    final pos = await Geolocator.getCurrentPosition().timeout(timeout);
    return Spot(
      lat: pos.latitude,
      lon: pos.longitude,
      accuracy: pos.accuracy,
    );
  } catch (_) {
    // Timeout, no fix indoors, platform hiccup — all the same to the person
    // standing at the pump: nothing was captured, carry on without it.
    return const Spot.failed('Could not get a fix. Try again outside.');
  }
}

/// "37.6391, -121.0003" — what gets shown until there is a map to put it on.
String fmtCoords(double lat, double lon) =>
    '${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)}';
