import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/core/di/injection.dart';
import 'package:reading_tracker/core/router/app_router.dart';
import 'package:reading_tracker/domain/entities/book.dart';
import 'package:reading_tracker/presentation/library/library_bloc.dart';
import 'package:reading_tracker/presentation/scanner/isbn_lookup_cubit.dart';
import 'package:reading_tracker/presentation/scanner/isbn_scanner_page.dart';

import 'support/fakes.dart';
import 'support/test_app.dart';

/// Камера в тестах недоступна: превью заменено кнопками, «сканирующими» код.
Widget _fakeScanner(BuildContext context, void Function(String? code) onCode) => Column(
      children: [
        ElevatedButton(onPressed: () => onCode('9780441013593'), child: const Text('scan-book')),
        ElevatedButton(onPressed: () => onCode('4006381333931'), child: const Text('scan-product')),
      ],
    );

void main() {
  late MockSearchRepository repo;

  setUp(() {
    repo = MockSearchRepository();
    getIt.registerFactory<IsbnLookupCubit>(() => IsbnLookupCubit(repo));
  });

  tearDown(getIt.reset);

  Future<void> pumpScanner(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/scan',
      routes: [
        GoRoute(
          path: '/scan',
          name: AppRoutes.scan,
          builder: (_, __) => const IsbnScannerPage(scannerBuilder: _fakeScanner),
        ),
        GoRoute(
          path: '/add',
          name: AppRoutes.add,
          builder: (_, state) {
            final book = state.extra! as Book;
            return Scaffold(body: Text('add:${book.title}:${book.isbn}'));
          },
        ),
      ],
    );
    await tester.pumpWidget(
      BlocProvider<LibraryBloc>.value(
        value: LibraryBloc(InMemoryLibraryRepository()),
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('non-ISBN barcode shows a hint and stays on the scanner', (tester) async {
    await pumpScanner(tester);
    await tester.tap(find.text('scan-product'));
    await tester.pump();

    expect(find.text('Штрих-код не является ISBN-10 или ISBN-13'), findsOneWidget);
    verifyNever(() => repo.findByIsbn(any()));
  });

  testWidgets('found ISBN opens the add form with the book', (tester) async {
    when(() => repo.findByIsbn('9780441013593'))
        .thenAnswer((_) async => testBook('dune', title: 'Dune', isbn: '9780441013593'));

    await pumpScanner(tester);
    await tester.tap(find.text('scan-book'));
    await tester.pumpAndSettle();

    expect(find.text('add:Dune:9780441013593'), findsOneWidget);
  });

  testWidgets('unknown ISBN opens an empty form prefilled with ISBN', (tester) async {
    when(() => repo.findByIsbn(any())).thenAnswer((_) async => null);

    await pumpScanner(tester);
    await tester.tap(find.text('scan-book'));
    await tester.pumpAndSettle();

    expect(find.text('add::9780441013593'), findsOneWidget);
  });

  testWidgets('ISBN can be entered manually', (tester) async {
    when(() => repo.findByIsbn('0441013597'))
        .thenAnswer((_) async => testBook('dune', title: 'Dune', isbn: '0441013597'));

    await pumpScanner(tester);
    await tester.tap(find.text('Ввести ISBN вручную'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0-441-01359-7');
    await tester.tap(find.text('Найти'));
    await tester.pumpAndSettle();

    expect(find.text('add:Dune:0441013597'), findsOneWidget);
  });
}
