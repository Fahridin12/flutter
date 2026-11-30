import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_tracker/domain/entities/library_location.dart';
import 'package:reading_tracker/domain/repositories/geo_repository.dart';
import 'package:reading_tracker/presentation/map/map_cubit.dart';

import 'support/fakes.dart';

void main() {
  group('distanceKm', () {
    test('is zero for the same point', () {
      expect(distanceKm(43.2, 76.9, 43.2, 76.9), 0);
    });

    test('matches known distance Almaty -> Astana (~970 km)', () {
      expect(distanceKm(43.2389, 76.8897, 51.1605, 71.4704), closeTo(970, 15));
    });

    test('is symmetric', () {
      expect(
        distanceKm(43.2, 76.9, 43.3, 77.0),
        closeTo(distanceKm(43.3, 77.0, 43.2, 76.9), 1e-9),
      );
    });
  });

  group('MapCubit', () {
    late FakeGeoRepository repo;

    setUp(() => repo = FakeGeoRepository());

    test('initial state uses fallback position and is loading', () async {
      final cubit = MapCubit(repo);
      expect(cubit.state.status, MapStatus.loading);
      expect(cubit.state.position.isReal, isFalse);
      await cubit.close();
    });

    blocTest<MapCubit, MapState>(
      'load fetches locations and the real position',
      build: () => MapCubit(repo),
      act: (c) => c.load(),
      verify: (c) {
        expect(c.state.status, MapStatus.ready);
        expect(c.state.locations, hasLength(3));
        expect(c.state.position.isReal, isTrue);
        expect(repo.positionCalls, 1);
      },
    );

    blocTest<MapCubit, MapState>(
      'permission denied keeps fallback position with access code',
      build: () {
        repo.next = const UserPosition(
          latitude: 43.2075,
          longitude: 76.8837,
          access: LocationAccess.deniedForever,
        );
        return MapCubit(repo);
      },
      act: (c) async {
        await c.load();
        await c.openSettings();
      },
      verify: (c) {
        expect(c.state.position.isReal, isFalse);
        expect(c.state.position.access, LocationAccess.deniedForever);
        expect(repo.openedSettingsFor, LocationAccess.deniedForever);
      },
    );

    blocTest<MapCubit, MapState>(
      'visible places are filtered by type',
      build: () => MapCubit(repo),
      act: (c) async {
        await c.load();
        c.setFilter(LocationType.bookstore);
      },
      verify: (c) {
        expect(c.state.filter, LocationType.bookstore);
        expect(c.state.visible.map((l) => l.id), ['far']);
      },
    );

    blocTest<MapCubit, MapState>(
      'all places are sorted nearest first',
      build: () => MapCubit(repo),
      act: (c) => c.load(),
      verify: (c) => expect(c.state.visible.map((l) => l.id), ['near', 'cafe', 'far']),
    );

    blocTest<MapCubit, MapState>(
      'selection is kept by a matching filter and cleared by a hiding one',
      build: () => MapCubit(repo),
      act: (c) async {
        await c.load();
        c.select('near');
        expect(c.state.selected?.id, 'near');
        c.setFilter(LocationType.library);
        expect(c.state.selected?.id, 'near');
        c.setFilter(LocationType.readingCafe);
      },
      verify: (c) => expect(c.state.selected, isNull),
    );

    test('distanceTo uses the current position', () async {
      final cubit = MapCubit(repo);
      await cubit.load();
      expect(cubit.state.distanceTo(testLocations.first), lessThan(1));
      await cubit.close();
    });
  });
}
