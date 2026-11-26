import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import 'quran_installer.dart' show LicenceNotCleared;
import 'tafseer_blocks_installer.dart';
import 'tafseer_pack_installer.dart'
    show TafseerInstallResult, TafseerSourceMismatch;

/// Folders inside the APK. Pack files go in the first, the owner's written
/// licence reviews in the second. Both may be empty.
const bundledTafseerDir = 'assets/content/tafseer/';
const bundledReviewsDir = 'assets/content/reviews/';

/// Records the project owner's licence review for a tafseer source.
///
/// A review is a separate file written by the owner with
/// `tools/record_owner_review.py`, never part of a pack, so a pack cannot
/// clear itself. It only clears a source that is still pending, only for the
/// `tafseer` category, and only when both redistribution and offline storage
/// are marked allowed. Anything else is ignored.
Future<bool> applyOwnerReviewJson(Database db, String raw) async {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return false;
  }
  if (decoded is! Map || decoded['format'] != 'noor-owner-review') {
    return false;
  }
  final Map<dynamic, dynamic> review = decoded;
  String? text(String key) {
    final v = review[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  final sourceId = text('sourceId');
  final licenceName = text('licenceName');
  final attribution = text('attribution');
  final verifiedOn = text('verifiedOn');
  if (sourceId == null ||
      licenceName == null ||
      attribution == null ||
      verifiedOn == null ||
      review['redistributionAllowed'] != true ||
      review['offlineStorageAllowed'] != true) {
    return false;
  }
  if (review['category'] != 'tafseer') return false;

  return db.transaction((txn) async {
    final src = await txn.query(
      'content_source',
      columns: ['category'],
      where: 'id = ?',
      whereArgs: [sourceId],
      limit: 1,
    );
    if (src.isNotEmpty && src.first['category'] != 'tafseer') return false;
    if (src.isEmpty) {
      await txn.insert('content_source', {
        'id': sourceId,
        'name': text('sourceName') ?? sourceId,
        'url': text('licenceUrl'),
        'category': 'tafseer',
        'notes': 'Added from the owner licence review bundled with the app.',
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    final lic = await txn.query(
      'content_licence',
      columns: ['id'],
      where: 'source_id = ?',
      whereArgs: [sourceId],
      limit: 1,
    );
    if (lic.isEmpty) {
      await txn.insert('content_licence', {
        'id': 'lic_$sourceId',
        'source_id': sourceId,
        'verification_status': 'licence_pending',
      });
    }
    final changed = await txn.update(
      'content_licence',
      {
        'licence_name': licenceName,
        'licence_url': text('licenceUrl'),
        'attribution': attribution,
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
        'update_policy': text('updatePolicy'),
        'verification_status': 'verified',
        'verified_on': verifiedOn,
        'notes': text('note') ?? 'Reviewed by the project owner.',
      },
      where: 'source_id = ? AND verification_status = ?',
      whereArgs: [sourceId, 'licence_pending'],
    );
    return changed > 0;
  });
}

/// Installs tafseer packs given as (file name -> text). One bad or refused
/// file never blocks the others. Packs already installed are left alone.
Future<List<TafseerInstallResult>> installTafseerFromStrings(
  Database db,
  Map<String, String> files, {
  required bool allowUncleared,
}) async {
  final names = files.keys.toList()..sort();
  final out = <TafseerInstallResult>[];
  for (final name in names) {
    try {
      final changed = await TafseerBlocksInstaller.install(
        db,
        files[name]!,
        allowUncleared: allowUncleared,
      );
      out.add(
        TafseerInstallResult(
          name,
          true,
          changed ? 'Installed.' : 'Already installed.',
        ),
      );
    } on LicenceNotCleared catch (e) {
      out.add(
        TafseerInstallResult(
          name,
          false,
          'Skipped: no owner licence review for "${e.sourceId}".',
        ),
      );
    } on TafseerSourceMismatch catch (e) {
      out.add(TafseerInstallResult(name, false, 'Skipped: $e'));
    } on FormatException catch (e) {
      out.add(TafseerInstallResult(name, false, 'Skipped: ${e.message}'));
    } catch (e) {
      out.add(TafseerInstallResult(name, false, 'Could not install: $e'));
    }
  }
  return out;
}

Future<Map<String, String>> _loadJsonAssets(
  AssetBundle bundle,
  String dir,
) async {
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final out = <String, String>{};
  for (final path in manifest.listAssets()) {
    if (path.startsWith(dir) && path.toLowerCase().endsWith('.json')) {
      out[path.substring(dir.length)] = await bundle.loadString(path);
    }
  }
  return out;
}

/// First-run install of the content packed inside the APK. Safe to call on
/// every start: finished packs are skipped by checksum, and a source without
/// an owner review is skipped rather than installed. Never throws.
Future<List<TafseerInstallResult>> installBundledContent(
  Database db, {
  AssetBundle? bundle,
}) async {
  try {
    final b = bundle ?? rootBundle;
    for (final raw in (await _loadJsonAssets(b, bundledReviewsDir)).values) {
      await applyOwnerReviewJson(db, raw);
    }
    final packs = await _loadJsonAssets(b, bundledTafseerDir);
    final results = await installTafseerFromStrings(
      db,
      packs,
      allowUncleared: false,
    );
    for (final r in results) {
      debugPrint('Bundled tafseer ${r.file}: ${r.message}');
    }
    return results;
  } catch (e) {
    debugPrint('Bundled content install skipped: $e');
    return const [];
  }
}
