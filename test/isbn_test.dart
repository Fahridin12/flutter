import 'package:flutter_test/flutter_test.dart';
import 'package:reading_tracker/domain/isbn.dart';

void main() {
  group('Isbn', () {
    test('normalize removes spaces and dashes, uppercases X', () {
      expect(Isbn.normalize(' 978-0-441-01359-3 '), '9780441013593');
      expect(Isbn.normalize('0-8044-2957-x'), '080442957X');
    });

    test('accepts valid ISBN-13', () {
      expect(Isbn.isValid('9780441013593'), isTrue);
      expect(Isbn.isValid('978-5-17-090630-7'), isTrue);
    });

    test('accepts valid ISBN-10 including X check digit', () {
      expect(Isbn.isValid('0441013597'), isTrue);
      expect(Isbn.isValid('080442957X'), isTrue);
    });

    test('rejects wrong check digit, wrong length and non-book EAN', () {
      expect(Isbn.isValid('9780441013594'), isFalse);
      expect(Isbn.isValid('0441013598'), isFalse);
      expect(Isbn.isValid('12345'), isFalse);
      expect(Isbn.isValid('4006381333931'), isFalse);
      expect(Isbn.isValid(''), isFalse);
    });

    test('fromBarcode returns normalized ISBN or null', () {
      expect(Isbn.fromBarcode('978-0441013593'), '9780441013593');
      expect(Isbn.fromBarcode('4006381333931'), isNull);
      expect(Isbn.fromBarcode(null), isNull);
    });
  });
}
