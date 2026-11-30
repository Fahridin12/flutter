import 'book.dart';

class SearchResult {
  const SearchResult({required this.books, this.fromCache = false, this.hasMore = false});

  final List<Book> books;

  /// true — сеть недоступна, показаны ранее сохранённые результаты.
  final bool fromCache;

  /// Неделя 10: есть ли следующая страница (для бесконечной прокрутки).
  final bool hasMore;
}
