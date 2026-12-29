import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/core/app_config.dart';

void main() {
  group('AppConfig.isValid', () {
    test('accepts a valid HTTPS Supabase endpoint and publishable key', () {
      expect(
        AppConfig.isValid(
          url: 'https://project.supabase.co',
          publishableKey: 'sb_publishable_example',
        ),
        isTrue,
      );
    });

    test('rejects an empty endpoint or key', () {
      expect(
        AppConfig.isValid(url: '', publishableKey: 'key'),
        isFalse,
      );
      expect(
        AppConfig.isValid(
          url: 'https://project.supabase.co',
          publishableKey: '  ',
        ),
        isFalse,
      );
    });

    test('rejects malformed and non-HTTPS endpoints', () {
      for (final url in [
        'https://',
        'http://project.supabase.co',
        'not-a-url',
        'https://?query=value',
      ]) {
        expect(
          AppConfig.isValid(url: url, publishableKey: 'key'),
          isFalse,
          reason: 'Expected "$url" to be rejected.',
        );
      }
    });

    test('trims harmless surrounding whitespace', () {
      expect(
        AppConfig.isValid(
          url: '  https://project.supabase.co  ',
          publishableKey: '  sb_publishable_example  ',
        ),
        isTrue,
      );
    });
  });
}
