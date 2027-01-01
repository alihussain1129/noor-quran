import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_registry_repository.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/content/registry_reviews.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<Database> open() =>
      AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  test('offline summary counts only locally installed content', () async {
    final db = await open();
    await seedContentRegistry(db);
    await db.insert('quran_ayah', {
      'surah': 1,
      'ayah': 1,
      'text': 'بِسْمِ اللَّهِ',
      'source_id': 'tanzil',
    });
    await db.insert('content_version', {
      'id': 'installed-test-pack',
      'source_id': 'tanzil',
      'resource_kind': 'translation',
      'installed': 1,
    });
    final audioDirectory = await Directory.systemTemp.createTemp(
      'noor-offline-audio-test-',
    );
    final existingAudio = File('${audioDirectory.path}/001.mp3');
    await existingAudio.writeAsBytes([1, 2, 3], flush: true);
    await db.insert('quran_audio_download', {
      'reciter_id': 'test-reciter',
      'surah': 1,
      'reciter_name': 'Test Reciter',
      'status': 'downloaded',
      'local_path': existingAudio.path,
      'created_at': '2026-12-28T00:00:00.000Z',
      'updated_at': '2026-12-28T00:00:00.000Z',
    });
    await db.insert('quran_audio_download', {
      'reciter_id': 'test-reciter',
      'surah': 3,
      'reciter_name': 'Test Reciter',
      'status': 'downloaded',
      'local_path': '${audioDirectory.path}/missing.mp3',
      'created_at': '2026-12-28T00:00:00.000Z',
      'updated_at': '2026-12-28T00:00:00.000Z',
    });
    await db.insert('quran_audio_download', {
      'reciter_id': 'test-reciter',
      'surah': 2,
      'reciter_name': 'Test Reciter',
      'status': 'downloading',
      'local_path': '/local/audio/002.mp3.part',
      'created_at': '2026-12-28T00:00:00.000Z',
      'updated_at': '2026-12-28T00:00:00.000Z',
    });

    final summary = await ContentRegistryRepository(db).offlineSummary();
    expect(summary.quranAyahCount, 1);
    expect(summary.downloadedAudioCount, 1);
    expect(summary.installedPackCount, 1);
    await db.close();
    await audioDirectory.delete(recursive: true);
  });

  test(
    'seed records all declared sources without assuming permission',
    () async {
      final db = await open();
      await seedContentRegistry(db);
      final entries = await ContentRegistryRepository(db).entries();

      expect(
        entries.map((e) => e.source.id),
        containsAll([
          'tanzil',
          'quran_foundation',
          'sunnah_com',
          'mp3quran_audio',
          'mp3quran_word_timings',
          'luhaidan_taraweeh_podcast',
          'luhaidan_word_timings',
        ]),
      );
      expect(entries.length, 7);
      for (final e in entries) {
        expect(e.licence?.status, VerificationStatus.licencePending);
        expect(e.licence?.redistributionAllowed, isNull);
        expect(e.canBundle, isFalse);
      }
      await db.close();
    },
  );

  test('MP3Quran offline permission stays pending without owner approval', () async {
    final db = await open();
    await seedContentRegistry(db);
    await applyRegistryReviews(db);
    final audio = (await ContentRegistryRepository(db).entries())
        .firstWhere((e) => e.source.id == 'mp3quran_audio');
    expect(audio.licence?.status, VerificationStatus.licencePending);
    expect(audio.licence?.offlineStorageAllowed, isNot(true));
    expect(audio.licence?.redistributionAllowed, isNot(true));
    expect(audio.canBundle, isFalse);
    expect(audio.licence?.notes, 'Not yet reviewed.');
    expect(audio.source.notes, contains('pending explicit owner review'));
    await db.close();
  });

  test('legacy automatic MP3Quran approval is revoked on startup', () async {
    final db = await open();
    await seedContentRegistry(db);
    await db.update(
      'content_licence',
      {
        'licence_name': 'MP3Quran.net published permission',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
        'verification_status': 'verified',
        'verified_on': '2026-12-28',
        'notes': 'Reviewed against MP3Quran.net published copyright statement at https://www.mp3quran.net/eng/privacy/ and its contact page.',
      },
      where: 'id = ?',
      whereArgs: ['lic_mp3quran_audio'],
    );
    await db.update(
      'content_source',
      {
        'notes': 'MP3Quran.net expressly permits visitors and developers to copy site material or use site URLs.',
      },
      where: 'id = ?',
      whereArgs: ['mp3quran_audio'],
    );

    await applyRegistryReviews(db);
    final audio = (await ContentRegistryRepository(db).entries())
        .firstWhere((e) => e.source.id == 'mp3quran_audio');
    expect(audio.licence?.status, VerificationStatus.licencePending);
    expect(audio.licence?.offlineStorageAllowed, isNot(true));
    expect(audio.licence?.redistributionAllowed, isNot(true));
    expect(audio.canBundle, isFalse);
    expect(audio.licence?.notes, contains('not been approved'));
    expect(audio.source.notes, isNot(contains('expressly permits')));
    await db.close();
  });

  test('word timing metadata is verified under CC0 separately from audio', () async {
    final db = await open();
    await seedContentRegistry(db);
    await applyRegistryReviews(db);
    final timing = (await ContentRegistryRepository(db).entries())
        .firstWhere((e) => e.source.id == 'luhaidan_word_timings');
    expect(timing.licence?.status, VerificationStatus.verified);
    expect(timing.licence?.licenceName, 'Creative Commons CC0 1.0 Universal');
    expect(timing.licence?.offlineStorageAllowed, isTrue);
    expect(timing.licence?.redistributionAllowed, isTrue);
    expect(timing.licence?.notes, contains('machine-aligned'));
    await db.close();
  });

  test('MP3Quran API timings allow owner-approved personal offline cache only', () async {
    final db = await open();
    await seedContentRegistry(db);
    await applyRegistryReviews(db);
    final timing = (await ContentRegistryRepository(db).entries())
        .firstWhere((e) => e.source.id == 'mp3quran_word_timings');
    expect(timing.licence?.status, VerificationStatus.licencePending);
    expect(timing.licence?.offlineStorageAllowed, isTrue);
    expect(timing.licence?.redistributionAllowed, isNot(true));
    expect(timing.licence?.notes, contains('Owner-approved personal local cache'));
    expect(timing.licence?.updatePolicy, contains('not a licence grant'));
    expect(timing.canBundle, isFalse);
    await db.close();
  });

  test('Taraweeh podcast offline storage stays pending owner review', () async {
    final db = await open();
    await seedContentRegistry(db);
    await applyRegistryReviews(db);
    final source = (await ContentRegistryRepository(db).entries())
        .firstWhere((e) => e.source.id == 'luhaidan_taraweeh_podcast');
    expect(source.licence?.status, VerificationStatus.licencePending);
    expect(source.licence?.offlineStorageAllowed, isNot(true));
    expect(source.canBundle, isFalse);
    await db.close();
  });

  test('seeding twice does not duplicate rows', () async {
    final db = await open();
    await seedContentRegistry(db);
    await seedContentRegistry(db);
    expect((await ContentRegistryRepository(db).entries()).length, 7);
    await db.close();
  });

  test('reseeding never overwrites a reviewed licence status', () async {
    final db = await open();
    await seedContentRegistry(db);
    await db.update(
      'content_licence',
      {'verification_status': 'verified'},
      where: 'id = ?',
      whereArgs: ['lic_tanzil'],
    );
    await seedContentRegistry(db);

    final tanzil = (await ContentRegistryRepository(
      db,
    ).entries()).firstWhere((e) => e.source.id == 'tanzil');
    expect(tanzil.licence?.status, VerificationStatus.verified);
    await db.close();
  });

  test('canBundle needs verified status and both permissions true', () {
    const source = ContentSource(id: 's', name: 'S', category: 'quran_text');
    RegistryEntry entry(
      VerificationStatus st,
      bool? redistribute,
      bool? offline,
    ) => RegistryEntry(
      source: source,
      licence: ContentLicence(
        id: 'l',
        sourceId: 's',
        status: st,
        redistributionAllowed: redistribute,
        offlineStorageAllowed: offline,
      ),
    );

    expect(entry(VerificationStatus.verified, true, true).canBundle, isTrue);
    expect(entry(VerificationStatus.verified, true, null).canBundle, isFalse);
    expect(entry(VerificationStatus.verified, false, true).canBundle, isFalse);
    expect(
      entry(VerificationStatus.licencePending, true, true).canBundle,
      isFalse,
    );
    expect(const RegistryEntry(source: source).canBundle, isFalse);
  });
}
