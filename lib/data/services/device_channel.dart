import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Информация об устройстве, полученная из нативного кода.
class DeviceInfo {
  const DeviceInfo({
    required this.manufacturer,
    required this.model,
    required this.osVersion,
    required this.sdkInt,
    required this.appVersion,
  });

  factory DeviceInfo.fromMap(Map<Object?, Object?> map) => DeviceInfo(
        manufacturer: map['manufacturer'] as String? ?? '',
        model: map['model'] as String? ?? '',
        osVersion: map['androidVersion'] as String? ?? '',
        sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
        appVersion: map['appVersion'] as String? ?? '',
      );

  final String manufacturer;
  final String model;
  final String osVersion;
  final int sdkInt;
  final String appVersion;

  String get deviceName => '$manufacturer $model'.trim();
  String get platformLabel => 'Android $osVersion (API $sdkInt)';
}

/// Неделя 11: собственный Platform Channel (MethodChannel).
///
/// Kotlin-сторона: android/app/src/main/kotlin/kz/almau/reading_tracker/MainActivity.kt.
/// На платформах без реализации (Web, Windows) методы возвращают `null` / `false`,
/// и UI использует запасной вариант (например, копирование в буфер обмена).
class DeviceChannel {
  DeviceChannel({MethodChannel? channel, bool? isSupported})
      : _channel = channel ?? const MethodChannel(channelName),
        _isSupported = isSupported ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static const channelName = 'kz.almau.reading_tracker/device';

  final MethodChannel _channel;
  final bool _isSupported;

  bool get isSupported => _isSupported;

  Future<DeviceInfo?> getDeviceInfo() async {
    if (!_isSupported) return null;
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>('getDeviceInfo');
      return map == null ? null : DeviceInfo.fromMap(map);
    } on PlatformException catch (e) {
      debugPrint('[DeviceChannel] getDeviceInfo: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Заряд батареи 0..100 или `null`, если недоступен.
  Future<int?> getBatteryLevel() async {
    if (!_isSupported) return null;
    try {
      return await _channel.invokeMethod<int>('getBatteryLevel');
    } on PlatformException catch (e) {
      debugPrint('[DeviceChannel] getBatteryLevel: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Открывает системное окно «Поделиться». `false` — не получилось (нужен fallback).
  Future<bool> shareText(String text, {String? subject}) async {
    if (!_isSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'shareText',
        {'text': text, if (subject != null) 'subject': subject},
      );
      return ok ?? false;
    } on PlatformException catch (e) {
      debugPrint('[DeviceChannel] shareText: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
