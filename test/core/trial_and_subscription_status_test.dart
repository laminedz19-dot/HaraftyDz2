import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/core/subscription_dates.dart';

void main() {
  group('trialRemainingDays', () {
    final now = DateTime.utc(2026, 12, 29, 10);

    test('returns zero when there is no trial end date', () {
      expect(trialRemainingDays(null, now), 0);
    });

    test('returns zero at the exact expiry instant', () {
      expect(trialRemainingDays(now, now), 0);
    });

    test('returns zero after expiry', () {
      expect(
        trialRemainingDays(now.subtract(const Duration(microseconds: 1)), now),
        0,
      );
    });

    test('rounds any positive remainder up to one day', () {
      expect(
        trialRemainingDays(
          now.add(const Duration(microseconds: 1)),
          now,
        ),
        1,
      );
    });

    test('rounds one day plus a small remainder up to two days', () {
      expect(
        trialRemainingDays(
          now.add(const Duration(days: 1, microseconds: 1)),
          now,
        ),
        2,
      );
    });

    test('calculates using absolute instants across time zones', () {
      final localNow = DateTime.utc(2026, 12, 29, 10).toLocal();
      final utcEnd = DateTime.utc(2026, 12, 30, 9);
      expect(trialRemainingDays(utcEnd, localNow), 1);
    });
  });

  group('subscriptionStartAfterCurrent', () {
    final now = DateTime.utc(2026, 12, 29, 10);

    test('starts now when there is no active subscription', () {
      expect(subscriptionStartAfterCurrent(now), now);
    });

    test('starts after the latest active subscription', () {
      final end = now.add(const Duration(days: 20));
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: end),
        end,
      );
    });

    test('starts now when the previous subscription has expired', () {
      final expired = now.subtract(const Duration(seconds: 1));
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: expired),
        now,
      );
    });

    test('starts now when the previous subscription ends exactly now', () {
      expect(
        subscriptionStartAfterCurrent(now, latestActiveEnd: now),
        now,
      );
    });
  });
}
