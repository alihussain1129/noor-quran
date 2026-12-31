import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/backup/backup_archive.dart';

Uint8List fakeSqlite() => Uint8List.fromList([
  ...utf8.encode('SQLite format 3\u0000'),
  ...List<int>.filled(32, 0),
]);

void main() {
  group('NoorBackupArchive', () {
    test('round-trips databases, preferences and app files', () {
      final encoded = NoorBackupArchive.encode(
        databases: {'noor.db': fakeSqlite(), 'hadith.db': fakeSqlite()},
        preferences: {
          'theme.mode': 'dark',
          'prayer.enabled': true,
          'prayer.offset': 3,
          'quran.last': <String>['2:255', '3:18'],
          'ramadan.quran.targetKhatams': 2,
          'ramadan.quran.completedJuz': 17,
          'ramadan.goal.20270208.quran': true,
          'ramadan.fast.status.20270208': 'completed',
          'ramadan.fast.note.20270208': 'Personal reflection',
        },
        nativePreferences: {
          'noor_wallpaper': {'content': '{"v":1}'},
          'noor_alarm': {'tone': 'content://system/alarm/1'},
        },
        files: {
          'noor_wallpaper/active.json': Uint8List.fromList([1, 2, 3]),
        },
        createdAt: DateTime.utc(2026, 11, 25),
      );

      final decoded = NoorBackupArchive.decode(encoded);
      expect(decoded.databases.keys, containsAll(['noor.db', 'hadith.db']));
      expect(decoded.preferences['theme.mode'], 'dark');
      expect(decoded.preferences['prayer.enabled'], isTrue);
      expect(decoded.preferences['prayer.offset'], 3);
      expect(decoded.preferences['quran.last'], ['2:255', '3:18']);
      expect(decoded.preferences['ramadan.quran.targetKhatams'], 2);
      expect(decoded.preferences['ramadan.quran.completedJuz'], 17);
      expect(decoded.preferences['ramadan.goal.20270208.quran'], isTrue);
      expect(decoded.preferences['ramadan.fast.status.20270208'], 'completed');
      expect(
        decoded.preferences['ramadan.fast.note.20270208'],
        'Personal reflection',
      );
      expect(decoded.nativePreferences['noor_wallpaper'], {
        'content': '{"v":1}',
      });
      expect(decoded.nativePreferences['noor_alarm'], {
        'tone': 'content://system/alarm/1',
      });
      expect(decoded.files['noor_wallpaper/active.json']!.toList(), [1, 2, 3]);
      expect(decoded.createdAt, DateTime.utc(2026, 11, 25));
    });

    test('rejects an archive without the main Noor database', () {
      expect(
        () => NoorBackupArchive.encode(
          databases: {'hadith.db': fakeSqlite()},
          preferences: const {},
          files: const {},
        ),
        throwsA(isA<NoorBackupException>()),
      );
    });

    test('rejects unsafe app file paths', () {
      expect(
        () => NoorBackupArchive.encode(
          databases: {'noor.db': fakeSqlite()},
          preferences: const {},
          files: {
            '../outside.txt': Uint8List.fromList([1]),
          },
        ),
        throwsA(isA<NoorBackupException>()),
      );
    });

    test('rejects a corrupted compressed archive', () {
      expect(
        () => NoorBackupArchive.decode(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<NoorBackupException>()),
      );
    });

    test('rejects unsupported backup identity', () {
      final bytes = NoorBackupArchive.encode(
        databases: {'noor.db': fakeSqlite()},
        preferences: const {},
        files: const {},
      );
      final document =
          jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
      document['appId'] = 'other.app';
      final changed = Uint8List.fromList(
        gzip.encode(utf8.encode(jsonEncode(document))),
      );
      expect(
        () => NoorBackupArchive.decode(changed),
        throwsA(isA<NoorBackupException>()),
      );
    });

    test('rejects data changed after the entry checksum was recorded', () {
      final bytes = NoorBackupArchive.encode(
        databases: {'noor.db': fakeSqlite()},
        preferences: const {},
        files: const {},
      );
      final document =
          jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
      final databases = document['databases'] as Map<String, dynamic>;
      final main = databases['noor.db'] as Map<String, dynamic>;
      final raw = base64Decode(main['data'] as String);
      raw[20] = raw[20] ^ 0x01;
      main['data'] = base64Encode(raw);
      final changed = Uint8List.fromList(
        gzip.encode(utf8.encode(jsonEncode(document))),
      );
      expect(
        () => NoorBackupArchive.decode(changed),
        throwsA(isA<NoorBackupException>()),
      );
    });
  });
}
