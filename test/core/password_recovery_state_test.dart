import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:haraftydz2/features/auth/password_recovery_state.dart';

void main() {
  group('nextPasswordRecoveryState', () {
    test('enters recovery mode when the recovery link is received', () {
      expect(
        nextPasswordRecoveryState(
          current: false,
          event: AuthChangeEvent.passwordRecovery,
        ),
        isTrue,
      );
    });

    test('keeps recovery mode during user updates', () {
      expect(
        nextPasswordRecoveryState(
          current: true,
          event: AuthChangeEvent.userUpdated,
        ),
        isTrue,
      );
    });

    test('keeps recovery mode during token refresh', () {
      expect(
        nextPasswordRecoveryState(
          current: true,
          event: AuthChangeEvent.tokenRefreshed,
        ),
        isTrue,
      );
    });

    test('leaves recovery mode after sign out', () {
      expect(
        nextPasswordRecoveryState(
          current: true,
          event: AuthChangeEvent.signedOut,
        ),
        isFalse,
      );
    });

    test('does not enter recovery mode for ordinary auth events', () {
      expect(
        nextPasswordRecoveryState(
          current: false,
          event: AuthChangeEvent.signedIn,
        ),
        isFalse,
      );
    });
  });
}
