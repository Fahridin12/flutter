# Library & Reading Tracker

Кроссплатформенное мобильное приложение на **Flutter / Dart** для учёта прочитанных книг, статусов чтения и статистики.
Индивидуальный проект, **тема № 15** — «Library & Reading Tracker».

> [![CI](https://github.com/Fahridin12/flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/Fahridin12/flutter/actions/workflows/ci.yml)
>
> Статус проекта: **недели 1–15 выполнены** (см. [чек-лист](#прогресс-по-неделям)). Инструкция по запуску — в [SETUP.md](SETUP.md).

---

## 1. Постановка задачи

### Цель
Дать читателю одно место, где можно вести личную библиотеку: находить книги в открытом каталоге, отмечать, что он хочет прочитать / читает / уже прочитал, фиксировать прогресс, оценки и заметки, а также видеть статистику чтения и прогресс по годовой цели. Данные должны быть доступны без интернета и синхронизироваться между устройствами.

### Целевая аудитория
- студенты и школьники, читающие по программе и для себя;
- активные читатели, которые хотят отслеживать цель «N книг в год»;
- люди, которые пользуются несколькими устройствами и не хотят терять заметки.

### Аналоги

| Приложение | Что делает хорошо | Чего не хватает (наше преимущество) |
| --- | --- | --- |
| **Goodreads** | Огромный каталог, соцсеть, годовой челлендж | Перегруженный интерфейс, реклама, слабая работа офлайн |
| **The StoryGraph** | Подробная статистика, рекомендации | Основной упор на веб, платные функции |
| **Basmo / Bookshelf** | Простой трекер, заметки, прогресс | Нет единого каталога поиска и облачной синхронизации в бесплатной версии |

Наше решение: лёгкий интерфейс на Material 3, поиск в Open Library, offline-first и бесплатная синхронизация через Firebase.

### Список экранов
1. Вход / регистрация (email, Google)
2. Библиотека (список / сетка, фильтры по статусу)
3. Карточка книги (статус, прогресс, оценка, заметка)
4. Добавление / редактирование книги
5. Поиск по каталогу Open Library
6. Статистика (цель на год, числа, график по месяцам)
7. Настройки (тема, язык, цель, push, устройство, Crashlytics, аккаунт)
8. Карта библиотек и мест для чтения
9. Сканер ISBN (камера)

### MVP (функции, которые реализуем)
- учёт книг: добавление вручную и из каталога, редактирование, удаление;
- статусы «хочу прочитать / читаю / прочитано», прогресс по страницам, оценка 1–5, заметка;
- поиск по Open Library (debounce, pull-to-refresh, состояния loading / error / empty);
- статистика: итоги, средняя оценка, график по месяцам, годовая цель;
- офлайн-режим (Hive) и синхронизация с Firestore;
- вход по email и Google, push-уведомления (FCM);
- светлая / тёмная тема, русский и английский языки.

В дальнейших неделях: карта библиотек/книжных рядом (неделя 9), пагинация и профилирование (10), **сканер ISBN** через камеру и Platform Channel (11), CI/CD (12), тесты (13), публикация (14).

---

## 2. Стек и архитектура

| Задача | Решение |
| --- | --- |
| Язык | Dart 3 с null safety |
| UI | Flutter, Material 3, светлая/тёмная тема, адаптивная вёрстка |
| Состояние | Provider (настройки) + BLoC (основная логика) |
| DI | get_it |
| Навигация | go_router (`StatefulShellRoute`, `redirect`, именованные маршруты) |
| Сеть / JSON | dio + json_serializable |
| Локально | SharedPreferences (настройки), Hive (книги, кэш поиска) |
| Backend | Firebase Auth, Cloud Firestore, Cloud Messaging |

### Слои (Clean Architecture, упрощённо)

```
lib/
├─ core/                 # DI (get_it), роутер, тема, локализация, Dio
├─ domain/               # чистый Dart: сущности и интерфейсы репозиториев
│   ├─ entities/         # Book, ReadingStatus, ReadingStats, SearchResult, AuthUser
│   └─ repositories/     # LibraryRepository, SearchRepository, AuthRepository
├─ data/                 # реализации и источники данных
│   ├─ models/           # DTO + json_serializable
│   ├─ datasources/      # OpenLibraryApi, Hive, Firestore
│   ├─ repositories/     # *Impl (паттерн Repository)
│   └─ services/         # PushService (FCM)
└─ presentation/         # UI и управление состоянием
    ├─ auth/ library/ search/ stats/ settings/ shell/ common/
```

Зависимости направлены внутрь: `presentation → domain ← data`. Domain ничего не знает о Flutter, Firebase и Dio, поэтому его логику (`Book.changeStatus`, `ReadingStats`) легко тестировать обычными unit-тестами.

Поток данных:
`Widget → событие → BLoC → Repository (интерфейс) → Impl → Hive / Firestore / API → состояние → Widget`

---

## 3. Управление состоянием: сравнение подходов (неделя 3)

Одна и та же функция «избранное» реализована тремя способами — см. `examples/week3_state/`.

| Подход | Плюсы | Минусы | Когда применять |
| --- | --- | --- | --- |
| **setState** | Ничего устанавливать, максимально просто | Состояние привязано к одному виджету; для общего состояния приходится «поднимать» его вверх и передавать через конструкторы | Локальное состояние одного виджета: переключатель, анимация, поле формы |
| **InheritedWidget** | Встроен во Flutter; состояние доступно любому потомку | Много шаблонного кода (host + scope + `of` + `updateShouldNotify`), нет удобных инструментов | Для понимания механизма; практически — как основа для библиотек |
| **Provider** | Мало кода, `watch` / `read` / `select`, точечные перерисовки, `ChangeNotifier` | Логика в `ChangeNotifier` легко смешивается с UI; нет строгой структуры событий | Простое общее состояние: настройки, тема, небольшие модели |
| **BLoC** | События и состояния явны, предсказуемость, отличная тестируемость (`bloc_test`), `transformer` для debounce / droppable | Больше кода, выше порог входа | Сложная бизнес-логика: загрузка, поиск, синхронизация, авторизация |

### Что выбрано в проекте и почему
- **Provider** (`SettingsController`) — тема, язык и годовая цель: это простое глобальное состояние, для которого события и состояния были бы избыточны.
- **BLoC** — `LibraryBloc`, `SearchBloc`, `AuthBloc`: в них асинхронные операции, несколько состояний (loading / success / error / empty) и необходимость управлять конкурентностью. Например, в `SearchBloc` `restartable()` вместе с задержкой даёт debounce, а `droppable()` защищает от повторных refresh. Кроме того, BLoC хорошо ложится на слой presentation и легко покрывается тестами.
- Riverpod не использовался: BLoC даёт нужную строгость, а DI решает `get_it`.

---

## 4. REST API и офлайн-стратегия (недели 5–6)

**Источник данных:** [Open Library Search API](https://openlibrary.org/dev/docs/api/search) — публичный, без ключа.
Запрос: `GET https://openlibrary.org/search.json?q=...&fields=key,title,author_name,first_publish_year,cover_i,number_of_pages_median,isbn`.
Обложки: `https://covers.openlibrary.org/b/id/{cover_i}-M.jpg`.

- `dio` с таймаутами (connect 10 c, receive 15 c), `DioException` преобразуется в доменный `Failure` (network / timeout / server / parse).
- Модели: `BookDocDto`, `SearchResponseDto` (`json_serializable`) → `Book`.
- UI-состояния: loading / success / empty / error (+ повтор), поиск с debounce 400 мс, pull-to-refresh.

**Offline-first:**
- **Библиотека**: источник истины для UI — Hive (отдельный box на пользователя `books_<uid>`). Любая запись сначала пишется локально, потом отправляется в Firestore (очередь Firestore отправит её при появлении сети).
- **Поиск**: успешные ответы кэшируются в Hive; при отсутствии сети показываются сохранённые результаты по тому же запросу с баннером «Нет сети».
- **Настройки**: SharedPreferences (`theme_mode`, `language`, `yearly_goal`).

---

## 5. Firebase (неделя 8)

- **Authentication**: email + пароль и Google. Сессия сохраняется между запусками.
- **Защита маршрутов**: `GoRouter.redirect` — без входа доступны только `/login` и `/register`; `GoRouterRefreshStream` пересчитывает редирект при смене состояния `AuthBloc`.
- **Cloud Firestore**
  ```
  users/{uid}                    # профиль: fcmTokens[], tokenUpdatedAt
  users/{uid}/books/{bookId}     # книга (JSON-представление Book)
  ```
  Синхронизация: при входе и по pull-to-refresh сравниваются `updatedAt` (last-write-wins), недостающие записи отправляются в облако.
- **Security Rules** (`firestore.rules`): доступ только владельцу (`request.auth.uid == uid`), валидация названия, статуса, рейтинга и заметки, всё остальное запрещено.
- **Cloud Messaging**: запрос разрешения, получение токена, сохранение токена в `users/{uid}`, показ уведомлений в открытом приложении (SnackBar), фоновый обработчик. Токен виден в «Настройках» — его можно вставить в Firebase Console → Messaging → «Отправить тестовое сообщение».

---

## 6. Карты и геолокация (неделя 9)

- Вкладка **«Карта»**: библиотеки, книжные и читальные залы Алматы. Маркеры, управление камерой (`MapController`), информационное окно с адресом, часами работы и расстоянием, фильтр по типу, режим списка (сортировка по расстоянию).
- Геопозиция — `geolocator`: проверка службы, запрос разрешения, точка пользователя на карте.
- **Отказ в разрешении** обрабатывается явно: `LocationAccess.denied / deniedForever / serviceDisabled` → баннер с пояснением и кнопкой «Разрешить» или «Настройки», расстояния считаются от кампуса AlmaU.
- Логика в `MapCubit` (BLoC), расстояние — чистая функция `distanceKm` (гаверсинус) в domain.
- Картографическая подложка — `flutter_map` + OpenStreetMap: работает на Android, Web и Windows без платного API-ключа. Модель маркеров, камеры и InfoWindow та же, что у `google_maps_flutter`, поэтому замена подложки на Google Maps затрагивает только `map_page.dart` (согласовывается с преподавателем).

## 7. Производительность (неделя 10)

Бесконечная прокрутка поиска, `ListView.builder`, `cached_network_image` с `memCacheWidth`, `const` и `buildWhen`. Unit-тест нашёл, что debounce не экономил запросы; это исправлено. Подробности и методика профилирования в DevTools: [docs/performance.md](docs/performance.md).

## 8. Нативные возможности (неделя 11)

- **Камера — сканер ISBN** (`mobile_scanner`): штрих-код → проверка контрольной цифры ISBN-10/13 (`domain/isbn.dart`) → поиск в Open Library (`findByIsbn`) → форма добавления. Ручной ввод ISBN, фонарик, смена камеры, обработка отказа в доступе к камере.
- **Собственный Platform Channel** `kz.almau.reading_tracker/device` (`MethodChannel`, Kotlin — `MainActivity.kt`):
  - `getDeviceInfo` — производитель, модель, версия Android, API, версия приложения;
  - `getBatteryLevel` — заряд батареи (`BatteryManager`);
  - `shareText` — системное окно «Поделиться» (`Intent.ACTION_SEND`), кнопка в карточке книги.
  Dart-сторона — `data/services/device_channel.dart`; на Web/Windows — запасной вариант (буфер обмена).

## 9. CI/CD (неделя 12)

GitHub Actions — [`.github/workflows/ci.yml`](.github/workflows/ci.yml), на каждый push и PR:
`flutter pub get` → `dart format --set-exit-if-changed` → `flutter analyze` → `flutter test --coverage` (проверка > 40 %) → `flutter build apk --release --obfuscate`. APK и отчёт покрытия публикуются как артефакты пайплайна.

## 10. Тестирование (неделя 13)

| Вид | Файлы |
| --- | --- |
| Unit (domain) | `domain_test`, `isbn_test`, `map_cubit_test` (`distanceKm`) |
| Unit (BLoC, моки mocktail) | `library_bloc_test`, `search_bloc_test` (debounce, пагинация), `isbn_lookup_cubit_test`, `map_cubit_test`, `settings_controller_test` |
| Unit (репозитории / data) | `search_repository_test` (ошибки Dio → `Failure`, кэш, `hasMore`), `search_dto_test`, `device_channel_test` (MethodChannel) |
| Widget | `widget_test`, `search_page_test`, `map_page_test`, `scanner_page_test`, `device_section_test` |
| Integration | `integration_test/app_test.dart`: вход → добавление книги → библиотека → карточка → статистика → настройки |

```powershell
flutter test --coverage
```
```powershell
flutter test integration_test -d <device-id>
```
Результат: **102 теста, покрытие строк 44 %** (`coverage/lcov.info`).

## 11. Публикация (неделя 14)

Подпись через `key.properties`, адаптивная иконка и splash, `--obfuscate`, R8, **Firebase Crashlytics** (глобальный перехват ошибок + кнопка «Отправить тестовую ошибку» в настройках), пакет для Google Play: [docs/release.md](docs/release.md), [docs/store/](docs/store/).

## 12. Финальная презентация (неделя 15)

План защиты на 7–10 минут и вопросы для подготовки: [docs/presentation.md](docs/presentation.md).

---

## 13. Прогресс по неделям

- [x] **Неделя 1** — Dart-задачи (`dart_tasks/`), репозиторий, этот README
- [x] **Неделя 2** — экраны, тема Material 3, структура проекта, эскизы (`docs/sketches.md`)
- [x] **Неделя 3** — setState → InheritedWidget → Provider, сравнение (раздел 3, `examples/week3_state/`)
- [x] **Неделя 4** — BLoC, слои, Repository, DI (get_it)
- [x] **Неделя 5** — REST API (Open Library), JSON, состояния, debounce, pull-to-refresh
- [x] **Неделя 6** — SharedPreferences + Hive, offline-first
- [x] **Неделя 7** — GoRouter, вложенная навигация, redirect, адаптивный UI
- [x] **Неделя 8** — Firebase Auth, Firestore + rules, FCM (РК1 = среднее за недели 1–7)
- [x] **Неделя 9** — карта, маркеры, InfoWindow, геопозиция, обработка отказа в разрешении (раздел 6)
- [x] **Неделя 10** — пагинация, `ListView.builder`, кэш изображений, DevTools (раздел 7)
- [x] **Неделя 11** — камера (сканер ISBN) + собственный Platform Channel на Kotlin (раздел 8)
- [x] **Неделя 12** — GitHub Actions: format, analyze, test, APK-артефакт (раздел 9)
- [x] **Неделя 13** — unit, widget, integration-тесты, покрытие > 40 % (раздел 10)
- [x] **Неделя 14** — подпись, иконка, splash, обфускация, Crashlytics, пакет для Play (раздел 11)
- [x] **Неделя 15** — план презентации (раздел 12; РК2 = среднее за недели 8–15)

## 14. Известные ограничения
- Удаление книги не синхронизируется как «надгробие»: если удалить книгу офлайн на одном устройстве, при синхронизации со вторым она может вернуться.
- Скриншоты DevTools «до/после» снимаются на реальном устройстве и добавляются в `docs/devtools/` (методика — в `docs/performance.md`).
- Для Crashlytics и push на Android нужен `google-services.json` (`flutterfire configure`); без него приложение работает, а Crashlytics отключается.

## 15. Запуск
См. [SETUP.md](SETUP.md).
