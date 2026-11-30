import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/data/datasources/open_library_api.dart';
import 'package:reading_tracker/data/datasources/search_cache_storage.dart';
import 'package:reading_tracker/data/models/search_dto.dart';
import 'package:reading_tracker/data/repositories/search_repository_impl.dart';
import 'package:reading_tracker/domain/failure.dart';

import 'support/fakes.dart';

class MockOpenLibraryApi extends Mock implements OpenLibraryApi {}

class MockSearchCache extends Mock implements SearchCacheStorage {}

SearchResponseDto _response(int count, {int numFound = 100, int start = 0}) => SearchResponseDto(
      numFound: numFound,
      docs: [
        for (var i = start; i < start + count; i++)
          BookDocDto(key: '/works/OL${i}W', title: 'Book $i'),
      ],
    );

DioException _dioError(DioExceptionType type, {int? status}) => DioException(
      requestOptions: RequestOptions(path: '/search.json'),
      type: type,
      response: status == null
          ? null
          : Response<dynamic>(
              requestOptions: RequestOptions(path: '/search.json'), statusCode: status),
    );

void main() {
  late MockOpenLibraryApi api;
  late MockSearchCache cache;
  late SearchRepositoryImpl repo;

  setUp(() {
    api = MockOpenLibraryApi();
    cache = MockSearchCache();
    repo = SearchRepositoryImpl(api: api, cache: cache);
    when(() => cache.save(any(), any())).thenAnswer((_) async {});
  });

  group('searchBooks', () {
    test('maps DTOs, caches the first page and reports hasMore', () async {
      when(() => api.search('dune', page: 1, limit: 20)).thenAnswer((_) async => _response(20));

      final result = await repo.searchBooks('dune');

      expect(result.books, hasLength(20));
      expect(result.books.first.id, 'OL0W');
      expect(result.hasMore, isTrue);
      expect(result.fromCache, isFalse);
      verify(() => cache.save('dune', any())).called(1);
    });

    test('last page has no more results and is not cached', () async {
      when(() => api.search('dune', page: 3, limit: 20))
          .thenAnswer((_) async => _response(5, numFound: 45, start: 40));

      final result = await repo.searchBooks('dune', page: 3);

      expect(result.books, hasLength(5));
      expect(result.hasMore, isFalse);
      verifyNever(() => cache.save(any(), any()));
    });

    test('documents without title are skipped', () async {
      when(() => api.search('x', page: 1, limit: 20)).thenAnswer(
        (_) async => const SearchResponseDto(
          numFound: 2,
          docs: [BookDocDto(key: '/works/A'), BookDocDto(key: '/works/B', title: 'B')],
        ),
      );
      final result = await repo.searchBooks('x');
      expect(result.books.map((b) => b.title), ['B']);
    });

    test('network error falls back to the cache', () async {
      when(() => api.search('dune', page: 1, limit: 20))
          .thenThrow(_dioError(DioExceptionType.connectionError));
      when(() => cache.read('dune')).thenReturn(testBooks(2));

      final result = await repo.searchBooks('dune');

      expect(result.fromCache, isTrue);
      expect(result.books, hasLength(2));
    });

    final cases = {
      DioExceptionType.connectionTimeout: FailureType.timeout,
      DioExceptionType.receiveTimeout: FailureType.timeout,
      DioExceptionType.connectionError: FailureType.network,
      DioExceptionType.cancel: FailureType.unknown,
      DioExceptionType.unknown: FailureType.unknown,
    };
    cases.forEach((dioType, failureType) {
      test('$dioType without cache -> Failure($failureType)', () async {
        when(() => api.search('dune', page: 1, limit: 20)).thenThrow(_dioError(dioType));
        when(() => cache.read('dune')).thenReturn(null);

        expect(
          () => repo.searchBooks('dune'),
          throwsA(isA<Failure>().having((f) => f.type, 'type', failureType)),
        );
      });
    });

    test('bad response -> server failure with status code', () async {
      when(() => api.search('dune', page: 2, limit: 20))
          .thenThrow(_dioError(DioExceptionType.badResponse, status: 503));

      expect(
        () => repo.searchBooks('dune', page: 2),
        throwsA(isA<Failure>()
            .having((f) => f.type, 'type', FailureType.server)
            .having((f) => f.message, 'message', '503')),
      );
    });

    test('format error -> parse failure', () async {
      when(() => api.search('dune', page: 1, limit: 20)).thenThrow(const FormatException('bad'));
      expect(
        () => repo.searchBooks('dune'),
        throwsA(isA<Failure>().having((f) => f.type, 'type', FailureType.parse)),
      );
    });
  });

  group('findByIsbn (week 11)', () {
    test('returns the first book with the scanned ISBN', () async {
      when(() => api.search('isbn:9780441013593', limit: 1)).thenAnswer(
        (_) async => const SearchResponseDto(
          numFound: 1,
          docs: [
            BookDocDto(key: '/works/OL1W', title: 'Dune', isbn: ['0441013597'])
          ],
        ),
      );

      final book = await repo.findByIsbn('9780441013593');

      expect(book?.title, 'Dune');
      expect(book?.isbn, '9780441013593');
    });

    test('returns null when nothing is found', () async {
      when(() => api.search(any(), limit: 1)).thenAnswer((_) async => const SearchResponseDto());
      expect(await repo.findByIsbn('9780441013593'), isNull);
    });

    test('network error is mapped to Failure', () async {
      when(() => api.search(any(), limit: 1)).thenThrow(_dioError(DioExceptionType.sendTimeout));
      expect(
        () => repo.findByIsbn('9780441013593'),
        throwsA(isA<Failure>().having((f) => f.type, 'type', FailureType.timeout)),
      );
    });
  });
}
