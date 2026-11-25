import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quranenc_installer.dart';

void main() {
  final manifest = jsonDecode(
    File('assets/content/quranenc/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final packs = (manifest['packs'] as List).cast<Map<String, dynamic>>();

  test('the manifest lists both packs', () {
    expect(packs.map((p) => p['id']).toSet(), {
      'quranenc.urdu_junagarhi',
      'quranenc.english_saheeh',
    });
  });

  for (final p in packs) {
    test('${p['id']}: checksum, coverage, footnotes and credit data', () {
      final bytes = File('assets/content/quranenc/${p['file']}')
          .readAsBytesSync();
      expect(sha256.convert(bytes).toString(), p['sha256']);
      final raw = utf8.decode(bytes);
      expect(sha256.convert(utf8.encode(raw)).toString(), p['sha256']);
      final pack = parseQuranEncPack(raw);
      expect(pack.rows.length, 6236);
      expect(pack.rows.first.surah, 1);
      expect(
        pack.rows.where((r) => r.footnotes != null).length,
        greaterThan(100),
      );
      expect(pack.meta['version'], isNotEmpty);
      expect(pack.meta['source_url'], startsWith('https://quranenc.com/'));
    });
  }

  Map<String, dynamic> load() {
    final f = File('assets/content/quranenc/${packs.first['file']}');
    return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  }

  test('a duplicated verse is refused', () {
    final d = load();
    (d['rows'] as List)[1] = (d['rows'] as List)[0];
    expect(
      () => parseQuranEncPack(jsonEncode(d)),
      throwsA(isA<InvalidQuranEncFile>()),
    );
  });

  test('a missing version is refused', () {
    final d = load();
    (d['meta'] as Map).remove('version');
    expect(
      () => parseQuranEncPack(jsonEncode(d)),
      throwsA(isA<InvalidQuranEncFile>()),
    );
  });

  test('a missing verse is refused', () {
    final d = load();
    (d['rows'] as List).removeLast();
    expect(
      () => parseQuranEncPack(jsonEncode(d)),
      throwsA(isA<InvalidQuranEncFile>()),
    );
  });
}
