import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_tracker/core/di/injection.dart';
import 'package:reading_tracker/domain/repositories/geo_repository.dart';
import 'package:reading_tracker/presentation/map/map_cubit.dart';
import 'package:reading_tracker/presentation/map/map_page.dart';

import 'support/fakes.dart';
import 'support/test_app.dart';

void main() {
  late FakeGeoRepository geo;

  setUp(() {
    geo = FakeGeoRepository();
    getIt.registerFactory<MapCubit>(() => MapCubit(geo));
  });

  tearDown(getIt.reset);

  Future<void> pumpMap(WidgetTester tester) async {
    // Большой экран: карта отсекает маркеры за пределами видимой области.
    tester.view
      ..physicalSize = const Size(2400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrapForTest(MapPage(tileProvider: FakeTileProvider())));
    await tester.pumpAndSettle();
  }

  testWidgets('shows a marker for every place', (tester) async {
    await pumpMap(tester);
    expect(find.text('Библиотеки и места для чтения'), findsOneWidget);
    expect(find.byType(LocationMarker), findsNWidgets(3));
  });

  testWidgets('tapping a marker opens the info window, close hides it', (tester) async {
    await pumpMap(tester);

    await tester.tap(find.byType(LocationMarker).first);
    await tester.pumpAndSettle();
    expect(find.byType(LocationInfoCard), findsOneWidget);

    await tester.tap(
        find.descendant(of: find.byType(LocationInfoCard), matching: find.byIcon(Icons.close)));
    await tester.pumpAndSettle();
    expect(find.byType(LocationInfoCard), findsNothing);
  });

  testWidgets('filter chip leaves only bookstores', (tester) async {
    await pumpMap(tester);
    await tester.tap(find.text('Книжные'));
    await tester.pumpAndSettle();
    expect(find.byType(LocationMarker), findsOneWidget);
  });

  testWidgets('list mode is sorted by distance; tap returns to map with info', (tester) async {
    await pumpMap(tester);
    await tester.tap(find.byTooltip('Показать списком'));
    await tester.pumpAndSettle();

    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title! as Text).data)
        .toList();
    expect(titles, ['Near Library', 'Reading Cafe', 'Far Bookstore']);

    await tester.tap(find.text('Far Bookstore'));
    await tester.pumpAndSettle();
    expect(find.byType(LocationInfoCard), findsOneWidget);
    expect(find.text('+7 700 000 00 00'), findsOneWidget);
  });

  testWidgets('denied permission shows banner; "Allow" asks again', (tester) async {
    geo.next = const UserPosition(latitude: 43.2, longitude: 76.8, access: LocationAccess.denied);
    await pumpMap(tester);

    expect(find.byType(MaterialBanner), findsOneWidget);
    expect(find.textContaining('Нет доступа к геопозиции'), findsOneWidget);

    geo.next = const UserPosition(latitude: 43.2, longitude: 76.8, access: LocationAccess.granted);
    await tester.tap(find.text('Разрешить'));
    await tester.pumpAndSettle();

    expect(geo.positionCalls, 2);
    expect(find.byType(MaterialBanner), findsNothing);
  });

  testWidgets('permanently denied permission opens app settings', (tester) async {
    geo.next =
        const UserPosition(latitude: 43.2, longitude: 76.8, access: LocationAccess.deniedForever);
    await pumpMap(tester);

    await tester.tap(find.widgetWithText(TextButton, 'Настройки'));
    await tester.pump();
    expect(geo.openedSettingsFor, LocationAccess.deniedForever);
  });

  testWidgets('disabled location service shows its own message', (tester) async {
    geo.next =
        const UserPosition(latitude: 43.2, longitude: 76.8, access: LocationAccess.serviceDisabled);
    await pumpMap(tester);
    expect(find.text('Геолокация на устройстве выключена'), findsOneWidget);
  });
}
