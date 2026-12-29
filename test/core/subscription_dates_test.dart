import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/core/subscription_dates.dart';

void main() {
  group('addMonthsClamped', () {
    test('clamps the 31st to the last day of February', () {
      expect(
        addMonthsClamped(DateTime.utc(2027, 1, 31, 14, 25), 1),
        DateTime.utc(2027, 2, 28, 14, 25),
      );
    });

    test('keeps February 29 in a leap year', () {
      expect(
        addMonthsClamped(DateTime.utc(2028, 1, 31), 1),
        DateTime.utc(2028, 2, 29),
      );
    });

    test('preserves the day when the target month supports it', () {
      expect(
        addMonthsClamped(DateTime.utc(2027, 3, 15, 9, 30), 2),
        DateTime.utc(2027, 5, 15, 9, 30),
      );
    });

    test('supports year boundaries', () {
      expect(
        addMonthsClamped(DateTime.utc(2026, 12, 31), 2),
        DateTime.utc(2027, 2, 28),
      );
    });

    test('zero months keeps the same instant', () {
      final date = DateTime.utc(2027, 6, 12, 8, 45, 3, 120, 50);
      expect(addMonthsClamped(date, 0), date);
    });

    test('rejects negative durations', () {
      expect(
        () => addMonthsClamped(DateTime.utc(2027, 1, 1), -1),
        throwsArgumentError,
      );
    });
  });
}
