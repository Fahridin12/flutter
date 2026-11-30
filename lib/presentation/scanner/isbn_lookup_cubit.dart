import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/book.dart';
import '../../domain/failure.dart';
import '../../domain/isbn.dart';
import '../../domain/repositories/search_repository.dart';

enum IsbnLookupStatus { idle, invalid, loading, found, notFound, failure }

class IsbnLookupState extends Equatable {
  const IsbnLookupState({
    this.status = IsbnLookupStatus.idle,
    this.isbn,
    this.book,
    this.failure,
  });

  final IsbnLookupStatus status;
  final String? isbn;
  final Book? book;
  final FailureType? failure;

  @override
  List<Object?> get props => [status, isbn, book, failure];
}

/// Неделя 11: штрих-код с камеры -> проверка ISBN -> поиск книги в Open Library.
class IsbnLookupCubit extends Cubit<IsbnLookupState> {
  IsbnLookupCubit(this._repository) : super(const IsbnLookupState());

  final SearchRepository _repository;

  bool get isBusy => state.status == IsbnLookupStatus.loading;

  Future<void> lookup(String? rawCode) async {
    if (isBusy) return;
    final isbn = Isbn.fromBarcode(rawCode);
    if (isbn == null) {
      emit(const IsbnLookupState(status: IsbnLookupStatus.invalid));
      return;
    }
    emit(IsbnLookupState(status: IsbnLookupStatus.loading, isbn: isbn));
    try {
      final book = await _repository.findByIsbn(isbn);
      emit(IsbnLookupState(
        status: book == null ? IsbnLookupStatus.notFound : IsbnLookupStatus.found,
        isbn: isbn,
        book: book,
      ));
    } on Failure catch (f) {
      emit(IsbnLookupState(status: IsbnLookupStatus.failure, isbn: isbn, failure: f.type));
    } catch (_) {
      emit(IsbnLookupState(
        status: IsbnLookupStatus.failure,
        isbn: isbn,
        failure: FailureType.unknown,
      ));
    }
  }

  void reset() => emit(const IsbnLookupState());
}
