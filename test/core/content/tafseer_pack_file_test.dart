import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_pack_file.dart';

// All text here is fake on purpose. None of it is tafseer.
Map<String, Object?> _base() => {
  'format': 'noor-tafseer-pack',
  'v': 1,
  'id': 'test_pack',
  'title': 'TEST PACK',
  'author': 'Test Author',
  'language': 'en',
  'textFormat': 'plain',
  'sourceId': 'test_source',
  'sourceName': 'Test source',
  'entries': [
    {'surah': 1, 'ayahStart': 1, 'ayahEnd': 3, 'body': 'TEST-BODY-A'},
    {'surah': 1, 'ayahStart': 4, 'ayahEnd': 7, 'body': 'TEST-BODY-B'},
  ],
};

String _json(Map<String, Object?> m) => jsonEncode(m);

void _rejects(Map<String, Object?> m) => expect(
  () => parseTafseerPack(_json(m)),
  throwsA(isA<InvalidTafseerPack>()),
);

void main() {
  test('a valid pack is read with all its fields', () {
    final p = parseTafseerPack(_json(_base()));
    expect(p.id, 'test_pack');
    expect(p.author, 'Test Author');
    expect(p.entries, hasLength(2));
    expect(p.entries.first.surah, 1);
    expect(p.direction, 'ltr');
    expect(p.publisher, isNull);
  });

  test('Arabic and Urdu packs are right-to-left', () {
    for (final lang in ['ar', 'ur']) {
      final m = _base()..['language'] = lang;
      expect(parseTafseerPack(_json(m)).direction, 'rtl', reason: lang);
    }
  });

  test('entry text is kept exactly, including spaces and Arabic marks', () {
    const body = ' \u0628\u0650\u0633\u0652\u0645\n  two  spaces\t';
    final m = _base()
      ..['entries'] = [
        {'surah': 2, 'ayahStart': 1, 'ayahEnd': 1, 'body': body},
      ];
    expect(parseTafseerPack(_json(m)).entries.single.body, body);
  });

  test(
    'the checksum is the SHA-256 of the file and changes with one letter',
    () {
      final raw = _json(_base());
      final p = parseTafseerPack(raw);
      expect(p.checksumSha256, sha256.convert(utf8.encode(raw)).toString());
      final other = parseTafseerPack(
        raw.replaceFirst('TEST-BODY-A', 'TEST-BODY-X'),
      );
      expect(other.checksumSha256, isNot(p.checksumSha256));
    },
  );

  test('not JSON, not an object, wrong format or version are rejected', () {
    expect(() => parseTafseerPack('nope'), throwsA(isA<InvalidTafseerPack>()));
    expect(() => parseTafseerPack('[1,2]'), throwsA(isA<InvalidTafseerPack>()));
    _rejects(_base()..['format'] = 'something-else');
    _rejects(_base()..['v'] = 2);
    _rejects(_base()..remove('v'));
  });

  test('missing or empty required fields are rejected', () {
    for (final k in [
      'id',
      'title',
      'author',
      'language',
      'textFormat',
      'sourceId',
      'sourceName',
    ]) {
      _rejects(_base()..remove(k));
      _rejects(_base()..[k] = '   ');
    }
  });

  test('a bad text format is rejected', () {
    _rejects(_base()..['textFormat'] = 'pdf');
  });

  test('ids that are not simple names are rejected', () {
    for (final bad in ['../evil', 'Upper', 'a b', 'ab', 'x/y']) {
      _rejects(_base()..['id'] = bad);
      _rejects(_base()..['sourceId'] = bad);
    }
  });

  test('empty or missing entries are rejected', () {
    _rejects(_base()..['entries'] = <Object?>[]);
    _rejects(_base()..remove('entries'));
    _rejects(_base()..['entries'] = ['text']);
  });

  test('a surah that does not exist is rejected', () {
    for (final s in [0, 115, -1]) {
      _rejects(
        _base()
          ..['entries'] = [
            {'surah': s, 'ayahStart': 1, 'ayahEnd': 1, 'body': 'x'},
          ],
      );
    }
  });

  test('an ayah beyond the end of the surah is rejected', () {
    _rejects(
      _base()
        ..['entries'] = [
          {'surah': 1, 'ayahStart': 1, 'ayahEnd': 8, 'body': 'x'},
        ],
    );
    _rejects(
      _base()
        ..['entries'] = [
          {'surah': 1, 'ayahStart': 0, 'ayahEnd': 1, 'body': 'x'},
        ],
    );
  });

  test('an end before the start is rejected', () {
    _rejects(
      _base()
        ..['entries'] = [
          {'surah': 2, 'ayahStart': 5, 'ayahEnd': 4, 'body': 'x'},
        ],
    );
  });

  test('numbers given as text are rejected, not guessed', () {
    _rejects(
      _base()
        ..['entries'] = [
          {'surah': '1', 'ayahStart': 1, 'ayahEnd': 1, 'body': 'x'},
        ],
    );
  });

  test('an empty or blank body is rejected', () {
    for (final b in ['', '   ', '\n']) {
      _rejects(
        _base()
          ..['entries'] = [
            {'surah': 1, 'ayahStart': 1, 'ayahEnd': 1, 'body': b},
          ],
      );
    }
  });

  test('overlapping ranges in one surah are rejected, neighbours are fine', () {
    _rejects(
      _base()
        ..['entries'] = [
          {'surah': 2, 'ayahStart': 1, 'ayahEnd': 5, 'body': 'a'},
          {'surah': 2, 'ayahStart': 5, 'ayahEnd': 8, 'body': 'b'},
        ],
    );
    final ok = _base()
      ..['entries'] = [
        {'surah': 2, 'ayahStart': 6, 'ayahEnd': 8, 'body': 'b'},
        {'surah': 2, 'ayahStart': 1, 'ayahEnd': 5, 'body': 'a'},
        {'surah': 3, 'ayahStart': 1, 'ayahEnd': 5, 'body': 'c'},
      ];
    expect(parseTafseerPack(_json(ok)).entries, hasLength(3));
  });

  test('the number of covered ayahs is counted', () {
    expect(parseTafseerPack(_json(_base())).ayahsCovered, 7);
  });

  test('a pack cannot clear its own licence, extra keys are ignored', () {
    final m = _base()
      ..['verification_status'] = 'verified'
      ..['redistribution_allowed'] = true
      ..['licence'] = {'cleared': true};
    final p = parseTafseerPack(_json(m));
    expect(p.id, 'test_pack');
    // TafseerPackFile has no licence field at all, by design.
    expect(p.toString(), isNot(contains('verified')));
  });

  test('a pack that is not covering everything is still valid', () {
    final p = parseTafseerPack(_json(_base()));
    expect(p.ayahsCovered, lessThan(6236));
  });
}
