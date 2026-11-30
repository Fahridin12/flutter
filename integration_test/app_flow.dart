import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:reading_tracker/app.dart';
import 'package:reading_tracker/core/di/injection.dart';
import 'package:reading_tracker/data/datasources/search_cache_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Неделя 13: сквозной сценарий (end-to-end).
///
/// Используется дважды:
///  * integration_test/app_test.dart — на эмуляторе / устройстве;
///  (запуск: flutter test integration_test -d <device>)
///
/// Приложение запускается в демо-режиме (без Firebase): реальные DI, BLoC,
/// GoRouter, Hive и SharedPreferences.
/// Ожидание без pumpAndSettle: на сплэше крутится бесконечный индикатор,
/// а Hive выполняет настоящий файловый I/O (нужен runAsync).
Future<void> settle(WidgetTester tester, {int rounds = 25}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> startApp(WidgetTester tester) async {
  await tester.runAsync(() async {
    await getIt.reset();
    final dir = await Directory.systemTemp.createTemp('reading_tracker_e2e');
    Hive.init(dir.path);
    await Hive.openBox<String>(SearchCacheStorage.boxName);
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final prefs = await SharedPreferences.getInstance();
    await configureDependencies(prefs);
  });

  await tester.pumpWidget(const ReadingTrackerApp());
  await settle(tester);
}

Future<void> stopApp(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Hive.close();
    await getIt.reset();
  });
}

void defineAppFlowTests() {
  testWidgets('E2E: sign in -> add book -> library -> details -> stats', (tester) async {
    await startApp(tester);
    addTearDown(() => stopApp(tester));

    // 1. Защищённые маршруты: без входа — экран логина.
    expect(find.text('Быстрый демо-вход'), findsOneWidget);
    await tester.tap(find.text('Быстрый демо-вход'));
    await settle(tester);

    // 2. После входа redirect ведёт в пустую библиотеку.
    expect(find.text('Библиотека пуста'), findsOneWidget);

    // 3. Добавление книги вручную.
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    expect(find.text('Новая книга'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Мастер и Маргарита');
    await tester.enterText(fields.at(1), 'Михаил Булгаков');
    await tester.enterText(fields.at(2), '480');
    await tester.tap(find.text('Сохранить'));
    await settle(tester);

    // 4. Книга появилась в библиотеке (Hive + LibraryBloc).
    expect(find.text('Мастер и Маргарита'), findsOneWidget);
    expect(find.text('Библиотека пуста'), findsNothing);

    // 5. Карточка книги (маршрут с параметром /library/book/:id).
    await tester.tap(find.text('Мастер и Маргарита'));
    await settle(tester);
    expect(find.text('Михаил Булгаков'), findsOneWidget);
    expect(find.byTooltip('Поделиться'), findsOneWidget);

    // 6. Вкладка «Статистика» (вложенная навигация StatefulShellRoute).
    await tester.tap(find.text('Статистика').last);
    await settle(tester);
    expect(
        find.byType(NavigationBar).evaluate().isNotEmpty ||
            find.byType(NavigationRail).evaluate().isNotEmpty,
        isTrue);

    // 7. «Настройки»: секции недель 11 и 14 на месте.
    await tester.tap(find.text('Настройки').last);
    await settle(tester);
    expect(find.text('Устройство и платформа (Platform Channel)'), findsOneWidget);
  });
}
