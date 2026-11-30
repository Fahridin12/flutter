import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/domain/entities/search_result.dart';
import 'package:reading_tracker/domain/failure.dart';
import 'package:reading_tracker/presentation/search/search_bloc.dart';

import 'support/fakes.dart';

void main() {
  late MockSearchRepository repo;

  setUp(() => repo = MockSearchRepository());

  const wait = Duration(milliseconds: 500); // больше debounce (400 мс)

  group('SearchBloc', () {
    blocTest<SearchBloc, SearchState>(
      'short query resets to initial without calling the API',
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchQueryChanged('a')),
      expect: () => [const SearchState()],
      verify: (_) => verifyNever(() => repo.searchBooks(any(), page: any(named: 'page'))),
    );

    blocTest<SearchBloc, SearchState>(
      'debounce: only the last query hits the repository',
      setUp: () => when(() => repo.searchBooks('dune', page: 1))
          .thenAnswer((_) async => SearchResult(books: testBooks(3))),
      build: () => SearchBloc(repo),
      act: (b) => b
        ..add(const SearchQueryChanged('du'))
        ..add(const SearchQueryChanged('dun'))
        ..add(const SearchQueryChanged('dune')),
      wait: wait,
      expect: () => [
        const SearchState(status: SearchStatus.loading, query: 'dune'),
        isA<SearchState>()
            .having((s) => s.status, 'status', SearchStatus.success)
            .having((s) => s.books.length, 'books', 3),
      ],
      verify: (_) {
        verify(() => repo.searchBooks('dune', page: 1)).called(1);
        verifyNever(() => repo.searchBooks('du', page: any(named: 'page')));
      },
    );

    blocTest<SearchBloc, SearchState>(
      'empty result -> empty status',
      setUp: () => when(() => repo.searchBooks(any(), page: 1))
          .thenAnswer((_) async => const SearchResult(books: [])),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchQueryChanged('zzzz')),
      wait: wait,
      skip: 1,
      expect: () => [const SearchState(status: SearchStatus.empty, query: 'zzzz')],
    );

    blocTest<SearchBloc, SearchState>(
      'failure is mapped to failure status',
      setUp: () => when(() => repo.searchBooks(any(), page: 1))
          .thenThrow(const Failure(FailureType.network)),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchQueryChanged('dune')),
      wait: wait,
      skip: 1,
      expect: () => [
        const SearchState(
          status: SearchStatus.failure,
          query: 'dune',
          failure: FailureType.network,
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'unexpected error -> unknown failure',
      setUp: () => when(() => repo.searchBooks(any(), page: 1)).thenThrow(Exception('boom')),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchQueryChanged('dune')),
      wait: wait,
      skip: 1,
      expect: () => [
        const SearchState(
          status: SearchStatus.failure,
          query: 'dune',
          failure: FailureType.unknown,
        ),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'cached results disable pagination',
      setUp: () => when(() => repo.searchBooks(any(), page: 1)).thenAnswer(
        (_) async => SearchResult(books: testBooks(2), fromCache: true, hasMore: true),
      ),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchQueryChanged('dune')),
      wait: wait,
      verify: (b) {
        expect(b.state.fromCache, isTrue);
        expect(b.state.hasMore, isFalse);
      },
    );

    blocTest<SearchBloc, SearchState>(
      'refresh reloads the current query without debounce',
      setUp: () => when(() => repo.searchBooks('dune', page: 1))
          .thenAnswer((_) async => SearchResult(books: testBooks(1))),
      seed: () => SearchState(status: SearchStatus.success, query: 'dune', books: testBooks(5)),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchRefreshed()),
      expect: () => [isA<SearchState>().having((s) => s.books.length, 'books', 1)],
    );

    blocTest<SearchBloc, SearchState>(
      'refresh with empty query does nothing',
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchRefreshed()),
      expect: () => <SearchState>[],
    );
  });

  group('SearchBloc pagination (week 10)', () {
    final firstPage = SearchState(
      status: SearchStatus.success,
      query: 'dune',
      books: testBooks(20),
      hasMore: true,
    );

    blocTest<SearchBloc, SearchState>(
      'next page appends books and increments page',
      setUp: () => when(() => repo.searchBooks('dune', page: 2))
          .thenAnswer((_) async => SearchResult(books: testBooks(20, start: 20))),
      seed: () => firstPage,
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchNextPageRequested()),
      expect: () => [
        isA<SearchState>().having((s) => s.isLoadingMore, 'isLoadingMore', true),
        isA<SearchState>()
            .having((s) => s.books.length, 'books', 40)
            .having((s) => s.page, 'page', 2)
            .having((s) => s.hasMore, 'hasMore', false)
            .having((s) => s.isLoadingMore, 'isLoadingMore', false),
      ],
    );

    blocTest<SearchBloc, SearchState>(
      'duplicates from the next page are skipped',
      setUp: () => when(() => repo.searchBooks('dune', page: 2))
          .thenAnswer((_) async => SearchResult(books: testBooks(5, start: 18), hasMore: true)),
      seed: () => firstPage,
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchNextPageRequested()),
      verify: (b) => expect(b.state.books.length, 23),
    );

    blocTest<SearchBloc, SearchState>(
      'next page error sets loadMoreFailed and keeps books',
      setUp: () => when(() => repo.searchBooks('dune', page: 2))
          .thenThrow(const Failure(FailureType.timeout)),
      seed: () => firstPage,
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchNextPageRequested()),
      verify: (b) {
        expect(b.state.loadMoreFailed, isTrue);
        expect(b.state.isLoadingMore, isFalse);
        expect(b.state.books.length, 20);
        expect(b.state.page, 1);
      },
    );

    blocTest<SearchBloc, SearchState>(
      'no request when there are no more pages',
      seed: () => firstPage.copyWith(hasMore: false),
      build: () => SearchBloc(repo),
      act: (b) => b.add(const SearchNextPageRequested()),
      expect: () => <SearchState>[],
    );

    blocTest<SearchBloc, SearchState>(
      'repeated scroll events while loading are dropped',
      setUp: () => when(() => repo.searchBooks('dune', page: 2)).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return SearchResult(books: testBooks(20, start: 20), hasMore: true);
      }),
      seed: () => firstPage,
      build: () => SearchBloc(repo),
      act: (b) => b
        ..add(const SearchNextPageRequested())
        ..add(const SearchNextPageRequested())
        ..add(const SearchNextPageRequested()),
      wait: const Duration(milliseconds: 200),
      verify: (_) => verify(() => repo.searchBooks('dune', page: 2)).called(1),
    );
  });
}
