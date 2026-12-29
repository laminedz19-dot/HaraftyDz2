import 'package:flutter_test/flutter_test.dart';
import 'package:haraftydz2/core/search_text.dart';

void main() {
  group('normalizeSearchText', () {
    test('removes Arabic diacritics and tatweel', () {
      expect(normalizeSearchText('مُــعَلِّم'), 'معلم');
    });

    test('normalizes common Arabic alef variants', () {
      expect(normalizeSearchText('أحمد إكرام آمال ٱمين'), 'احمد اكرام امال امين');
    });

    test('normalizes alif maqsura to ya', () {
      expect(normalizeSearchText('مصطفى'), 'مصطفي');
    });

    test('collapses whitespace and lowercases Latin text', () {
      expect(normalizeSearchText('  Plombier\n   PRO  '), 'plombier pro');
    });

    test('keeps already normalized text stable', () {
      const value = 'معلم plombier';
      expect(normalizeSearchText(normalizeSearchText(value)), value);
    });
  });
}
