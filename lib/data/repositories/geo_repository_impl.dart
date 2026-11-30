import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../domain/entities/library_location.dart';
import '../../domain/repositories/geo_repository.dart';
import '../datasources/library_locations_data.dart';

/// Геопозиция через geolocator: проверка службы, запрос разрешения, получение координат.
class GeoRepositoryImpl implements GeoRepository {
  const GeoRepositoryImpl();

  @override
  List<LibraryLocation> getLocations() => mockLibraryLocations;

  @override
  UserPosition get fallbackPosition => UserPosition(
        latitude: defaultUserLocation.lat,
        longitude: defaultUserLocation.lng,
        access: LocationAccess.unavailable,
      );

  UserPosition _fallback(LocationAccess access) => UserPosition(
        latitude: defaultUserLocation.lat,
        longitude: defaultUserLocation.lng,
        access: access,
      );

  @override
  Future<UserPosition> getCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _fallback(LocationAccess.serviceDisabled);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      switch (permission) {
        case LocationPermission.denied:
          return _fallback(LocationAccess.denied);
        case LocationPermission.deniedForever:
          return _fallback(LocationAccess.deniedForever);
        case LocationPermission.unableToDetermine:
          return _fallback(LocationAccess.unavailable);
        case LocationPermission.whileInUse:
        case LocationPermission.always:
          break;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return UserPosition(
        latitude: pos.latitude,
        longitude: pos.longitude,
        access: LocationAccess.granted,
      );
    } catch (e) {
      debugPrint('[GeoRepository] Error obtaining location: $e');
      return _fallback(LocationAccess.unavailable);
    }
  }

  @override
  Future<bool> openSettings(LocationAccess access) async {
    try {
      return access == LocationAccess.serviceDisabled
          ? await Geolocator.openLocationSettings()
          : await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
