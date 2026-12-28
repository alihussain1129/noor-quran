import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:noor/core/content/bundled_duas.dart';
import 'package:noor/core/content/content_registry_repository.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/duas/data/duas_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _pack({required String id, required String sourceId, required String title, required String category}) => jsonEncode({
  'format': 'noor-duas-pack', 'v': 1, 'id': id, 'title': title,
  'sourceId': sourceId, 'sourceName': 'Test source',
  'entries': [{'id': 'one', 'category': category, 'arabic': 'TEST ARABIC'}],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test('the real bundled dua library contains Arabic, Urdu, English and exact references', () async {
    final quran = jsonDecode(
      await rootBundle.loadString(bundledQuranicDuasAsset),
    ) as Map<String, dynamic>;
    final hadith = jsonDecode(
      await rootBundle.loadString(bundledHadithDuasAsset),
    ) as Map<String, dynamic>;
    final quranEntries = quran['entries'] as List<dynamic>;
    final hadithEntries = hadith['entries'] as List<dynamic>;
    expect(quranEntries.length, greaterThanOrEqualTo(25));
    expect(hadithEntries.length, greaterThanOrEqualTo(16));
    for (final entry in [...quranEntries, ...hadithEntries]) {
      final item = entry as Map<String, dynamic>;
      expect((item['arabic'] as String).trim(), isNotEmpty);
      final translations = item['translations'] as Map<String, dynamic>;
      expect((translations['ur'] as String?)?.trim(), isNotEmpty);
      expect((translations['en'] as String?)?.trim(), isNotEmpty);
      expect((item['reference'] as String?)?.trim(), isNotEmpty);
    }
  });

  test('bundled duas are searchable offline in Arabic and translations', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    await installBundledDuas(db, loadAsset: rootBundle.loadString);
    final repository = DuasRepository(db);
    expect(await repository.count(), 41);
    expect(await repository.search('forgive'), isNotEmpty);
    expect(await repository.search('رَبَّنَا'), isNotEmpty);
    expect(await repository.search('معاف'), isNotEmpty);
    expect(await repository.search('Sahih Muslim'), isNotEmpty);
    await db.close();
  });

  test('bundled Quran and Hadith duas install automatically and remain pending', () async {
    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final assets = {
      bundledQuranicDuasAsset: _pack(id: 'noor_quranic_duas', sourceId: 'noor_quran_dua_sources', title: 'Quranic Supplications', category: 'Quran'),
      bundledHadithDuasAsset: _pack(id: 'noor_prophetic_duas', sourceId: 'noor_hadith_dua_sources', title: 'Prophetic Supplications', category: 'Hadith'),
    };
    final first = await installBundledDuas(db, loadAsset: (asset) async => assets[asset]!);
    expect(first.every((result) => result.ok), isTrue);
    expect(await DuasRepository(db).count(), 2);
    expect((await DuasRepository(db).packs()).length, 2);
    final registry = await ContentRegistryRepository(db).entries();
    expect(registry.where((e) => e.source.category == 'duas').every((e) => e.licence?.status.dbValue == 'licence_pending'), isTrue);
    final second = await installBundledDuas(db, loadAsset: (asset) async => assets[asset]!);
    expect(second.every((result) => result.ok), isTrue);
    expect(await DuasRepository(db).count(), 2);
    await db.close();
  });
}
