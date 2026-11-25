import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/quran/data/surah_meta_data.dart';
import 'quran_installer.dart';
import 'registry_reviews.dart';

const quranEncAssetDir = 'assets/content/quranenc/';
const quranEncManifestAsset = '${quranEncAssetDir}manifest.json';

class InvalidQuranEncFile implements Exception {
  const InvalidQuranEncFile(this.message);
  final String message;
  @override
  String toString() => 'Invalid QuranEnc file: $message';
}

class QuranEncRow {
  const QuranEncRow(this.surah, this.ayah, this.text, this.footnotes);
  final int surah;
  final int ayah;
  final String text;
  final String? footnotes;
}

class QuranEncPack {
  const QuranEncPack(this.meta, this.rows);
  final Map<String, dynamic> meta;
  final List<QuranEncRow> rows;
  String get id => meta['id'] as String;
  String get key => meta['key'] as String;
  String get sourceId => meta['source_id'] as String;
}

const _requiredMeta = [
  'id',
  'key',
  'source_id',
  'language',
  'direction',
  'title',
  'translator',
  'publisher',
  'version',
  'source_url',
  'terms_url',
];

/// Checks one bundled file: the transcript information is present, and the
/// text covers exactly the 6236 references of the Quran, each once.
QuranEncPack parseQuranEncPack(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    throw InvalidQuranEncFile('not JSON: ${e.message}');
  }
  if (decoded is! Map) throw const InvalidQuranEncFile('not an object');
  final metaRaw = decoded['meta'];
  final rowsRaw = decoded['rows'];
  if (metaRaw is! Map || rowsRaw is! List) {
    throw const InvalidQuranEncFile('meta or rows missing');
  }
  final meta = Map<String, dynamic>.from(metaRaw);
  for (final k in _requiredMeta) {
    final v = meta[k];
    if (v is! String || v.isEmpty) {
      throw InvalidQuranEncFile('meta is missing "$k"');
    }
  }
  if (!(meta['id'] as String).startsWith('quranenc.')) {
    throw InvalidQuranEncFile('unexpected id "${meta['id']}"');
  }
  if (meta['direction'] != 'rtl' && meta['direction'] != 'ltr') {
    throw InvalidQuranEncFile('unexpected direction "${meta['direction']}"');
  }

  final rows = <QuranEncRow>[];
  final seen = <int>{};
  for (final r in rowsRaw) {
    if (r is! List || r.length != 4) {
      throw const InvalidQuranEncFile(
        'a row is not [surah, ayah, text, notes]',
      );
    }
    final s = r[0];
    final a = r[1];
    final t = r[2];
    final f = r[3];
    if (s is! int || a is! int || t is! String || (f != null && f is! String)) {
      throw const InvalidQuranEncFile('a row has the wrong types');
    }
    if (s < 1 || s > surahMetaData.length) {
      throw InvalidQuranEncFile('surah $s is out of range');
    }
    if (a < 1 || a > surahMetaData[s - 1].ayahs) {
      throw InvalidQuranEncFile('ayah $s:$a does not exist');
    }
    if (!seen.add(s * 1000 + a)) {
      throw InvalidQuranEncFile('duplicate $s:$a');
    }
    if (t.trim().isEmpty) throw InvalidQuranEncFile('empty text at $s:$a');
    rows.add(QuranEncRow(s, a, t, f as String?));
  }
  final expected = surahMetaData.fold<int>(0, (n, s) => n + s.ayahs);
  if (rows.length != expected) {
    throw InvalidQuranEncFile(
      'expected $expected verses, found ${rows.length}',
    );
  }
  return QuranEncPack(meta, rows);
}

