import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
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
  sqfliteFfiInit();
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
