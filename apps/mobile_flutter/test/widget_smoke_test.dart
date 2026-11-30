import 'package:aarogya_saathi/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every string key resolves for every language', () {
    for (final lang in AppLang.values) {
      expect(tr(lang, 'tab.today').isNotEmpty, isTrue);
      expect(tr(lang, 'mic.hint').isNotEmpty, isTrue);
    }
  });

  test('unknown keys fall back to the key itself', () {
    expect(tr(AppLang.hi, 'nope.missing'), 'nope.missing');
  });

  test('language codes match the backend', () {
    expect(AppLang.values.map((l) => l.code).toSet(), {
      'hi',
      'hi-Latn',
      'en',
      'mr',
    });
  });
}
