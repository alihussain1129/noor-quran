import 'package:sqflite/sqflite.dart';

/// Adds the footnotes that QuranEnc translations ship with. Additive:
/// existing rows keep NULL. QuranEnc's terms forbid deleting any of the
/// content, so footnotes are stored exactly as given.
Future<void> migrationV9(Database db) async {
  await db.execute('ALTER TABLE translation_text ADD COLUMN footnotes TEXT');
}