Future<void> _ensureRegistry(DatabaseExecutor db, QuranEncPack p) async {
  final m = p.meta;
  // INSERT OR IGNORE: a licence decision made later is never overwritten.
  await db.insert('content_source', {
    'id': p.sourceId,
    'name': 'QuranEnc translation: ${m['translator']} (${m['language']})',
    'owner': m['publisher'],
    'url': m['terms_url'],
    'category': 'translation',
    'notes':
        'Downloaded from QuranEnc.com. Text and footnotes are stored exactly '
        'as published. Version ${m['version']}.',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('content_licence', {
    'id': 'lic_${p.sourceId}',
    'source_id': p.sourceId,
    'attribution':
        'Translation: ${m['translator']} - ${m['title']}. '
        'Version ${m['version']}. '
        'Source: ${m['publisher']}, ${m['source_url']}',
    'verification_status': 'licence_pending',
    'notes': 'Awaiting review.',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  // Applies the recorded review only to a record that is still pending.
  await applyQuranEncReviews(db);
}

abstract final class QuranEncInstaller {
  /// Installs every pack listed in the bundled manifest. A pack that is
  /// already installed with the same checksum is skipped without reading its
  /// (large) data file. One bad or refused pack never blocks the other.
  static Future<List<String>> installBundled(
    Database db,
    AssetBundle bundle, {
    required bool allowUncleared,
  }) async {
    final failures = <String>[];
    final List<dynamic> packs;
    try {
      final manifest =
          jsonDecode(await bundle.loadString(quranEncManifestAsset)) as Map;
      packs = manifest['packs'] as List<dynamic>;
    } catch (e) {
      debugPrint('QuranEnc manifest unreadable: $e');
      return ['manifest: $e'];
    }
    for (final entry in packs) {
      final e = Map<String, dynamic>.from(entry as Map);
      try {
        await _installOne(db, bundle, e, allowUncleared: allowUncleared);
      } catch (err) {
        failures.add('${e['id']}: $err');
        debugPrint('QuranEnc install skipped (${e['id']}): $err');
      }
    }
    return failures;
  }

  static Future<void> _installOne(
    Database db,
    AssetBundle bundle,
    Map<String, dynamic> entry, {
    required bool allowUncleared,
  }) async {
    final id = entry['id'] as String;
    final wanted = entry['sha256'] as String;
    final existing = await db.query(
      'translation_pack',
      columns: ['checksum_sha256'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (existing.isNotEmpty && existing.first['checksum_sha256'] == wanted) {
      return;
    }

    final raw = await bundle.loadString('$quranEncAssetDir${entry['file']}');
    final hash = sha256.convert(utf8.encode(raw)).toString();
    if (hash != wanted) {
      throw const InvalidQuranEncFile('file does not match the manifest');
    }
    final pack = parseQuranEncPack(raw);
    if (pack.id != id) throw const InvalidQuranEncFile('id mismatch');
    final m = pack.meta;

    await db.transaction((txn) async {
      await _ensureRegistry(txn, pack);

      // Same rule as RegistryEntry.canBundle.
      final lic = await txn.query(
        'content_licence',
        where: 'source_id = ?',
        whereArgs: [pack.sourceId],
        limit: 1,
      );
      final l = lic.isEmpty ? null : lic.first;
      final cleared =
          l != null &&
          l['verification_status'] == 'verified' &&
          l['redistribution_allowed'] == 1 &&
          l['offline_storage_allowed'] == 1;
      if (!cleared && !allowUncleared) {
        throw LicenceNotCleared(pack.sourceId);
      }

      await txn.delete('translation_pack', where: 'id = ?', whereArgs: [id]);
      await txn.insert('translation_pack', {
        'id': id,
        'content_source_id': pack.sourceId,
        'language': m['language'],
        'direction': m['direction'],
        'title': m['title'],
        'translator': m['translator'],
        'publisher': m['publisher'],
        'edition': 'Version ${m['version']}',
        'source_reference': m['source_url'],
        'checksum_sha256': hash,
        'installed_on': DateTime.now().toUtc().toIso8601String().substring(
          0,
          10,
        ),
      });
      final batch = txn.batch();
      for (final r in pack.rows) {
        batch.insert('translation_text', {
          'pack_id': id,
          'surah': r.surah,
          'ayah': r.ayah,
          'text': r.text,
          'footnotes': (r.footnotes == null || r.footnotes!.isEmpty)
              ? null
              : r.footnotes,
        });
      }
      await batch.commit(noResult: true);
    });
  }
}
