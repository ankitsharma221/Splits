import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class ContextCaptureService {
  static final ContextCaptureService instance = ContextCaptureService._();
  ContextCaptureService._();

  /// Finds out where the phone is. Retries GPS up to [maxRetries] times with [retryDelay].
  Future<CapturedContext> capture({
    int maxRetries = 3,
    Duration retryDelay = const Duration(seconds: 30),
  }) async {
    Position? position;

    for (int i = 0; i < maxRetries; i++) {
      position = await _getPosition();
      if (position != null) break;
      if (i < maxRetries - 1) await Future.delayed(retryDelay);
    }

    String? locationName;
    if (position != null) {
      locationName = await _reverseGeocode(position.latitude, position.longitude);
    }

    return CapturedContext(
      latitude: position?.latitude,
      longitude: position?.longitude,
      locationName: locationName,
    );
  }

  Future<Position?> _getPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return _recentPosition();
    }
  }

  /// Where the phone last was, if that's recent enough to be the same shop.
  /// Helps indoors, where a fresh fix can take too long.
  Future<Position?> _recentPosition() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      final age = last == null ? null : DateTime.now().difference(last.timestamp);
      return age != null && age < const Duration(minutes: 10) ? last : null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _reverseGeocode(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final parts = [
        if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality,
        if (p.locality != null && p.locality!.isNotEmpty) p.locality,
      ];
      return parts.isNotEmpty ? parts.join(', ') : p.administrativeArea;
    } catch (_) {
      return null;
    }
  }
}

class CapturedContext {
  final double? latitude;
  final double? longitude;
  final String? locationName;

  const CapturedContext({
    this.latitude,
    this.longitude,
    this.locationName,
  });
}
