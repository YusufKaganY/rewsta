import 'package:flutter_test/flutter_test.dart';

import 'package:rewsta/features/auth/validators.dart';

void main() {
  group('validateUsername', () {
    test('veritabanı kuralına uyan adı kabul eder', () {
      expect(validateUsername('deniz_99'), isNull);
    });

    test('kısa, uzun ve büyük harfli adları reddeder', () {
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('a' * 21), isNotNull);
      expect(validateUsername('Deniz'), isNotNull);
      expect(validateUsername('ser dar'), isNotNull);
    });
  });

  test('validateEmail bariz yazım hatalarını yakalar', () {
    expect(validateEmail('ogrenci@atauni.edu.tr'), isNull);
    expect(validateEmail('ogrenci.atauni.edu.tr'), isNotNull);
    expect(validateEmail(''), isNotNull);
  });

  test('validatePassword en az 6 karakter ister', () {
    expect(validatePassword('12345'), isNotNull);
    expect(validatePassword('123456'), isNull);
  });
}
