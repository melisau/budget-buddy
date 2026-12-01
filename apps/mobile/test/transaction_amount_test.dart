import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/transactions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('typed amounts follow the same rules as the web', () {
    for (final (text, amount) in [
      ('1250', 1250.0),
      ('1.250', 1250.0),
      ('1,250', 1250.0),
      ('12,50', 12.5),
      ('1250.5', 1250.5),
      ('1.250,50', 1250.5),
      ('1,250.50', 1250.5),
      ('1.250.000,5', 1250000.5),
      (',5', 0.5),
      ('-1.250', -1250.0),
    ]) {
      expect(parseAmount(text), amount, reason: text);
    }
    for (final text in ['', '-', '0.001', '1234.567', '1.25.3', '12.']) {
      expect(parseAmount(text), isNull, reason: text);
    }
  });

  test('edit form amount text parses back to the same value', () {
    for (final amount in <num>[1500, 1500.5, 0.75, 2150.25, 1000000]) {
      expect(parseAmount(amountText(amount)), amount);
    }
  });
}
