import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_library.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

Map<String, Object?> _text(String t, String g) => {
  'text': t,
  'grade': g,
  'attribution': 'Agreed upon',
};

Map<String, Object?> _item(
  String id, {
  bool ur = true,
  bool en = true,
  bool ar = false,
  String ref = 'صحيح مسلم (1/ 545) (791).',
  String urGrade = 'صحيح',
}) => {
  'id': id,
  'reference': ref,
  if (ur) 'ur': _text('اردو متن $id', urGrade),
  if (en) 'en': _text('English text $id', 'Authentic'),
  if (ar) 'ar': _text('نص عربي $id', 'صحيح'),
};

String _json(List<Object?> items, {bool checked = true, int v = 1}) =>
    jsonEncode({
      'v': v,
      'source': 'HadeethEnc.com',
      'termsChecked': checked,
      'items': items,
    });

void main() {
  test('parses items and keeps the texts exactly', () {
    final lib = HadithLibrary.parse(_json([_item('5', ar: true)]))!;
    expect(lib.items, hasLength(1));
    final h = lib.byId('5')!;
    expect(h.reference, 'صحيح مسلم (1/ 545) (791).');
    expect(h.ur!.text, 'اردو متن 5');
    expect(h.en!.grade, 'Authentic');
    expect(h.en!.attribution, 'Agreed upon');
    expect(h.ar!.text, 'نص عربي 5');
    expect(lib.byId('missing'), isNull);
  });

  test('pools follow the chosen translation language', () {
    final lib = HadithLibrary.parse(
      _json([_item('1'), _item('2', ur: false)]),
    )!;
    expect(lib.pool(TranslationLang.urdu).map((c) => c.id), ['1']);
    expect(lib.pool(TranslationLang.english).map((c) => c.id), ['1', '2']);
    expect(
      lib.pool(TranslationLang.urdu).every((c) => c.kind == ContentKind.hadith),
      isTrue,
    );
  });

  test('no hadith are offered until the terms are checked', () {
    final lib = HadithLibrary.parse(_json([_item('1')], checked: false))!;
    expect(lib.items, hasLength(1));
    expect(lib.pool(TranslationLang.urdu), isEmpty);
    expect(lib.pool(TranslationLang.english), isEmpty);
  });

  test('incomplete entries are dropped, not repaired', () {
    final lib = HadithLibrary.parse(
      _json([
        _item('1', ref: ''),
        _item('2', en: false, urGrade: ''),
        _item('3', urGrade: ''),
        {'reference': 'x', 'en': _text('no id', 'Authentic')},
        'garbage',
      ]),
    )!;
    expect(lib.items.map((i) => i.id), ['3']);
    expect(lib.byId('3')!.ur, isNull);
    expect(lib.byId('3')!.en, isNotNull);
    expect(lib.pool(TranslationLang.urdu), isEmpty);
  });

  test(
    'source text, grade, attribution and reference are preserved exactly',
    () {
      final lib = HadithLibrary.parse(
        _json([
          {
            'id': '  source-id  ',
            'reference': '  Original reference  ',
            'ur': {
              'text': '  Original Urdu text\\n',
              'grade': '  صحيح  ',
              'attribution': '  Original attribution  ',
            },
          },
        ]),
      )!;

      final item = lib.items.single;
      expect(item.id, '  source-id  ');
      expect(item.reference, '  Original reference  ');
      expect(item.ur!.text, '  Original Urdu text\\n');
      expect(item.ur!.grade, '  صحيح  ');
      expect(item.ur!.attribution, '  Original attribution  ');
    },
  );

  test('an invalid file gives null', () {
    expect(HadithLibrary.parse('not json'), isNull);
    expect(HadithLibrary.parse(_json([_item('1')], v: 2)), isNull);
    expect(HadithLibrary.parse('{"v":1,"items":"x"}'), isNull);
    expect(HadithLibrary.parse('[]'), isNull);
  });
}
