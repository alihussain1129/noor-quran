import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

enum LocationOutcome { ok, servicesOff, denied, deniedForever, unavailable }

class LocationResult {
  const LocationResult(this.outcome, {this.latitude, this.longitude});
  final LocationOutcome outcome;
  final double? latitude;
  final double? longitude;
}

abstract class LocationService {
  Future<LocationResult> fetch();
}

/// Approximate (coarse) location, read only when the user taps the button.
/// The result is kept on the device and never uploaded.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LocationResult> fetch() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationOutcome.servicesOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        return const LocationResult(LocationOutcome.deniedForever);
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.unableToDetermine) {
        return const LocationResult(LocationOutcome.denied);
      }
      Position? pos;
      try {
        pos = await Geolocator.getLastKnownPosition();
      } catch (_) {
        pos = null;
      }
      if (pos == null) {
        try {
          pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: Duration(seconds: 20),
            ),
          );
        } catch (_) {
          pos = null;
        }
      }
      if (pos == null) {
        // Second try through Android's own location manager, for phones
        // where the Google fused provider gives no fix.
        try {
          pos = await Geolocator.getCurrentPosition(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.low,
              forceLocationManager: true,
              timeLimit: const Duration(seconds: 20),
            ),
          );
        } catch (_) {
          pos = null;
        }
      }
      if (pos == null) {
        return const LocationResult(LocationOutcome.unavailable);
      }
      return LocationResult(
        LocationOutcome.ok,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
    } catch (_) {
      return const LocationResult(LocationOutcome.unavailable);
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);
