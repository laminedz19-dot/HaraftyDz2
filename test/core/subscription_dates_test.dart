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

    test('clamps leap day when adding twelve months to a non-leap year', () {
      expect(
        addMonthsClamped(DateTime.utc(2028, 2, 29, 18, 5), 12),
        DateTime.utc(2029, 2, 28, 18, 5),
      );
    });

    test('handles adding more than one year across a leap boundary', () {
      expect(
        addMonthsClamped(DateTime.utc(2027, 1, 31), 25),
        DateTime.utc(2029, 2, 28),
      );
    });
  });
  group('subscriptionStartAfterCurrent', () {
    test('starts now when there is no existing subscription', () {
      final now = DateTime.utc(2027, 4, 10, 12);
      expect(subscriptionStartAfterCurrent(now), now);
    });

    test('extends after the latest active subscription expiry', () {
      final now = DateTime.utc(2027, 4, 10, 12);
      final expiry = DateTime.utc(2027, 5, 20, 9);
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: expiry),
        expiry,
      );
    });

    test('starts now when the previous subscription has expired', () {
      final now = DateTime.utc(2027, 4, 10, 12);
      final expiry = DateTime.utc(2027, 4, 10, 11);
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: expiry),
        now,
      );
    });

    test('starts now when previous expiry equals now', () {
      final now = DateTime.utc(2027, 4, 10, 12);
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: now),
        now,
      );
    });

    test('normalizes a local-time expiry to UTC', () {
      final now = DateTime.utc(2027, 4, 10, 12);
      final expiry = DateTime(2027, 4, 10, 16);
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: expiry),
        expiry.toUtc(),
      );
    });
  });

  group('trialRemainingDays', () {
    final now = DateTime.utc(2027, 7, 1, 12);

    test('returns zero when no trial end exists', () {
      expect(trialRemainingDays(null, now), 0);
    });

    test('rounds any positive remainder up to one day', () {
      expect(
        trialRemainingDays(now.add(const Duration(minutes: 1)), now),
        1,
      );
    });

    test('rounds one day and one minute up to two days', () {
      expect(
        trialRemainingDays(now.add(const Duration(days: 1, minutes: 1)), now),
        2,
      );
    });

    test('returns zero at the exact expiry instant', () {
      expect(trialRemainingDays(now, now), 0);
    });

    test('returns zero after expiry', () {
      expect(
        trialRemainingDays(now.subtract(const Duration(seconds: 1)), now),
        0,
      );
    });

    test('compares timestamps consistently across time zones', () {
      final localEnd = now.add(const Duration(hours: 1)).toLocal();
      expect(trialRemainingDays(localEnd, now), 1);
    });
  });

}
