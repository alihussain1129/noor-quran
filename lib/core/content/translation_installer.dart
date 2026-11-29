import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/quran/data/surah_meta_data.dart';
import 'quran_installer.dart';

const translationAssetDir = 'assets/content/translations/';

const _pendingNote =
    'Translation text compiled by Tanzil. Its terms are separate from the '
    'Arabic text licence. Tanzil translations are reported to be for '
    'non-commercial use, needing permission from the translator or publisher '
    'otherwise (read on a third-party page, not confirmed on tanzil.net). '
    'Installed for personal testing only. Not cleared for release.';

class InvalidTranslationFile implements Exception {
  const InvalidTranslationFile(this.message);
  final String message;
  @override
  String toString() => 'Invalid translation file: $message';
}

const _rtlLanguages = {'ar', 'dv', 'fa', 'he', 'ps', 'sd', 'ug', 'ur'};

class TranslationHeader {
  const TranslationHeader({
    required this.id,
    required this.name,
    required this.translator,
    required this.language,
    this.lastUpdate,
    this.source,
  });

  final String id;
  final String name;
  final String translator;
  final String language;
  final String? lastUpdate;
  final String? source;

  String get languageCode => id.split('.').first;
  String get direction => _rtlLanguages.contains(languageCode) ? 'rtl' : 'ltr';
  String get sourceId => 'tanzil_trans_${id.replaceAll('.', '_')}';
}

/// Reads the "# Key: value" comment block at the top of a Tanzil translation.
TranslationHeader parseTranslationHeader(String raw) {
  final fields = <String, String>{};
  final pattern = RegExp(r'^#\s+([A-Za-z ]+):\s*(.+?)\s*$');
  for (final line in const LineSplitter().convert(raw)) {
    if (!line.startsWith('#')) {
      continue;
    }
    final m = pattern.firstMatch(line);
    if (m != null) {
      fields.putIfAbsent(m.group(1)!, () => m.group(2)!);
    }
  }

  String need(String key) {
    final v = fields[key];
    if (v == null || v.isEmpty) {
      throw InvalidTranslationFile('header is missing "$key"');
    }
    return v;
  }

  final id = need('ID');
  if (!RegExp(r'^[a-z]{2,3}\.[a-z0-9_]+$').hasMatch(id)) {
    throw InvalidTranslationFile('unexpected ID "$id"');
  }
  return TranslationHeader(
    id: id,
    name: need('Name'),
    translator: need('Translator'),
    language: need('Language'),
    lastUpdate: fields['Last Update'],
    source: fields['Source'],
  );
}

/// Exactly the 6236 references of the Quran, each once, none empty.
List<QuranAyahRow> parseTranslationRows(String raw) {
  final rows = parseTanzilText(raw);
  final seen = <int>{};
  for (final r in rows) {
    if (r.surah < 1 || r.surah > surahMetaData.length) {
      throw InvalidTranslationFile('surah ${r.surah} is out of range');
    }
    if (r.ayah < 1 || r.ayah > surahMetaData[r.surah - 1].ayahs) {
      throw InvalidTranslationFile('ayah ${r.surah}:${r.ayah} does not exist');
    }
    if (!seen.add(r.surah * 1000 + r.ayah)) {
      throw InvalidTranslationFile('duplicate ${r.surah}:${r.ayah}');
    }
    if (r.text.trim().isEmpty) {
      throw InvalidTranslationFile('empty text at ${r.surah}:${r.ayah}');
    }
  }
  return rows;
}

Future<void> _ensureRegistry(DatabaseExecutor db, TranslationHeader h) async {
  // INSERT OR IGNORE: a licence decision made later is never overwritten.
  await db.insert('content_source', {
    'id': h.sourceId,
    'name': 'Tanzil translation: ${h.translator} (${h.language})',
    'url': 'https://tanzil.net/trans/${h.id}',
    'category': 'translation',
    'notes': _pendingNote,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('content_licence', {
    'id': 'lic_${h.sourceId}',
    'source_id': h.sourceId,
    'attribution':
        'Translation: ${h.translator} (${h.id}). '
        'Source: ${h.source ?? 'Tanzil.net'}',
    'verification_status': 'licence_pending',
    'notes': _pendingNote,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
}

abstract final class TranslationInstaller {
  /// Installs one Tanzil-format translation. The text is stored exactly as
  /// given. Everything happens in one transaction: if the licence check
  /// refuses, or anything fails, nothing is written.
  static Future<void> install(
    Database db,
    String raw, {
    required bool allowUncleared,
  }) async {
    final header = parseTranslationHeader(raw);
    final hash = sha256.convert(utf8.encode(raw)).toString();

    final existing = await db.query(
      'translation_pack',
      columns: ['checksum_sha256'],
      where: 'id = ?',
      whereArgs: [header.id],
    );
    if (existing.isNotEmpty && existing.first['checksum_sha256'] == hash) {
      return;
    }

    // Avoid parsing and allocating 6236 row objects when this exact pack
    // is already installed.
    final rows = parseTranslationRows(raw);

    await db.transaction((txn) async {
      await _ensureRegistry(txn, header);

      // Same rule as RegistryEntry.canBundle.
      final lic = await txn.query(
        'content_licence',
        where: 'source_id = ?',
        whereArgs: [header.sourceId],
        limit: 1,
      );
      final l = lic.isEmpty ? null : lic.first;
      final cleared =
          l != null &&
          l['verification_status'] == 'verified' &&
          l['redistribution_allowed'] == 1 &&
          l['offline_storage_allowed'] == 1;
      if (!cleared && !allowUncleared) {
        throw LicenceNotCleared(header.sourceId);
      }

      // Replacing an updated file: remove this pack only (texts cascade).
      await txn.delete(
        'translation_pack',
        where: 'id = ?',
        whereArgs: [header.id],
      );
      await txn.insert('translation_pack', {
        'id': header.id,
        'content_source_id': header.sourceId,
        'language': header.languageCode,
        'direction': header.direction,
        'title': header.name,
        'translator': header.translator,
        'publisher': null,
        'edition': header.lastUpdate == null
            ? null
            : 'Last update: ${header.lastUpdate}',
        'source_reference': '${header.source ?? 'Tanzil.net'} - ${header.id}',
        'checksum_sha256': hash,
        'installed_on': DateTime.now().toUtc().toIso8601String().substring(
          0,
          10,
        ),
      });
      final batch = txn.batch();
      for (final r in rows) {
        batch.insert('translation_text', {
          'pack_id': header.id,
          'surah': r.surah,
          'ayah': r.ayah,
          'text': r.text,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  /// Installs every .txt in the translations asset folder. One bad or refused
  /// file never blocks the others. Returns a message per failure.
  static Future<List<String>> installBundled(
    Database db,
    AssetBundle bundle, {
    required bool allowUncleared,
  }) async {
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    final paths =
        manifest
            .listAssets()
            .where(
              (p) => p.startsWith(translationAssetDir) && p.endsWith('.txt'),
            )
            .toList()
          ..sort();
    final failures = <String>[];
    for (final path in paths) {
      try {
        await install(
          db,
          await bundle.loadString(path),
          allowUncleared: allowUncleared,
        );
      } catch (e) {
        failures.add('$path: $e');
        debugPrint('Translation install skipped ($path): $e');
      }
    }
    return failures;
  }
}
