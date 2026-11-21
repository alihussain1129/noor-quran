import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_registry_repository.dart';
import 'package:noor/core/content/quran_installer.dart';
import 'package:noor/core/content/translation_installer.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/data/translation_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All fixture text is fake on purpose: tests never contain invented
// religious content. Real files are checked structurally, below.
String _fixture({
  String id = 'ur.test',
  String language = 'Urdu',
  String Function(int surah, int ayah)? text,
}) {
  final b = StringBuffer()
    ..writeln('# ---------------')
    ..writeln('#  Quran Translation')
    ..writeln('#  Name: Test name')
    ..writeln('#  Translator: Test Translator')
    ..writeln('#  Language: $language')
    ..writeln('#  ID: $id')
    ..writeln('#  Last Update: January 1, 2000')
    ..writeln('#  Source: Tanzil.net')
    ..writeln('# ---------------');
  for (final s in surahMetaData) {
    for (var a = 1; a <= s.ayahs; a++) {
      b.writeln(
        '${s.number}|$a|${text?.call(s.number, a) ?? 'TEST-${s.number}-$a'}',
      );
    }
  }
  return b.toString();
}

List<String> _lines(String fixture) => fixture.trimRight().split('\n');

Future<Database> _fresh() =>
    AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

Future<int> _count(Database db, String table) async =>
    (await db.rawQuery('SELECT COUNT(*) AS c FROM $table')).first['c']! as int;

const _realFiles = [
  'assets/content/translations/ur.jalandhry.txt',
  'assets/content/translations/en.sahih.txt',
];
final _haveRealFiles = _realFiles.every((p) => File(p).existsSync());

