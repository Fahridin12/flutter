import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:reading_tracker/domain/entities/book.dart';
import 'package:reading_tracker/domain/repositories/library_repository.dart';
import 'package:reading_tracker/presentation/library/library_bloc.dart';

/// Обёртка для widget-тестов: Material 3, локализация RU и LibraryBloc.
Widget wrapForTest(Widget child, {LibraryBloc? libraryBloc}) {
  final app = MaterialApp(
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(useMaterial3: true),
    home: child,
  );
  return BlocProvider<LibraryBloc>.value(
    value: libraryBloc ?? LibraryBloc(InMemoryLibraryRepository()),
    child: app,
  );
}

class InMemoryLibraryRepository implements LibraryRepository {
  InMemoryLibraryRepository([List<Book>? initial]) : _books = List.of(initial ?? []);

  final List<Book> _books;

  @override
  Future<List<Book>> getBooks() async => List.unmodifiable(_books);

  @override
  Future<void> saveBook(Book book) async {
    _books
      ..removeWhere((b) => b.id == book.id)
      ..add(book);
  }

  @override
  Future<void> deleteBook(String id) async => _books.removeWhere((b) => b.id == id);

  @override
  Future<void> syncWithCloud() async {}
}

/// Прозрачная PNG 1x1 — тайлы карты без сети в тестах.
final Uint8List transparentPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

class FakeTileProvider extends TileProvider {
  FakeTileProvider();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(transparentPng);
}
