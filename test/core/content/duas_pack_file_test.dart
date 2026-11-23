import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/duas_pack_file.dart';

// SYNTHETIC TEST FIXTURES. None of this text is a real dua.
Map<String, Object?> _entry([Map<String, Object?> over = const {}]) => {
  'id': 'fixture_one',
  'category': 'SYNTHETIC CATEGORY',
  'arabic': 'SYNTHETIC ARABIC ONE',
  ...over,
};

Map<String, Object?> _pack([Map<String, Object?> over = const {}]) => {
  'format': duasPackFormat,
  'v': duasPackVersion,
  'id': 'fixture_pack',
  'title': 'SYNTHETIC TEST PACK',
  'sourceId': 'fixture_source',
  'sourceName': 'Synthetic Source',
  'entries': [_entry()],
  ...over,
};

String _raw(Map<String, Object?> m) => jsonEncode(m);

Matcher _invalid(String part) => throwsA(
  isA<InvalidDuasPack>().having((e) => e.message, 'message', contains(part)),
);

void main() {
  group('parseDuasPack accepts', () {
    test('a minimal pack', () {
      final p = parseDuasPack(_raw(_pack()));
      expect(p.id, 'fixture_pack');
      expect(p.entries, hasLength(1));
      expect(p.entries.first.translations, isEmpty);
      expect(p.publisher, isNull);
    });

    test('optional fields and translations', () {
      final p = parseDuasPack(
        _raw(
          _pack({
            'publisher': 'Pub',
            'attribution': 'Credit line',
            'entries': [
              _entry({
                'title': 'T',
                'transliteration': 'tr',
                'reference': 'ref 1',
                'translations': {'en': 'English', 'ur': 'Urdu'},
              }),
            ],
          }),
        ),
      );
      expect(p.publisher, 'Pub');
      expect(p.attribution, 'Credit line');
      expect(p.entries.first.translations, {'en': 'English', 'ur': 'Urdu'});
      expect(p.entries.first.reference, 'ref 1');
    });

    test('keeps the Arabic exactly, including spaces and newlines', () {
      const exact = '  SYNTHETIC \n ARABIC  ';
      final p = parseDuasPack(
        _raw(
          _pack({
            'entries': [
              _entry({'arabic': exact}),
            ],
          }),
        ),
      );
      expect(p.entries.first.arabic, exact);
    });

    test('ignores unknown extra keys', () {
      final p = parseDuasPack(_raw(_pack({'extra': 1})));
      expect(p.id, 'fixture_pack');
    });

    test('checksum is the SHA-256 of the file text', () {
      final raw = _raw(_pack());
      expect(
        parseDuasPack(raw).checksumSha256,
        sha256.convert(utf8.encode(raw)).toString(),
      );
    });
  });

  group('parseDuasPack rejects', () {
    test('text that is not JSON', () {
      expect(() => parseDuasPack('{nope'), _invalid('not valid JSON'));
    });

    test('JSON that is not an object', () {
      expect(() => parseDuasPack('[]'), _invalid('one JSON object'));
    });

    test('the wrong format name', () {
      expect(
        () => parseDuasPack(_raw(_pack({'format': 'noor-tafseer-pack'}))),
        _invalid('not a noor-duas-pack'),
      );
    });

    test('an unsupported version', () {
      expect(
        () => parseDuasPack(_raw(_pack({'v': 2}))),
        _invalid('unsupported version'),
      );
    });

    test('a bad pack id', () {
      expect(
        () => parseDuasPack(_raw(_pack({'id': 'Bad Id'}))),
        _invalid('id "Bad Id"'),
      );
    });

    test('a missing sourceId', () {
      final m = _pack()..remove('sourceId');
      expect(() => parseDuasPack(_raw(m)), _invalid('"sourceId"'));
    });

    test('a missing title', () {
      final m = _pack()..remove('title');
      expect(() => parseDuasPack(_raw(m)), _invalid('"title"'));
    });

    test('empty or missing entries', () {
      expect(
        () => parseDuasPack(_raw(_pack({'entries': []}))),
        _invalid('non-empty list'),
      );
    });

    test('an entry that is not an object', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': ['x'],
            }),
          ),
        ),
        _invalid('entry 0 is not an object'),
      );
    });

    test('a bad entry id', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({'id': 'Bad Id'}),
              ],
            }),
          ),
        ),
        _invalid('entry 0: id "Bad Id"'),
      );
    });

    test('a repeated entry id', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [_entry(), _entry()],
            }),
          ),
        ),
        _invalid('used twice'),
      );
    });

    test('a missing category', () {
      final e = _entry()..remove('category');
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [e],
            }),
          ),
        ),
        _invalid('"category"'),
      );
    });

    test('empty Arabic', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({'arabic': '   '}),
              ],
            }),
          ),
        ),
        _invalid('arabic is missing or empty'),
      );
    });

    test('translations that are not an object', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({'translations': 'x'}),
              ],
            }),
          ),
        ),
        _invalid('translations must be an object'),
      );
    });

    test('a translation language that is not a short code', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({
                  'translations': {'English': 'x'},
                }),
              ],
            }),
          ),
        ),
        _invalid('not a short code'),
      );
    });

    test('an empty translation text', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({
                  'translations': {'en': ''},
                }),
              ],
            }),
          ),
        ),
        _invalid('translation "en"'),
      );
    });

    test('an optional field that is not text', () {
      expect(
        () => parseDuasPack(
          _raw(
            _pack({
              'entries': [
                _entry({'reference': 5}),
              ],
            }),
          ),
        ),
        _invalid('"reference" must be text'),
      );
    });
  });
}
