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

  test('no database, archive or fixture file is bundled as an asset', () {
    final bad = <String>[];
    final dir = Directory('assets');
    if (dir.existsSync()) {
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        // The one owner-confirmed Hadith database is meant to ship.
        if (f.path.replaceAll('\\', '/') == 'assets/hadith/hadith.db') {
          continue;
        }
        final name = f.path.toLowerCase();
        if (RegExp(r'\.(db|sqlite|sqlite3|zip)$').hasMatch(name) ||
            name.contains('fixture')) {
          bad.add(f.path);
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

  test('a debug-signed release build is marked NOT FOR DISTRIBUTION', () {
    expect(gradle.contains('-NOT-FOR-DISTRIBUTION'), isTrue);
    expect(gradle.contains('Noor (NOT FOR DISTRIBUTION)'), isTrue);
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
