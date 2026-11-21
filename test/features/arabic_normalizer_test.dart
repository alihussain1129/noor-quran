import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/arabic_normalizer.dart';

void main() {
  test('strips harakat and folds alef wasla', () {
    // ٱللَّهِ -> الله
    expect(
      normalizeArabic('\u0671\u0644\u0644\u0651\u064E\u0647\u0650'),
      '\u0627\u0644\u0644\u0647',
    );
  });

  test('dagger alef: dropped in plain form, full alef in alef form', () {
    // ٱلْعَـٰلَمِينَ
    const src =
        '\u0671\u0644\u0652\u0639\u064E\u0640\u0670\u0644\u064E\u0645\u0650\u064A\u0646\u064E';
    expect(normalizeArabic(src), '\u0627\u0644\u0639\u0644\u0645\u064A\u0646');
    expect(
      normalizeArabic(src, daggerAsAlef: true),
      '\u0627\u0644\u0639\u0627\u0644\u0645\u064A\u0646',
    );
  });

  test('alef with madda becomes hamza + alef; hamza forms fold to alef', () {
    expect(normalizeArabic('\u0622'), '\u0621\u0627');
    expect(normalizeArabic('\u0623\u0625'), '\u0627\u0627');
  });

  test('alef maqsura folds to ya', () {
    expect(normalizeArabic('\u0649'), '\u064A');
  });

  test('collapses whitespace and is idempotent', () {
    const src = '\u0642\u0644  \u0647\u0648\u0020';
    final once = normalizeArabic(src);
    expect(once, '\u0642\u0644 \u0647\u0648');
    expect(normalizeArabic(once), once);
  });

  test('hamza on carriers and ta marbuta are not folded', () {
    expect(normalizeArabic('\u0624\u0626\u0629'), '\u0624\u0626\u0629');
  });

  test('parses ayah references', () {
    expect(parseAyahReference('2:255'), (2, 255));
    expect(parseAyahReference(' 36 . 1 '), (36, 1));
    expect(parseAyahReference('115:1'), isNull);
    expect(parseAyahReference('2:0'), isNull);
    expect(parseAyahReference('2'), isNull);
    expect(parseAyahReference('abc'), isNull);
  });
}
