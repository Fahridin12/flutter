# Неделя 15. План финальной презентации (7–10 минут)

| # | Время | Слайд / действие | Что показать |
| --- | --- | --- | --- |
| 1 | 0:30 | Тема и цель | Library & Reading Tracker (тема № 15), целевая аудитория, аналоги (Goodreads, StoryGraph, Basmo) |
| 2 | 1:30 | **Архитектура** | Схема слоёв `presentation → domain ← data`, Repository, DI (get_it). Почему Provider для настроек и BLoC/Cubit для логики. Поток: Widget → Event → Bloc → Repository → Hive/Firestore/API → State |
| 3 | 3:00 | **Демо на устройстве** | Вход (email / Google) → поиск с бесконечной прокруткой → **сканирование ISBN камерой** → книга в библиотеке → прогресс и оценка → статистика → **карта** (отказ в разрешении → баннер → «Разрешить») → «Поделиться» и данные устройства через **Platform Channel** → режим без сети |
| 4 | 1:00 | Firebase | Синхронизация двух устройств через Firestore, Security Rules, push из консоли, тестовый отчёт в Crashlytics |
| 5 | 1:00 | **Тесты и CI** | `flutter test --coverage`: 100+ тестов, покрытие > 40 %; integration-тест сквозного сценария; зелёный GitHub Actions и APK-артефакт |
| 6 | 1:00 | **Профилирование** | Скриншоты DevTools до/после (`docs/performance.md`): время кадра, память, число запросов при поиске |
| 7 | 0:30 | Публикация и итоги | Подписанный AAB, иконка/splash, пакет для Play (`docs/release.md`, `docs/store/`). Что улучшить дальше |

## Вопросы, к которым стоит подготовиться
- Чем `restartable()` отличается от `droppable()` и где каждый используется?
  Какую ошибку debounce нашёл unit-тест (`emit.isDone`)?
- Как работает redirect в GoRouter и почему нужен `GoRouterRefreshStream`?
- Offline-first: что происходит при сохранении книги без сети?
- Как устроен MethodChannel: имя канала, `setMethodCallHandler` в Kotlin, обработка `PlatformException` / `MissingPluginException` в Dart?
- Как ISBN проверяется по контрольной цифре (ISBN-10 mod 11, ISBN-13 mod 10)?
- Зачем `memCacheWidth` у обложек и что показал DevTools?
- Что делает `--obfuscate --split-debug-info` и как потом читать стектрейсы в Crashlytics?

## Чек-лист перед защитой
- [ ] Телефон заряжен, приложение release-сборки установлено, вход выполнен
- [ ] Есть книга со штрих-кодом ISBN для демо сканера
- [ ] Геолокация выключена в разрешениях — показать отказ, затем включить
- [ ] Открыты: GitHub Actions (зелёный), Firebase Console (Firestore, Crashlytics), DevTools-скриншоты
