import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_pack_installer.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/tafseer_position.dart';
import 'package:noor/features/quran/data/tafseer_search.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
String _pack(String id, String src, String format, List<List<Object>> rows) =>
    jsonEncode({
      'format': 'noor-tafseer-pack',
      'v': 1,
      'id': id,
      'title': 'TEST $id',
      'author': 'Author $id',
      'language': 'en',
      'textFormat': format,
      'sourceId': src,
      'sourceName': 'Test source',
      'entries': [
        for (final r in rows)
          {'surah': r[0], 'ayahStart': r[1], 'ayahEnd': r[2], 'body': r[3]},
      ],
    });

Future<TafseerSearchRepository> _repo() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  await TafseerPackInstaller.install(
    db,
    _pack('pack_a', 'src_a', 'plain', [
      [1, 1, 3, 'TEST-ALPHA first body'],
      [1, 4, 7, 'TEST-BETA second body 100% sure'],
      [2, 1, 5, 'TEST under_score text'],
    ]),
    allowUncleared: true,
  );
  await TafseerPackInstaller.install(
    db,
    _pack('pack_b', 'src_b', 'html', [
      [1, 1, 7, '<p>TEST-ALPHA html body</p>'],
      [3, 1, 10, '<div>TEST plain words</div>'],
    ]),
    allowUncleared: true,
  );
  return TafseerSearchRepository(db);
}

Future<ProviderContainer> _container(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('search', () {
    test(
      'matches ignoring case, across packs, in surah and ayah order',
      () async {
        final r = await _repo();
        final p = await r.search('alpha');
        expect(
          p.hits.map((h) => '${h.pack} ${h.surah}:${h.ayahStart}-${h.ayahEnd}'),
          ['pack_a 1:1-3', 'pack_b 1:1-7'],
        );
      },
    );

    test('can be limited to one pack', () async {
      final r = await _repo();
      final p = await r.search('alpha', packId: 'pack_a');
      expect(p.hits.single.pack, 'pack_a');
    });

    test('percent and underscore in the query are literal', () async {
      final r = await _repo();
      // A single character is below tafseerSearchMinChars, so use 2+ chars.
      // Literal matches: only the bodies containing "0%" and "_s".
      expect((await r.search('0%')).hits.single.ayahStart, 4);
      expect((await r.search('_s')).hits.single.surah, 2);
      // As SQL wildcards these would match many bodies; literally, none.
      expect((await r.search('%e')).hits, isEmpty);
      expect((await r.search('%_')).hits, isEmpty);
      expect((await r.search('t_s')).hits, isEmpty);
    });

    test(
      'text inside HTML tags is not searched, and snippets have no tags',
      () async {
        final r = await _repo();
        expect((await r.search('div')).hits, isEmpty);
        final p = await r.search('html');
        expect(p.hits.single.pack, 'pack_b');
        expect(p.hits.single.snippet.contains('<'), isFalse);
      },
    );

    test('too short, blank or too long queries return nothing', () async {
      final r = await _repo();
      for (final q in ['', ' a ', 'x' * (tafseerSearchMaxChars + 1)]) {
        final p = await r.search(q);
        expect(p.hits, isEmpty);
        expect(p.hasMore, isFalse);
      }
    });

    test('paging walks through all hits and says when it is done', () async {
      final r = await _repo();
      final first = await r.search('test', limit: 2);
      expect(first.hits, hasLength(2));
      expect(first.hasMore, isTrue);
      expect(first.nextOffset, 2);
      final last = await r.search('test', limit: 2, offset: 4);
      expect(last.hits, hasLength(1));
      expect(last.hasMore, isFalse);
    });

    test('an unknown pack or no match gives an empty page', () async {
      final r = await _repo();
      expect((await r.search('alpha', packId: 'nope')).hits, isEmpty);
      expect((await r.search('zzzz')).hits, isEmpty);
    });
  });

  group('snippet', () {
    test('long text is cut around the match with ellipses', () {
      final body = '${'x' * 100} needle ${'y' * 100}';
      final s = tafseerSnippet(body, 'plain', 'needle');
      expect(s.startsWith('…'), isTrue);
      expect(s.endsWith('…'), isTrue);
      expect(s.contains('needle'), isTrue);
      expect(s.length, lessThan(body.length));
    });

    test(
      'a match at the start has no leading ellipsis, spaces are collapsed',
      () {
        final s = tafseerSnippet('needle   \n  here', 'plain', 'NEEDLE');
        expect(s, 'needle here');
      },
    );

    test('html is stripped and a missing match starts from the beginning', () {
      expect(
        tafseerSnippet('<p>hello <b>world</b></p>', 'html', 'world'),
        'hello world',
      );
      expect(tafseerSnippet('abc', 'plain', 'zzz'), 'abc');
    });
  });

  group('last read position', () {
    test('a saved position is restored by a new container', () async {
      final c = await _container({});
      await c.read(tafseerLastReadProvider.notifier).save('pack_a', 2, 255);
      expect(
        c.read(tafseerLastReadProvider),
        const TafseerPosition('pack_a', 2, 255),
      );
      final prefs = c.read(sharedPrefsProvider);
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);
      expect(
        c2.read(tafseerLastReadProvider),
        const TafseerPosition('pack_a', 2, 255),
      );
    });

    test('positions that are not real ayahs are not saved', () async {
      final c = await _container({});
      final n = c.read(tafseerLastReadProvider.notifier);
      await n.save('pack_a', 0, 1);
      await n.save('pack_a', 115, 1);
      await n.save('pack_a', 1, 8);
      await n.save('pack_a', 1, 0);
      await n.save('', 1, 1);
      expect(c.read(tafseerLastReadProvider), isNull);
    });

    test('invalid or wrongly typed stored values are ignored', () async {
      for (final bad in <Map<String, Object>>[
        {
          'tafseer.lastread.pack': 'p',
          'tafseer.lastread.surah': 1,
          'tafseer.lastread.ayah': 99,
        },
        {
          'tafseer.lastread.pack': 'p',
          'tafseer.lastread.surah': 'one',
          'tafseer.lastread.ayah': 1,
        },
        {'tafseer.lastread.surah': 1, 'tafseer.lastread.ayah': 1},
      ]) {
        final c = await _container(bad);
        expect(c.read(tafseerLastReadProvider), isNull, reason: '$bad');
      }
    });
  });
}
