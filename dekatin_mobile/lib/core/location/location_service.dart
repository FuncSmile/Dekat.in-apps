import 'package:geolocator/geolocator.dart';

/// Simple coordinate pair returned by [LocationService].
class GeoPoint {
  const GeoPoint({
    required this.latitude,
    required this.longitude,
    this.accuracy = 10.0,
    this.speed,
    this.heading,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final double? speed;
  final double? heading;
}

/// Wraps Geolocator permission checks and GPS acquisition.
class LocationService {
  Future<bool> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  Future<GeoPoint?> getCurrentPosition() async {
    final allowed = await ensurePermission();
    if (!allowed) return null;

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );

    return GeoPoint(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracy: pos.accuracy,
      speed: pos.speed >= 0 ? pos.speed : null,
      heading: pos.heading >= 0 && pos.heading <= 360 ? pos.heading : null,
    );
  }
}
