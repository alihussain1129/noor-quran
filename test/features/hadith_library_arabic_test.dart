import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_library.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

String _json(List<Object?> items, {bool checked = true}) => jsonEncode({
  'v': 1,
  'source': 'test fixture',
  'termsChecked': checked,
  'items': items,
});

Map<String, Object?> _ar(String id, {String text = 'نص', Object? book}) => {
  'id': id,
  'reference': 'ref $id',
  'book': ?book,
  'ar': {'text': text},
};

void main() {
  test('Arabic-only items are kept with no invented grade or source', () {
    final lib = HadithLibrary.parse(_json([_ar('1', text: ' نص ', book: 3)]))!;
    final h = lib.byId('1')!;
    expect(h.ar!.text, ' نص ');
    expect(h.ar!.grade, '');
    expect(h.ar!.attribution, '');
    expect(h.ur, isNull);
    expect(h.en, isNull);
    expect(h.book, 3);
  });

  test('Arabic with empty text is dropped', () {
    final lib = HadithLibrary.parse(
      _json([_ar('1', text: '  '), _ar('2')]),
    )!;
    expect(lib.items.map((i) => i.id), ['2']);
  });

  test('a bad book value is ignored, not repaired', () {
    final lib = HadithLibrary.parse(
      _json([_ar('1', book: '3'), _ar('2', book: 0), _ar('3', book: -1)]),
    )!;
    expect(lib.items.every((i) => i.book == null), isTrue);
  });

  test('arabicPool follows the terms gate', () {
    final on = HadithLibrary.parse(_json([_ar('1'), _ar('2')]))!;
    expect(on.arabicPool().map((c) => c.id), ['1', '2']);
    expect(on.arabicPool().every((c) => c.kind == ContentKind.hadith), isTrue);
    final off = HadithLibrary.parse(_json([_ar('1')], checked: false))!;
    expect(off.arabicPool(), isEmpty);
  });

  test('translation pools do not include Arabic-only items', () {
    final lib = HadithLibrary.parse(_json([_ar('1')]))!;
    expect(lib.pool(TranslationLang.urdu), isEmpty);
    expect(lib.pool(TranslationLang.english), isEmpty);
  });
}
