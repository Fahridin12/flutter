# Неделя 14. Публикация приложения

## 1. Release-сборка

| Требование | Как выполнено |
| --- | --- |
| Подпись (keystore) | `android/app/build.gradle.kts` читает `android/key.properties`; шаблон — `android/key.properties.example`. Ключ и пароли в `.gitignore` |
| Иконка | Адаптивная иконка (`mipmap-anydpi-v26/ic_launcher.xml`): фирменный цвет `#7A4E2D` + векторная книга, есть monochrome-слой для Android 13+ |
| Splash-экран | `drawable/launch_background.xml`: фирменный фон и иконка книги |
| Версия | `pubspec.yaml` → `version: 1.0.0+1` (versionName + versionCode) |
| Обфускация | Dart: `--obfuscate --split-debug-info`; Java/Kotlin: R8 (`isMinifyEnabled`, `proguard-rules.pro`) |

### Создание ключа (один раз)
```powershell
keytool -genkey -v -keystore $env:USERPROFILE\upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Скопировать `android/key.properties.example` → `android/key.properties` и вписать пароли и путь к `.jks`.

### Сборка
```powershell
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```
Результат: `build/app/outputs/bundle/release/app-release.aab`.
APK для раздачи: `flutter build apk --release --obfuscate --split-debug-info=build/symbols`.
Папку `build/symbols` сохранить — она нужна, чтобы расшифровать стектрейсы.

## 2. Firebase Crashlytics

- Код: `lib/data/services/crash_reporter.dart`. `FlutterError.onError` и
  `PlatformDispatcher.instance.onError` отправляют необработанные ошибки, `setUserIdentifier` привязывает отчёт к uid.
- На Web/Windows и без Firebase сервис отключается сам — приложение не падает.
- Gradle-плагины `google-services` и `firebase-crashlytics` подключаются автоматически,
  если есть `android/app/google-services.json`.

### Подключение и проверка
1. В Firebase Console добавить Android-приложение `kz.almau.reading_tracker`.
2. `flutterfire configure` — обновит `lib/firebase_options.dart` и положит `google-services.json`.
3. Firebase Console → Crashlytics → *Enable*.
4. Запустить release-сборку на устройстве, «Настройки» → **«Отправить тестовую ошибку»**.
5. Через 2–5 минут отчёт появится в Crashlytics (раздел *Non-fatals*). Скриншот положить в `docs/store/`.
6. Загрузить символы для обфусцированной сборки:
   ```powershell
   firebase crashlytics:symbols:upload --app=<ANDROID_APP_ID> build/symbols
   ```

## 3. Google Play Console (internal testing)

1. *Create app* → название «Reading Tracker», язык ru-RU, бесплатное приложение.
2. *Testing → Internal testing → Create new release* → загрузить `app-release.aab`
   (Play App Signing включён по умолчанию; наш ключ — upload key).
3. Заполнить *Store listing* по [`store/listing.md`](store/listing.md), загрузить иконку 512×512,
   feature graphic 1024×500 и минимум 2 скриншота телефона.
4. *App content*: Privacy policy (ссылка на опубликованный [`store/privacy_policy.md`](store/privacy_policy.md)),
   Data safety (email, книги и заметки — хранятся в Firebase, шифруются при передаче, можно удалить),
   Content rating (анкета IARC → 3+), Target audience 13+, без рекламы.
5. Добавить тестировщиков (email-список) → *Review and roll out*.

### Если аккаунта разработчика нет
Сдаётся пакет: подписанный AAB, описание и скриншоты (`docs/store/`), политика
конфиденциальности, раздача через **Firebase App Distribution**:
```powershell
firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk --app <ANDROID_APP_ID> --groups testers --release-notes "Reading Tracker 1.0.0"
```

## 4. App Store (кратко, без загрузки)

1. Apple Developer Program ($99/год), в App Store Connect создать приложение с Bundle ID `kz.almau.readingTracker`.
2. `flutterfire configure` для iOS (добавит `GoogleService-Info.plist`), в Xcode: Signing & Capabilities → команда,
   Push Notifications, Background Modes → Remote notifications; ключ APNs загрузить в Firebase.
3. В `Info.plist` описать доступы: `NSCameraUsageDescription` (сканер ISBN),
   `NSLocationWhenInUseUsageDescription` (карта библиотек).
4. `flutter build ipa --obfuscate --split-debug-info=build/symbols` → загрузить через Transporter / Xcode Organizer.
5. TestFlight для внутреннего тестирования, затем заполнить карточку (описание, скриншоты 6.7" и 5.5", privacy nutrition labels) и отправить на review.
