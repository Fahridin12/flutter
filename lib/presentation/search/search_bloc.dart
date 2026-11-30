import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/book.dart';
import '../../domain/failure.dart';
import '../../domain/repositories/search_repository.dart';

sealed class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => [];
}

class SearchQueryChanged extends SearchEvent {
  const SearchQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

/// Pull-to-refresh: повторить текущий запрос без debounce.
class SearchRefreshed extends SearchEvent {
  const SearchRefreshed();
}

/// Неделя 10: бесконечная прокрутка — загрузить следующую страницу.
class SearchNextPageRequested extends SearchEvent {
  const SearchNextPageRequested();
}

enum SearchStatus { initial, loading, success, empty, failure }

class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.books = const [],
    this.fromCache = false,
    this.failure,
    this.page = 1,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.loadMoreFailed = false,
  });

  final SearchStatus status;
  final String query;
  final List<Book> books;
  final bool fromCache;
  final FailureType? failure;

  /// Номер последней загруженной страницы.
  final int page;
  final bool hasMore;
  final bool isLoadingMore;
  final bool loadMoreFailed;

  SearchState copyWith({
    int? page,
    List<Book>? books,
    bool? hasMore,
    bool? isLoadingMore,
    bool? loadMoreFailed,
  }) {
    return SearchState(
      status: status,
      query: query,
      books: books ?? this.books,
      fromCache: fromCache,
      failure: failure,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
    );
  }

  @override
  List<Object?> get props =>
      [status, query, books, fromCache, failure, page, hasMore, isLoadingMore, loadMoreFailed];
}

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc(this._repository) : super(const SearchState()) {
    // restartable: новый ввод отменяет предыдущий обработчик -> debounce через Future.delayed.
    on<SearchQueryChanged>(_onQueryChanged, transformer: restartable());
    on<SearchRefreshed>(_onRefreshed, transformer: droppable());
    // droppable: пока страница грузится, повторные события прокрутки игнорируются.
    on<SearchNextPageRequested>(_onNextPage, transformer: droppable());
  }

  static const minQueryLength = 2;
  static const debounce = Duration(milliseconds: 400);

  final SearchRepository _repository;

  Future<void> _onQueryChanged(SearchQueryChanged event, Emitter<SearchState> emit) async {
    final query = event.query.trim();
    if (query.length < minQueryLength) {
      emit(const SearchState());
      return;
    }
    await Future<void>.delayed(debounce);
    // restartable() отменил этот обработчик (пришёл новый ввод) — запрос в API не нужен.
    if (emit.isDone) return;
    emit(SearchState(status: SearchStatus.loading, query: query));
    await _loadFirstPage(query, emit);
  }

  Future<void> _onRefreshed(SearchRefreshed event, Emitter<SearchState> emit) async {
    final query = state.query;
    if (query.length < minQueryLength) return;
    await _loadFirstPage(query, emit);
  }

  Future<void> _loadFirstPage(String query, Emitter<SearchState> emit) async {
    try {
      final result = await _repository.searchBooks(query);
      emit(SearchState(
        status: result.books.isEmpty ? SearchStatus.empty : SearchStatus.success,
        query: query,
        books: result.books,
        fromCache: result.fromCache,
        hasMore: result.hasMore && !result.fromCache,
      ));
    } on Failure catch (f) {
      emit(SearchState(status: SearchStatus.failure, query: query, failure: f.type));
    } catch (_) {
      emit(SearchState(status: SearchStatus.failure, query: query, failure: FailureType.unknown));
    }
  }

  Future<void> _onNextPage(SearchNextPageRequested event, Emitter<SearchState> emit) async {
    final current = state;
    if (current.status != SearchStatus.success || !current.hasMore || current.isLoadingMore) return;

    emit(current.copyWith(isLoadingMore: true, loadMoreFailed: false));
    final nextPage = current.page + 1;
    try {
      final result = await _repository.searchBooks(current.query, page: nextPage);
      // Пока страница грузилась, пользователь мог ввести новый запрос.
      if (state.query != current.query) return;
      final known = {for (final b in current.books) b.id};
      final fresh = result.books.where((b) => known.add(b.id));
      emit(state.copyWith(
        page: nextPage,
        books: [...current.books, ...fresh],
        hasMore: result.hasMore,
        isLoadingMore: false,
      ));
    } catch (_) {
      if (state.query != current.query) return;
      emit(state.copyWith(isLoadingMore: false, loadMoreFailed: true));
    }
  }
}
