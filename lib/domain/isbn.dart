/// Неделя 11: проверка и нормализация ISBN, отсканированного камерой.
/// Чистый Dart (domain) — покрыт unit-тестами.
abstract final class Isbn {
  /// Убирает пробелы и дефисы, приводит X к верхнему регистру.
  static String normalize(String raw) => raw.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  /// Валидный ISBN-10 или ISBN-13 (с проверкой контрольной цифры).
  static bool isValid(String raw) {
    final s = normalize(raw);
    if (RegExp(r'^\d{9}[\dX]$').hasMatch(s)) return _validIsbn10(s);
    if (RegExp(r'^97[89]\d{10}$').hasMatch(s)) return _validIsbn13(s);
    return false;
  }

  static bool _validIsbn10(String s) {
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      final ch = s[i];
      final v = ch == 'X' ? 10 : int.parse(ch);
      sum += v * (10 - i);
    }
    return sum % 11 == 0;
  }

  static bool _validIsbn13(String s) {
    var sum = 0;
    for (var i = 0; i < 13; i++) {
      sum += int.parse(s[i]) * (i.isEven ? 1 : 3);
    }
    return sum % 10 == 0;
  }

  /// Отсканированный штрих-код: возвращает нормализованный ISBN или `null`,
  /// если это не ISBN (например, обычный EAN-13 товара).
  static String? fromBarcode(String? raw) {
    if (raw == null) return null;
    final s = normalize(raw);
    return isValid(s) ? s : null;
  }
}
