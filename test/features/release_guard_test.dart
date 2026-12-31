import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _dartFiles(String dir) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

void main() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();

  test(
    'the debug hadith fixture is only used by files that check kDebugMode',
    () {
      final offenders = <String>[];
      for (final f in _dartFiles('lib')) {
        if (f.path.endsWith('debug_hadith_fixture.dart')) continue;
        final s = f.readAsStringSync();
        final uses =
            s.contains('debug_hadith_fixture.dart') ||
            s.contains('debugHadithFixture');
        if (uses && !s.contains('kDebugMode')) offenders.add(f.path);
      }
      expect(offenders, isEmpty);
    },
  );

  test('only explicitly approved content databases are bundled', () {
    final bad = <String>[];
    const allowed = {
      'assets/hadith/hadith.db',
      'assets/prebuilt_tafseer/quranenc_urdu_saadi_ur.db',
    };
    const manifestPath =
        'assets/prebuilt_tafseer/quranenc_urdu_saadi_ur.db.manifest.json';

    final manifestFile = File(manifestPath);
    // Present only while the owner review is complete and the DB is staged.
    if (manifestFile.existsSync()) {
      final manifest =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      expect(manifest, isA<Map<String, dynamic>>());
      expect(manifest['packId'], 'quranenc_urdu_saadi_ur');
      expect(manifest['sourceId'], 'quranenc_urdu_saadi_ur');
      expect(manifest['schemaVersion'], 1);
      expect(manifest['blockCount'], 7150);
      expect(manifest['uncoveredAyahCount'], 0);
      expect(manifest['dbBytes'], 15597568);
      expect(
        manifest['dbSha256'],
        'c771ab30a971591365f738d0c0f4a7e2ca344b198d9f57fde364b1b0f1be1bb7',
      );
      expect(manifest['integrityCheck'], 'ok');
      expect(
        File('assets/prebuilt_tafseer/quranenc_urdu_saadi_ur.db').lengthSync(),
        15597568,
      );
    }

    final dir = Directory('assets');
    if (dir.existsSync()) {
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        final normalized = f.path.replaceAll('\\', '/');
        final name = normalized.toLowerCase();
        if (allowed.contains(normalized) || normalized == manifestPath) {
          continue;
        }
        if (RegExp(r'\.(db|sqlite|sqlite3|zip)$').hasMatch(name) ||
            name.contains('fixture')) {
          bad.add(normalized);
        }
      }
    }
    expect(bad, isEmpty);
  });

  test(
    'release builds are blocked on the debug key unless explicitly allowed',
    () {
      expect(gradle.contains('ALLOW_DEBUG_SIGNING'), isTrue);
      expect(gradle.contains('Release build blocked'), isTrue);
      expect(
        RegExp(
          r'release\s*\{\s*(//[^\n]*\n\s*)*signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
        ).hasMatch(gradle),
        isFalse,
        reason: 'release must not silently use the debug key',
      );
    },
  );

  test('launcher label stays Noor and debug-signed builds are marked', () {
    expect(gradle.contains('-NOT-FOR-DISTRIBUTION'), isTrue);
    expect(gradle.contains('manifestPlaceholders["appLabel"] = "Noor"'), isTrue);
    expect(gradle.contains('Noor (NOT FOR DISTRIBUTION)'), isFalse);
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest.contains(r'android:label="${appLabel}"'), isTrue);
  });

  test('the project is ready for a protected key without storing one', () {
    expect(gradle.contains('key.properties'), isTrue);
    final ignore = File('.gitignore').readAsStringSync();
    for (final p in ['android/key.properties', '*.jks', '*.keystore']) {
      expect(ignore.split('\n').contains(p), isTrue, reason: p);
    }
  });

  test('no keystore or credential file is bundled in assets or android/', () {
    final bad = <String>[];
    for (final d in ['assets', 'android']) {
      final dir = Directory(d);
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        final n = f.path.toLowerCase();
        if (n.endsWith('.jks') ||
            n.endsWith('.keystore') ||
            n.endsWith('key.properties')) {
          bad.add(f.path);
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason: 'Keys stay outside the repo folder, never in Git',
    );
  });
}
