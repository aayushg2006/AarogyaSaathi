import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Where to search from. Kept in memory on the device only; sent per request.
class SearchPoint {
  const SearchPoint(this.lat, this.lng, this.label, {this.fromGps = false});
  final double lat;
  final double lng;
  final String label;
  final bool fromGps;
}

enum GpsResult { ok, denied, off, failed }

class LocationNotifier extends Notifier<SearchPoint?> {
  @override
  SearchPoint? build() => null;

  void set(SearchPoint p) => state = p;

  void clear() => state = null;

  /// Asks for permission at the point of use. Medium accuracy is enough to find labs.
  Future<GpsResult> useGps() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return GpsResult.off;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return GpsResult.denied;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      state = SearchPoint(pos.latitude, pos.longitude, '', fromGps: true);
      return GpsResult.ok;
    } catch (_) {
      return GpsResult.failed;
    }
  }

  /// Uses the last GPS fix without prompting (for "kahan karwaun?" in voice).
  Future<SearchPoint?> quietPoint() async {
    if (state != null) return state;
    try {
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.always &&
          perm != LocationPermission.whileInUse) {
        return null;
      }
      final pos = await Geolocator.getLastKnownPosition();
      if (pos == null) return null;
      return state = SearchPoint(
        pos.latitude,
        pos.longitude,
        '',
        fromGps: true,
      );
    } catch (_) {
      return null;
    }
  }
}

final locationProvider = NotifierProvider<LocationNotifier, SearchPoint?>(
  LocationNotifier.new,
);
