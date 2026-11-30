import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/core/di/injection.dart';
import 'package:reading_tracker/domain/entities/search_result.dart';
import 'package:reading_tracker/domain/failure.dart';
import 'package:reading_tracker/presentation/common/book_tile.dart';
import 'package:reading_tracker/presentation/common/state_views.dart';
import 'package:reading_tracker/presentation/search/search_bloc.dart';
import 'package:reading_tracker/presentation/search/search_page.dart';

import 'support/fakes.dart';
import 'support/test_app.dart';

void main() {
  late MockSearchRepository repo;

  setUp(() {
    repo = MockSearchRepository();
    getIt.registerFactory<SearchBloc>(() => SearchBloc(repo));
  });

  tearDown(getIt.reset);

  Future<void> search(WidgetTester tester, String query) async {
    await tester.pumpWidget(wrapForTest(const SearchPage()));
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(const Duration(milliseconds: 450)); // debounce
    await tester.pumpAndSettle();
  }

  testWidgets('initial state invites to search', (tester) async {
    await tester.pumpWidget(wrapForTest(const SearchPage()));
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.byTooltip('Сканировать ISBN'), findsOneWidget);
  });

  testWidgets('shows results built lazily with ListView.builder', (tester) async {
    when(() => repo.searchBooks('dune', page: 1))
        .thenAnswer((_) async => SearchResult(books: testBooks(3)));

    await search(tester, 'dune');

    expect(find.byType(BookTile), findsNWidgets(3));
    expect(find.text('Book b0'), findsOneWidget);
  });

  testWidgets('infinite scroll loads the next page', (tester) async {
    when(() => repo.searchBooks('dune', page: 1))
        .thenAnswer((_) async => SearchResult(books: testBooks(20), hasMore: true));
    when(() => repo.searchBooks('dune', page: 2))
        .thenAnswer((_) async => SearchResult(books: testBooks(20, start: 20)));

    await search(tester, 'dune');
    await tester.scrollUntilVisible(find.text('Book b39'), 500, scrollable: _list);
    await tester.pumpAndSettle();

    expect(find.text('Book b39'), findsOneWidget);
    verify(() => repo.searchBooks('dune', page: 2)).called(1);
  });

  testWidgets('next page error shows retry footer', (tester) async {
    when(() => repo.searchBooks('dune', page: 1))
        .thenAnswer((_) async => SearchResult(books: testBooks(20), hasMore: true));
    when(() => repo.searchBooks('dune', page: 2)).thenThrow(const Failure(FailureType.network));

    await search(tester, 'dune');
    await tester.scrollUntilVisible(find.text('Не удалось загрузить ещё'), 500, scrollable: _list);
    expect(find.text('Не удалось загрузить ещё'), findsOneWidget);
  });

  testWidgets('network error shows ErrorView and retry works', (tester) async {
    var calls = 0;
    when(() => repo.searchBooks('dune', page: 1)).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw const Failure(FailureType.network);
      return SearchResult(books: testBooks(1));
    });

    await search(tester, 'dune');
    expect(find.byType(ErrorView), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(BookTile), findsOneWidget);
  });

  testWidgets('cached results show the offline banner', (tester) async {
    when(() => repo.searchBooks('dune', page: 1))
        .thenAnswer((_) async => SearchResult(books: testBooks(2), fromCache: true));

    await search(tester, 'dune');
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
  });

  testWidgets('empty result shows "nothing found"', (tester) async {
    when(() => repo.searchBooks(any(), page: 1))
        .thenAnswer((_) async => const SearchResult(books: []));
    await search(tester, 'qwerty');
    expect(find.byIcon(Icons.search_off), findsOneWidget);
  });
}

/// Прокручиваемая область списка результатов (а не SearchBar / TextField).
final _list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
