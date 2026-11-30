import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_tracker/data/services/device_channel.dart';

/// Неделя 11: проверка Dart-стороны Platform Channel с подменой нативного обработчика.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(DeviceChannel.channelName);
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void mockNative(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('getDeviceInfo parses the native map', () async {
    mockNative((call) async => {
          'manufacturer': 'Google',
          'model': 'Pixel 8',
          'androidVersion': '15',
          'sdkInt': 35,
          'appVersion': '1.0.0',
        });

    final info = await DeviceChannel(isSupported: true).getDeviceInfo();

    expect(calls.single.method, 'getDeviceInfo');
    expect(info?.deviceName, 'Google Pixel 8');
    expect(info?.platformLabel, 'Android 15 (API 35)');
    expect(info?.appVersion, '1.0.0');
  });

  test('getBatteryLevel returns value or null on PlatformException', () async {
    mockNative((call) async => 87);
    expect(await DeviceChannel(isSupported: true).getBatteryLevel(), 87);

    mockNative((call) async => throw PlatformException(code: 'UNAVAILABLE'));
    expect(await DeviceChannel(isSupported: true).getBatteryLevel(), isNull);
  });

  test('shareText sends text and subject arguments', () async {
    mockNative((call) async => true);

    final ok = await DeviceChannel(isSupported: true).shareText('Hello', subject: 'Dune');

    expect(ok, isTrue);
    expect(calls.single.method, 'shareText');
    expect(calls.single.arguments, {'text': 'Hello', 'subject': 'Dune'});
  });

  test('shareText returns false when native side fails', () async {
    mockNative((call) async => throw PlatformException(code: 'BAD_ARGS'));
    expect(await DeviceChannel(isSupported: true).shareText('x'), isFalse);
  });

  test('missing native implementation is handled gracefully', () async {
    final channel = DeviceChannel(isSupported: true);
    expect(await channel.getDeviceInfo(), isNull);
    expect(await channel.getBatteryLevel(), isNull);
    expect(await channel.shareText('x'), isFalse);
  });

  test('unsupported platform never calls native code', () async {
    mockNative((call) async => 'unexpected');
    final channel = DeviceChannel(isSupported: false);

    expect(channel.isSupported, isFalse);
    expect(await channel.getDeviceInfo(), isNull);
    expect(await channel.getBatteryLevel(), isNull);
    expect(await channel.shareText('x'), isFalse);
    expect(calls, isEmpty);
  });

  test('DeviceInfo.fromMap tolerates missing fields', () {
    final info = DeviceInfo.fromMap(const {});
    expect(info.deviceName, '');
    expect(info.sdkInt, 0);
  });
}
