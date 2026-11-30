import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reading_tracker/domain/failure.dart';
import 'package:reading_tracker/presentation/scanner/isbn_lookup_cubit.dart';

import 'support/fakes.dart';

void main() {
  late MockSearchRepository repo;

  setUp(() => repo = MockSearchRepository());

  const isbn = '9780441013593';

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'invalid barcode -> invalid, repository is not called',
    build: () => IsbnLookupCubit(repo),
    act: (c) => c.lookup('4006381333931'),
    expect: () => [const IsbnLookupState(status: IsbnLookupStatus.invalid)],
    verify: (_) => verifyNever(() => repo.findByIsbn(any())),
  );

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'found book',
    setUp: () => when(() => repo.findByIsbn(isbn))
        .thenAnswer((_) async => testBook('dune', title: 'Dune', isbn: isbn)),
    build: () => IsbnLookupCubit(repo),
    act: (c) => c.lookup('978-0-441-01359-3'),
    expect: () => [
      const IsbnLookupState(status: IsbnLookupStatus.loading, isbn: isbn),
      isA<IsbnLookupState>()
          .having((s) => s.status, 'status', IsbnLookupStatus.found)
          .having((s) => s.book?.title, 'title', 'Dune'),
    ],
  );

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'not found',
    setUp: () => when(() => repo.findByIsbn(isbn)).thenAnswer((_) async => null),
    build: () => IsbnLookupCubit(repo),
    act: (c) => c.lookup(isbn),
    skip: 1,
    expect: () => [const IsbnLookupState(status: IsbnLookupStatus.notFound, isbn: isbn)],
  );

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'network failure',
    setUp: () => when(() => repo.findByIsbn(isbn)).thenThrow(const Failure(FailureType.network)),
    build: () => IsbnLookupCubit(repo),
    act: (c) => c.lookup(isbn),
    skip: 1,
    expect: () => [
      const IsbnLookupState(
        status: IsbnLookupStatus.failure,
        isbn: isbn,
        failure: FailureType.network,
      ),
    ],
  );

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'unexpected error -> unknown failure, reset returns to idle',
    setUp: () => when(() => repo.findByIsbn(isbn)).thenThrow(Exception('boom')),
    build: () => IsbnLookupCubit(repo),
    act: (c) async {
      await c.lookup(isbn);
      c.reset();
    },
    skip: 2,
    expect: () => [const IsbnLookupState()],
  );

  blocTest<IsbnLookupCubit, IsbnLookupState>(
    'second scan while loading is ignored',
    setUp: () => when(() => repo.findByIsbn(isbn)).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return null;
    }),
    build: () => IsbnLookupCubit(repo),
    act: (c) {
      c
        ..lookup(isbn)
        ..lookup(isbn);
    },
    wait: const Duration(milliseconds: 50),
    verify: (_) => verify(() => repo.findByIsbn(isbn)).called(1),
  );
}
