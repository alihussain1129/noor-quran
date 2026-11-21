import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/content_layer.dart';

const _white = Color(0xFFF7F5EF);

Future<List<int>> _render({
  String? arabic,
  bool arabicIsQuran = true,
  String? translation,
  bool urdu = false,
  String reference = '2:255',
  bool referenceIsArabic = false,
  String? note,
  String? credit,
}) => renderContentLayerPng(
  width: 108,
  height: 234,
  arabic: arabic,
  arabicIsQuran: arabicIsQuran,
  translation: translation,
  urdu: urdu,
  reference: reference,
  referenceIsArabic: referenceIsArabic,
  note: note,
  credit: credit,
  color: _white,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('translation only layer is a valid PNG', () async {
    final png = await _render(translation: 'Hello world', reference: '1:1');
    expect(png.sublist(0, 4), [137, 80, 78, 71]);
  });

  test('Urdu translation only layer is a valid PNG', () async {
    final png = await _render(
      translation: 'اللہ کے نام سے',
      urdu: true,
      reference: '1:1',
    );
    expect(png.sublist(0, 4), [137, 80, 78, 71]);
  });

  test(
    'Quran Arabic with translation is valid and differs from without',
    () async {
      const ar = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';
      final both = await _render(arabic: ar, translation: 'Hello');
      final only = await _render(translation: 'Hello');
      expect(both.sublist(0, 4), [137, 80, 78, 71]);
      expect(both, isNot(equals(only)));
    },
  );

  test(
    'hadith layer with Arabic, grade, reference and credit renders',
    () async {
      final png = await _render(
        arabic: 'تَعَاهَدُوا هَذَا الْقُرْآنَ',
        arabicIsQuran: false,
        translation: 'Keep on reciting this Quran',
        reference: 'صحيح مسلم (1/ 545) (791).',
        referenceIsArabic: true,
        note: 'Authentic · Agreed upon',
        credit: 'HadeethEnc.com',
      );
      expect(png.sublist(0, 4), [137, 80, 78, 71]);
    },
  );

  test('different texts give different images', () async {
    final a = await _render(translation: 'First text');
    final b = await _render(translation: 'Second, quite different text');
    expect(a, isNot(equals(b)));
  });

  test('text that cannot fit is refused, never cut', () async {
    final huge = List.filled(4000, 'word').join(' ');
    expect(() => _render(translation: huge), throwsA(isA<StateError>()));
  });

  test('nothing to draw is refused', () async {
    expect(() => _render(reference: '1:1'), throwsA(isA<ArgumentError>()));
    expect(
      () => _render(arabic: '   ', translation: '  ', reference: '1:1'),
      throwsA(isA<ArgumentError>()),
    );
  });
}
