# Неделя 10. Оптимизация производительности

## Что сделано в коде

| Проблема | Решение | Где |
| --- | --- | --- |
| Поиск грузил только первые 20 результатов | Бесконечная прокрутка: событие `SearchNextPageRequested`, `droppable()` против дублей, дедупликация по `id`, футер «загрузка / повторить» | `search_bloc.dart`, `search_page.dart` |
| `ListView.separated` + разделители | `ListView.builder` с `itemCount = books + footer`, ключи `ValueKey(book.id)` | `search_page.dart` |
| Обложки декодировались в полном разрешении | `CachedNetworkImage` + `memCacheWidth = width × devicePixelRatio`: картинка декодируется сразу в размере виджета (≈ в 4–6 раз меньше памяти на обложку) | `common/book_cover.dart` |
| Debounce не экономил запросы | После задержки проверяется `emit.isDone`: отменённый `restartable()` обработчик больше не ходит в API (раньше каждый введённый символ давал запрос) | `search_bloc.dart` |
| Лишние перерисовки | `const`-конструкторы (линтер `prefer_const_constructors`), `BlocBuilder.buildWhen`, `listenWhen` у карты | весь `presentation/` |
| Библиотека | Уже на `ListView.builder` / `GridView.builder` | `library_page.dart` |

## Как профилировать (Flutter DevTools)

1. Запустить в profile-режиме на реальном устройстве (в debug замеры не показательны):
   ```bash
   flutter run --profile
   ```
2. В консоли нажать `v` (или открыть ссылку DevTools из вывода).
3. **Performance**: включить *Track widget builds*, на экране «Поиск» ввести запрос
   (например, `tolkien`) и быстро пролистать 100+ результатов. Смотреть на
   *Frame time (UI / Raster)* — цель ниже 16 мс (60 FPS), без красных кадров (jank).
4. **Memory**: на том же сценарии нажать *GC*, затем сравнить *Dart Heap* и *External*
   (декодированные картинки) до и после прокрутки.
5. Сделать скриншоты «до» (коммит `e9ffcdc`) и «после» (текущая версия) и положить в
   `docs/devtools/`.

## Результаты замеров

> Заполняется по скриншотам DevTools с реального устройства (шаги выше).

| Метрика (поиск, прокрутка 100 книг) | До | После |
| --- | --- | --- |
| Среднее время кадра UI, мс | | |
| Среднее время кадра Raster, мс | | |
| Кадров с jank (> 16 мс) | | |
| Память External (картинки), МБ | | |
| HTTP-запросов при вводе «tolkien» | 7 (по запросу на символ после 2-го) | 1 |

Скриншоты: `docs/devtools/before_performance.png`, `after_performance.png`,
`before_memory.png`, `after_memory.png`.
