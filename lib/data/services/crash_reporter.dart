import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Неделя 14: Firebase Crashlytics.
///
/// Crashlytics поддерживается на Android / iOS / macOS. На Web и Windows, а также
/// без настроенного Firebase сервис работает «вхолостую» (isEnabled = false).
class CrashReporter {
  CrashReporter(this._crashlytics);

  /// Создаёт репортер, если Firebase инициализирован и платформа поддерживается.
  factory CrashReporter.forPlatform({required bool firebaseAvailable}) {
    final supported = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    return CrashReporter(firebaseAvailable && supported ? FirebaseCrashlytics.instance : null);
  }

  final FirebaseCrashlytics? _crashlytics;

  bool get isEnabled => _crashlytics != null;

  /// Перехват всех необработанных ошибок: Flutter-фреймворка и асинхронных.
  void installGlobalHandlers() {
    final crashlytics = _crashlytics;
    if (crashlytics == null) return;
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  }

  Future<void> setUser(String? uid) async {
    await _crashlytics?.setUserIdentifier(uid ?? '');
  }

  Future<void> recordError(Object error, StackTrace? stack, {String? reason}) async {
    await _crashlytics?.recordError(error, stack, reason: reason);
  }

  /// Тестовый отчёт для проверки интеграции (кнопка в «Настройках»).
  /// Non-fatal ошибка видна в Firebase Console → Crashlytics через несколько минут.
  Future<bool> sendTestReport() async {
    final crashlytics = _crashlytics;
    if (crashlytics == null) return false;
    await crashlytics.log('Test report from Settings screen');
    await crashlytics.recordError(
      StateError('Crashlytics test error (Reading Tracker)'),
      StackTrace.current,
      reason: 'Manual test from Settings',
    );
    await crashlytics.sendUnsentReports();
    return true;
  }

  /// Принудительное падение — для проверки fatal-отчётов (только вручную).
  void crash() => _crashlytics?.crash();
}
