import '../entities/book.dart';
import '../entities/search_result.dart';

abstract class SearchRepository {
  /// Размер страницы поиска (неделя 10: пагинация).
  static const pageSize = 20;

  /// Поиск книг во внешнем каталоге. Бросает [Failure].
  Future<SearchResult> searchBooks(String query, {int page = 1});

  /// Неделя 11: поиск книги по ISBN (из сканера). `null` — книга не найдена.
  /// Бросает [Failure] при ошибке сети.
  Future<Book?> findByIsbn(String isbn);
}
