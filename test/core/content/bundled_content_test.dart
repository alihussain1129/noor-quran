import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:noor/core/content/bundled_content.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Review payloads are fixtures; passing these tests does not clear any
// real provider's permissions.
String _review({Map<String, Object?> extra = const {}}) => jsonEncode({
  'format': 'noor-owner-review',
  'v': 1,
  'category': 'tafseer',
  'sourceId': 'test_src',
  'sourceName': 'Test source',
  'licenceName': 'Test licence',
  'licenceUrl': 'https://example.org/terms',
  'attribution': 'Test attribution',
  'updatePolicy': 'Preserve the text and required attribution.',
  'ownerPersonallyReviewed': true,
  'acceptTerms': true,
  'redistributionAllowed': true,
  'offlineStorageAllowed': true,
  'verifiedOn': '2026-11-26',
  ...extra,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Database db;

  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  Future<String?> status() async {
    final r = await db.query(
      'content_licence',
      columns: ['verification_status'],
      where: 'source_id = ?',
      whereArgs: ['test_src'],
    );
    return r.isEmpty ? null : r.first['verification_status'] as String?;
  }

  test('a complete owner review verifies a tafseer source', () async {
    expect(await applyOwnerReviewJson(db, _review()), isTrue);
    expect(await status(), 'verified');
  });

  test('a review that does not allow redistribution clears nothing', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'redistributionAllowed': false}),
      ),
      isFalse,
    );
    expect(await status(), isNull);
  });

  test('a review without personal owner attestation is rejected', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'ownerPersonallyReviewed': false}),
      ),
      isFalse,
    );
    expect(await status(), isNull);
  });

  test('placeholder licence wording is rejected', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'licenceName': 'YOUR OWN WORDS FROM THE TERMS'}),
      ),
      isFalse,
    );
    expect(await status(), isNull);
  });

  test('unknown offline-storage permission is rejected', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'offlineStorageAllowed': false}),
      ),
      isFalse,
    );
    expect(await status(), isNull);
  });

  test('a review cannot clear a source of another category', () async {
    await db.insert('content_source', {
      'id': 'test_src',
      'name': 'x',
      'category': 'quran_text',
    });
    expect(await applyOwnerReviewJson(db, _review()), isFalse);
    expect(await status(), isNull);
  });

  test('a complete translation review verifies a translation source', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'category': 'translation'}),
      ),
      isTrue,
    );
    expect(await status(), 'verified');
  });

  test('the bundled MP3Quran terms review enables personal offline recitation', () async {
    final raw = await rootBundle.loadString(
      'assets/content/reviews/mp3quran_audio.json',
    );
    expect(await applyOwnerReviewJson(db, raw), isTrue);
    final rows = await db.query(
      'content_licence',
      where: 'source_id = ?',
      whereArgs: ['mp3quran_audio'],
    );
    expect(rows.single['verification_status'], 'verified');
    expect(rows.single['offline_storage_allowed'], 1);
    expect(rows.single['redistribution_allowed'], 1);
    expect(rows.single['licence_url'], 'https://www.mp3quran.org/eng/privacy');
  });

  test('a complete owner review can clear a Quran audio source', () async {
    expect(
      await applyOwnerReviewJson(
        db,
        _review(
          extra: {
            'category': 'quran_audio',
            'sourceId': 'mp3quran_audio',
            'sourceName': 'MP3Quran.net',
            'licenceName': 'MP3Quran.net copyright permission statement',
            'licenceUrl': 'https://www.mp3quran.net/tr/privacy/',
            'attribution': 'Audio hosted by MP3Quran.net; reciter Muhammad Al-Luhaidan.',
            'updatePolicy': 'Use the provider audio URL and store only user-requested offline copies.',
          },
        ),
      ),
      isTrue,
    );
    final rows = await db.query(
      'content_licence',
      where: 'source_id = ?',
      whereArgs: ['mp3quran_audio'],
    );
    expect(rows.single['verification_status'], 'verified');
    expect(rows.single['offline_storage_allowed'], 1);
  });

  test('a translation review cannot clear a tafseer source', () async {
    await db.insert('content_source', {
      'id': 'test_src',
      'name': 'x',
      'category': 'tafseer',
    });
    expect(
      await applyOwnerReviewJson(
        db,
        _review(extra: {'category': 'translation'}),
      ),
      isFalse,
    );
  });

  test('placeholder values such as "..." are rejected', () async {
    for (final extra in [
      {'licenceName': '...'},
      {'attribution': '...'},
      {'updatePolicy': '...'},
      {'licenceUrl': 'https://...'},
    ]) {
      expect(await applyOwnerReviewJson(db, _review(extra: extra)), isFalse);
    }
    expect(await status(), isNull);
  });

  test('garbage review text is ignored', () async {
    expect(await applyOwnerReviewJson(db, 'not json'), isFalse);
  });

  test('a pack without a review is skipped, not installed', () async {
    final results = await installTafseerFromStrings(db, {
      'p.json': '{"format":"noor-tafseer-blocks-pack"}',
    }, allowUncleared: false);
    expect(results.single.ok, isFalse);
  });
}
