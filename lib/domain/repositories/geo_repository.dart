import 'dart:math' as math;

import '../entities/library_location.dart';

/// Результат запроса геопозиции: разрешение пользователя определяет,
/// реальная это точка или запасная (кампус AlmaU).
enum LocationAccess { granted, denied, deniedForever, serviceDisabled, unavailable }

class UserPosition {
  const UserPosition({
    required this.latitude,
    required this.longitude,
    required this.access,
  });

  final double latitude;
  final double longitude;
  final LocationAccess access;

  /// true — координаты получены от устройства, false — запасная точка.
  bool get isReal => access == LocationAccess.granted;

  @override
  bool operator ==(Object other) =>
      other is UserPosition &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.access == access;

  @override
  int get hashCode => Object.hash(latitude, longitude, access);
}

abstract class GeoRepository {
  /// Места для чтения рядом (библиотеки, книжные, читальные залы).
  List<LibraryLocation> getLocations();

  /// Точка по умолчанию, пока геопозиция не получена или доступ запрещён.
  UserPosition get fallbackPosition;

  /// Запрашивает разрешение (если нужно) и текущую геопозицию.
  /// Никогда не бросает исключение: при отказе возвращает [fallbackPosition]
  /// с соответствующим [LocationAccess].
  Future<UserPosition> getCurrentPosition();

  /// Открывает системные настройки: геолокации (если выключена) или приложения.
  Future<bool> openSettings(LocationAccess access);
}

/// Расстояние по поверхности Земли (формула гаверсинусов), км.
/// Чистая функция domain-слоя — легко покрывается unit-тестами.
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a));
}
