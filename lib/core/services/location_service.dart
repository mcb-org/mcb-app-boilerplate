import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// A device position with the timestamp it was read.
class DevicePosition {
  const DevicePosition({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.headingDegrees,
    this.speedKph,
    required this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? headingDegrees;
  final double? speedKph;
  final DateTime recordedAt;
}

/// Location permission failure translated for the presentation layer.
class LocationException implements Exception {
  const LocationException(this.message, {this.permanentlyDenied = false});

  final String message;
  final bool permanentlyDenied;

  @override
  String toString() => message;
}

/// Abstraction over `geolocator` so test fakes can be swapped in.
abstract class LocationService {
  Future<bool> isServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Future<DevicePosition> getCurrentPosition();
  Stream<DevicePosition> positionStream({
    int distanceFilterMeters = 10,
  });
  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

/// Foreground location implementation shared by both persona apps.
///
/// The driver app uses [positionStream] while online; background tracking on
/// Android/iOS additionally needs a foreground-service plugin and platform
/// permission entries (documented in the app README).
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<DevicePosition> getCurrentPosition() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
    return _map(position);
  }

  @override
  Stream<DevicePosition> positionStream({int distanceFilterMeters = 10}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    ).map(_map);
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  DevicePosition _map(Position position) {
    return DevicePosition(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy,
      headingDegrees: position.heading,
      speedKph: position.speed * 3.6,
      recordedAt: DateTime.now(),
    );
  }
}

/// Helper that resolves permissions before returning a position.
Future<DevicePosition> resolveCurrentPosition(LocationService service) async {
  final enabled = await service.isServiceEnabled();
  if (!enabled) {
    throw const LocationException(
      'Location services are turned off. Please enable GPS and try again.',
    );
  }
  var permission = await service.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await service.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw const LocationException(
      'Location permission is blocked. Enable it in app settings.',
      permanentlyDenied: true,
    );
  }
  if (permission == LocationPermission.denied) {
    throw const LocationException(
      'Location permission is required to continue.',
    );
  }
  return service.getCurrentPosition();
}
