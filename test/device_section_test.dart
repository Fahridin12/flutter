import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_tracker/core/di/injection.dart';
import 'package:reading_tracker/data/services/crash_reporter.dart';
import 'package:reading_tracker/data/services/device_channel.dart';
import 'package:reading_tracker/presentation/settings/device_section.dart';

import 'support/test_app.dart';

void main() {
  const channel = MethodChannel(DeviceChannel.channelName);
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    getIt.registerSingleton<CrashReporter>(CrashReporter(null));
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    getIt.reset();
  });

  testWidgets('shows device info received through the Platform Channel', (tester) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'getDeviceInfo' => {
            'manufacturer': 'Samsung',
            'model': 'Galaxy A54',
            'androidVersion': '14',
            'sdkInt': 34,
            'appVersion': '1.0.0',
          },
        'getBatteryLevel' => 64,
        _ => null,
      };
    });

    await tester.pumpWidget(
      wrapForTest(Scaffold(body: DeviceInfoSection(channel: DeviceChannel(isSupported: true)))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Samsung Galaxy A54'), findsOneWidget);
    expect(find.text('Android 14 (API 34)'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
  });

  testWidgets('unsupported platform shows an explanation', (tester) async {
    await tester.pumpWidget(
      wrapForTest(Scaffold(body: DeviceInfoSection(channel: DeviceChannel(isSupported: false)))),
    );
    expect(find.text('Platform Channel доступен только на Android'), findsOneWidget);
  });

  testWidgets('Crashlytics section explains when it is unavailable', (tester) async {
    await tester.pumpWidget(wrapForTest(const Scaffold(body: CrashlyticsSection())));
    expect(find.textContaining('Crashlytics недоступен'), findsOneWidget);
  });

  test('disabled CrashReporter is a safe no-op', () async {
    final reporter = CrashReporter(null);
    expect(reporter.isEnabled, isFalse);
    expect(await reporter.sendTestReport(), isFalse);
    await reporter.recordError(Exception('x'), StackTrace.current);
    await reporter.setUser('uid');
    reporter
      ..installGlobalHandlers()
      ..crash();
  });
}
