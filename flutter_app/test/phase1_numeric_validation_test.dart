import 'package:flutter_test/flutter_test.dart';
import 'package:qamvio_pos/core/database/app_database.dart';

void main() {
  group('QAMVIO numeric validation', () {
    test('rejects NaN, infinity, negatives and excessive values', () {
      for (final value in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
        -5,
        1000000000001,
      ]) {
        expect(
          () => AppDatabase.validateFiniteNonNegative(value, 'amount'),
          throwsArgumentError,
        );
      }
    });

    test('rejects overflowed quantity multiplied by price', () {
      final lineTotal = 1e308 * 1e308;
      expect(lineTotal.isFinite, isFalse);
      expect(
        () => AppDatabase.validateFiniteNonNegative(lineTotal, 'line total'),
        throwsArgumentError,
      );
    });

    test('positive values must be finite and greater than zero', () {
      expect(
        () => AppDatabase.validateFinitePositive(0, 'quantity'),
        throwsArgumentError,
      );
      expect(
        () => AppDatabase.validateFinitePositive(double.nan, 'quantity'),
        throwsArgumentError,
      );
      expect(
        () => AppDatabase.validateFinitePositive(2.5, 'quantity'),
        returnsNormally,
      );
    });

    test('accepts ordinary finite non-negative values', () {
      expect(
        () => AppDatabase.validateFiniteNonNegative(0.3, 'amount'),
        returnsNormally,
      );
    });
  });
}