void main() {
  sqfliteFfiInit();

  test('installs a valid pack and records it as not cleared', () async {
    final db = await _fresh();
    addTearDown(db.close);
    await TranslationInstaller.install(db, _fixture(), allowUncleared: true);

    final repo = TranslationRepository(db);
    final pack = (await repo.packs()).single;
    expect(pack.id, 'ur.test');
    expect(pack.language, 'ur');
    expect(pack.isRtl, isTrue);
    expect(pack.translator, 'Test Translator');
    expect(pack.edition, contains('January 1, 2000'));
    expect(pack.publisher, isNull);

    expect(await _count(db, 'translation_text'), 6236);
    final baqara = await repo.surahTexts('ur.test', 2);
    expect(baqara.length, 286);
    expect(baqara[255], 'TEST-2-255');

    final entry = (await ContentRegistryRepository(
      db,
    ).entries()).singleWhere((e) => e.source.id == pack.sourceId);
    expect(entry.licence?.status, VerificationStatus.licencePending);
    expect(entry.licence?.redistributionAllowed, isNull);
    expect(entry.canBundle, isFalse);
    expect(await _count(db, 'quran_ayah'), 0);
  });

  test(
    'refuses an uncleared pack when that is not allowed, writing nothing',
    () async {
      final db = await _fresh();
      addTearDown(db.close);
      await expectLater(
        TranslationInstaller.install(db, _fixture(), allowUncleared: false),
        throwsA(isA<LicenceNotCleared>()),
      );
      expect(await _count(db, 'translation_pack'), 0);
      expect(await _count(db, 'translation_text'), 0);
      expect(await _count(db, 'content_source'), 0);
      expect(await _count(db, 'content_licence'), 0);
    },
  );

  test(
    'a verified licence in the registry lets a release install proceed',
    () async {
      final db = await _fresh();
      addTearDown(db.close);
      await db.insert('content_source', {
        'id': 'tanzil_trans_ur_test',
        'name': 'Reviewed test source',
        'category': 'translation',
      });
      await db.insert('content_licence', {
        'id': 'lic_tanzil_trans_ur_test',
        'source_id': 'tanzil_trans_ur_test',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
        'verification_status': 'verified',
      });
      await TranslationInstaller.install(db, _fixture(), allowUncleared: false);
      expect(await _count(db, 'translation_text'), 6236);
      final status = (await db.query('content_licence')).single;
      expect(status['verification_status'], 'verified');
    },
  );

  group('malformed files are rejected and write nothing', () {
    final cases = <String, String Function()>{
      'missing ID': () => _fixture().replaceAll('#  ID: ur.test\n', ''),
      'bad ID format': () => _fixture(id: 'UR.Test'),
      'too few lines': () {
        final l = _lines(_fixture())..removeLast();
        return l.join('\n');
      },
      'duplicate reference': () {
        final l = _lines(_fixture());
        l[l.length - 1] = l.firstWhere((x) => x.startsWith('1|1|'));
        return l.join('\n');
      },
      'ayah that does not exist': () =>
          _fixture().replaceFirst('1|7|TEST-1-7', '1|8|TEST-1-8'),
      'empty text': () => _fixture().replaceFirst('2|255|TEST-2-255', '2|255|'),
    };
    cases.forEach((name, build) {
      test(name, () async {
        final db = await _fresh();
        addTearDown(db.close);
        await expectLater(
          TranslationInstaller.install(db, build(), allowUncleared: true),
          throwsA(
            anyOf(isA<InvalidTranslationFile>(), isA<InvalidQuranFile>()),
          ),
        );
        expect(await _count(db, 'translation_pack'), 0);
        expect(await _count(db, 'translation_text'), 0);
      });
    });
  });

  test(
    'same file twice is a no-op; a changed file replaces the pack',
    () async {
      final db = await _fresh();
      addTearDown(db.close);
      final repo = TranslationRepository(db);

      await TranslationInstaller.install(db, _fixture(), allowUncleared: true);
      await TranslationInstaller.install(db, _fixture(), allowUncleared: true);
      expect(await _count(db, 'translation_text'), 6236);

      await TranslationInstaller.install(
        db,
        _fixture(text: (s, a) => 'CHANGED-$s-$a'),
        allowUncleared: true,
      );
      expect(await _count(db, 'translation_pack'), 1);
      expect(await _count(db, 'translation_text'), 6236);
      expect((await repo.surahTexts('ur.test', 2))[255], 'CHANGED-2-255');
    },
  );

  test('two translations stay separate and keep their own direction', () async {
    final db = await _fresh();
    addTearDown(db.close);
    await TranslationInstaller.install(
      db,
      _fixture(text: (s, a) => 'UR-$s-$a'),
      allowUncleared: true,
    );
    await TranslationInstaller.install(
      db,
      _fixture(id: 'en.test', language: 'English', text: (s, a) => 'EN-$s-$a'),
      allowUncleared: true,
    );
    final repo = TranslationRepository(db);
    final packs = await repo.packs();
    expect(packs.map((p) => p.id), ['en.test', 'ur.test']);
    expect(packs.firstWhere((p) => p.id == 'en.test').isRtl, isFalse);
    expect(packs.firstWhere((p) => p.id == 'ur.test').isRtl, isTrue);
    expect((await repo.surahTexts('ur.test', 112))[1], 'UR-112-1');
    expect((await repo.surahTexts('en.test', 112))[1], 'EN-112-1');
    expect(await _count(db, 'translation_text'), 12472);
  });

  test('text is stored exactly, including extra pipe characters', () async {
    final db = await _fresh();
    addTearDown(db.close);
    await TranslationInstaller.install(
      db,
      _fixture(text: (s, a) => s == 1 && a == 1 ? 'A | B' : 'T-$s-$a'),
      allowUncleared: true,
    );
    expect(
      (await TranslationRepository(db).surahTexts('ur.test', 1))[1],
      'A | B',
    );
  });

  test('direction follows the language code', () {
    expect(parseTranslationHeader(_fixture()).direction, 'rtl');
    expect(
      parseTranslationHeader(_fixture(id: 'en.test', language: 'English'))
          .direction,
      'ltr',
    );
    expect(parseTranslationHeader(_fixture(id: 'ar.test')).direction, 'rtl');
  });

  test('the real downloaded files are structurally sound', () async {
    final arabicScript = RegExp(r'[\u0600-\u06FF]');
    final latin = RegExp(r'[A-Za-z]');
    final db = await _fresh();
    addTearDown(db.close);
    for (final path in _realFiles) {
      final raw = File(path).readAsStringSync();
      final header = parseTranslationHeader(raw);
      final rows = parseTranslationRows(raw);
      expect(rows.length, 6236, reason: path);
      if (header.languageCode == 'ur') {
        expect(header.direction, 'rtl');
        expect(rows.every((r) => arabicScript.hasMatch(r.text)), isTrue);
      } else {
        expect(header.direction, 'ltr');
        expect(rows.every((r) => latin.hasMatch(r.text)), isTrue);
      }
      await TranslationInstaller.install(db, raw, allowUncleared: true);
    }
    expect(await _count(db, 'translation_text'), 12472);
  }, skip: _haveRealFiles ? false : 'Pack files are not on this machine');
}
