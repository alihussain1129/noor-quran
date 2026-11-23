import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_registry_repository.dart';
import 'package:noor/core/content/quran_installer.dart';
import 'package:noor/core/content/registry_reviews.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/content/tanzil_constants.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/presentation/quran_ayah_presentation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Ayah count per surah in the Hafs (6,236-verse) numbering, index 0 = surah 1.
/// Written independently of the Tanzil file so the file can be checked
/// against it. If one surah fails, check that surah against a second source.
// dart format off
const surahAyahCounts = <int>[
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109,
  123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45,
  60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44,
  28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20,
  15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
  5, 4, 5, 6,
];
// dart format on

void main() {
  sqfliteFfiInit();

  final raw = File(tanzilAssetPath).readAsStringSync();
  final rows = parseTanzilText(raw);

  test('reference table is self-consistent: 114 surahs, 6,236 ayat', () {
    expect(surahAyahCounts, hasLength(114));
    expect(surahAyahCounts.fold<int>(0, (a, b) => a + b), 6236);
  });

  test('bundled file matches the reviewed checksum', () {
    expect(sha256.convert(utf8.encode(raw)).toString(), tanzilUthmaniSha256);
  });

  test('every surah has exactly the expected number of ayat', () {
    final counts = <int, int>{};
    for (final r in rows) {
      counts[r.surah] = (counts[r.surah] ?? 0) + 1;
    }
    expect(counts.keys.length, 114);
    for (var s = 1; s <= 114; s++) {
      expect(counts[s], surahAyahCounts[s - 1], reason: 'surah $s');
    }
  });

  test('ordering is strict: no gaps, duplicates or reordering', () {
    expect(rows, hasLength(6236));
    expect(rows.first.surah, 1);
    expect(rows.first.ayah, 1);
    for (var i = 1; i < rows.length; i++) {
      final p = rows[i - 1];
      final r = rows[i];
      final ok = r.surah == p.surah
          ? r.ayah == p.ayah + 1
          : (r.surah == p.surah + 1 && r.ayah == 1);
      expect(
        ok,
        isTrue,
        reason: 'bad order: ${p.surah}:${p.ayah} -> ${r.surah}:${r.ayah}',
      );
    }
  });

  test('no ayah has empty text', () {
    expect(rows.where((r) => r.text.trim().isEmpty), isEmpty);
  });

  test('surah opening Bismillah is split without losing its exact marks', () {
    final firstAyahBySurah = <int, QuranAyahRow>{
      for (final row in rows.where((r) => r.ayah == 1)) row.surah: row,
    };
    final standard = firstAyahBySurah[1]!.text;

    expect(
      tanzilOpeningBismillah(
        surah: 1,
        firstAyahText: standard,
        standardBismillah: standard,
      ),
      isNull,
    );
    expect(
      tanzilOpeningBismillah(
        surah: 9,
        firstAyahText: firstAyahBySurah[9]!.text,
        standardBismillah: standard,
      ),
      isNull,
    );

    for (var surah = 2; surah <= 114; surah++) {
      if (surah == 9) continue;
      final first = firstAyahBySurah[surah]!;
      final prefix = tanzilOpeningBismillah(
        surah: surah,
        firstAyahText: first.text,
        standardBismillah: standard,
      );
      expect(prefix, isNotNull, reason: 'surah $surah');
      final exactPrefix = prefix!;
      final body = tanzilAyahBodyForDisplay(first.text, exactPrefix);
      expect(body, isNot(startsWith(exactPrefix)), reason: 'surah $surah');
      expect(
        '$exactPrefix $body',
        first.text,
        reason: 'surah $surah round-trip',
      );
      if (surah == 95 || surah == 97) {
        expect(
          exactPrefix,
          tanzilIdghamBismillah,
          reason: 'surah $surah idgham',
        );
      } else {
        expect(
          exactPrefix,
          standard,
          reason: 'surah $surah standard Bismillah',
        );
      }
    }
  });

  test(
    'Tanzil licence is recorded as verified and cleared for bundling',
    () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      await seedContentRegistry(db);
      await applyRegistryReviews(db);
      final tanzil = (await ContentRegistryRepository(
        db,
      ).entries()).firstWhere((e) => e.source.id == tanzilSourceId);
      expect(tanzil.licence?.status, VerificationStatus.verified);
      expect(tanzil.canBundle, isTrue);
      expect(tanzil.source.notes, contains('Arabic Quran text only'));
      expect(
        tanzil.licence?.updatePolicy,
        contains('does not cover translations'),
      );
      expect(
        tanzil.licence?.notes,
        contains('does not cover any translations'),
      );
    },
  );

  test('legacy verified Tanzil record gets scope clarification only', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    await seedContentRegistry(db);
    await applyRegistryReviews(db);

    // Recreate the wording stored by the earlier version of the app.
    // Keep the record verified and its permissions enabled.
    await db.update(
      'content_source',
      {
        'notes':
            'Spec: recommended Arabic text source. Confirm exact licence '
            'terms and required attribution before bundling.',
      },
      where: 'id = ?',
      whereArgs: ['tanzil'],
    );
    await db.update(
      'content_licence',
      {
        'update_policy':
            'Text must stay verbatim. Credit the Tanzil Project, link to '
            'tanzil.net, keep the copyright notice.',
        'notes':
            'Reviewed by the project owner from the terms inside the '
            'downloaded file (sha256 bf4f57b9...12c8) and tanzil.net.',
      },
      where: 'id = ?',
      whereArgs: ['lic_tanzil'],
    );

    await applyRegistryReviews(db);

    final tanzil = (await ContentRegistryRepository(
      db,
    ).entries()).firstWhere((e) => e.source.id == tanzilSourceId);

    expect(tanzil.licence?.status, VerificationStatus.verified);
    expect(tanzil.licence?.redistributionAllowed, isTrue);
    expect(tanzil.licence?.offlineStorageAllowed, isTrue);
    expect(tanzil.canBundle, isTrue);
    expect(tanzil.source.notes, contains('Arabic Quran text only'));
    expect(
      tanzil.licence?.updatePolicy,
      contains('does not cover translations'),
    );
    expect(tanzil.licence?.notes, contains('does not cover any translations'));
  });
}
