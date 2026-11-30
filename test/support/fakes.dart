import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/domain/entities/book.dart';
import 'package:reading_tracker/domain/entities/library_location.dart';
import 'package:reading_tracker/domain/repositories/geo_repository.dart';
import 'package:reading_tracker/domain/repositories/search_repository.dart';

class MockSearchRepository extends Mock implements SearchRepository {}

Book testBook(String id, {String? title, String author = 'Author', String? isbn}) {
  final now = DateTime(2026, 1, 1);
  return Book(
    id: id,
    title: title ?? 'Book $id',
    author: author,
    isbn: isbn,
    addedAt: now,
    updatedAt: now,
  );
}

List<Book> testBooks(int count, {int start = 0}) =>
    [for (var i = start; i < start + count; i++) testBook('b$i')];

const testLocations = [
  LibraryLocation(
    id: 'near',
    name: 'Near Library',
    address: 'Street 1',
    latitude: 43.2080,
    longitude: 76.8840,
    type: LocationType.library,
    openingHours: '09:00-18:00',
    description: 'Close to campus',
  ),
  LibraryLocation(
    id: 'far',
    name: 'Far Bookstore',
    address: 'Street 2',
    latitude: 43.2600,
    longitude: 76.9500,
    type: LocationType.bookstore,
    openingHours: '10:00-20:00',
    description: 'Across the city',
    phone: '+7 700 000 00 00',
  ),
  LibraryLocation(
    id: 'cafe',
    name: 'Reading Cafe',
    address: 'Street 3',
    latitude: 43.2200,
    longitude: 76.9000,
    type: LocationType.readingCafe,
    openingHours: '08:00-22:00',
    description: 'Coffee and books',
  ),
];

/// Управляемый фейк геопозиции: возвращает [next] и считает вызовы.
class FakeGeoRepository implements GeoRepository {
  FakeGeoRepository({UserPosition? next})
      : next = next ??
            const UserPosition(
                latitude: 43.2075, longitude: 76.8837, access: LocationAccess.granted);

  UserPosition next;
  int positionCalls = 0;
  LocationAccess? openedSettingsFor;

  @override
  UserPosition get fallbackPosition =>
      const UserPosition(latitude: 43.2075, longitude: 76.8837, access: LocationAccess.unavailable);

  @override
  List<LibraryLocation> getLocations() => testLocations;

  @override
  Future<UserPosition> getCurrentPosition() async {
    positionCalls++;
    return next;
  }

  @override
  Future<bool> openSettings(LocationAccess access) async {
    openedSettingsFor = access;
    return true;
  }
}
