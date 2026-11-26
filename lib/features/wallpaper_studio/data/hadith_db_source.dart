import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../hadith/data/hadith_providers.dart' show hadithDbFileName;
import '../../hadith/data/hadith_store.dart';
import 'hadith_library.dart';

/// The source's own reference only: collection and number, plus the book and
/// number inside it when the source gave both. Nothing is invented.
String hadithReferenceFor(String collection, HadithRow r) {
  final b = StringBuffer('$collection ${r.id}');
  if (r.bookSource == 'reference' && r.book != null && r.hno != null) {
    b.write(' (Book ${r.book}, no. ${r.hno})');
  }
  return b.toString();
}

/// A library from [store], or null unless the database is verified, licensed
/// and not a fixture. Test fixtures and unverified candidates give null.
Future<HadithLibrary?> libraryFromStore(HadithStore store) async {
  if (!store.isProductionEligible) return null;
  final rows = await store.eligibleRows();
  if (rows.isEmpty) return null;
  final collection = store.collection;
  return HadithLibrary.fromItems(
    [
      for (final r in rows)
        HadithItem(
          id: r.id,
          reference: hadithReferenceFor(collection, r),
          book: r.book,
          ar: HadithText(text: r.ar, grade: '', attribution: ''),
        ),
    ],
    termsChecked: true,
    source: store.meta['sourceRepo'] ?? collection,
  );
}

/// Opens databases/hadith.db and returns an eligible library, else null.
/// Never throws.
Future<HadithLibrary?> loadProductionHadithFromDb({HadithStore? store}) async {
  HadithStore? opened;
  try {
    var s = store;
    if (s == null) {
      final path = p.join(await getDatabasesPath(), hadithDbFileName);
      // Own connection, so closing it cannot close the Hadith tab's database.
      s = opened = await HadithStore.open(path, singleInstance: false);
    }
    if (s == null) return null;
    return await libraryFromStore(s);
  } catch (_) {
    return null;
  } finally {
    await opened?.close();
  }
}
