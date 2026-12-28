import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../content/font_registry.dart';
import '../content/script_editions.dart';
import 'indopak_font_loader.dart';

const qfIndopakFontDownloadUrl =
    'https://verses.quran.foundation/fonts/quran/hafs/nastaleeq/indopak/indopak-nastaleeq-waqf-lazim-v4.2.1.ttf';

/// Downloads and caches the exact Quran Foundation IndoPak font.
///
/// The font is stored in app-private storage, never as a separately exported
/// file. It is checksum-verified before registration and can be reused offline.
class IndopakFontDownloadService {
  IndopakFontDownloadService({
    required this.database,
    Dio? dio,
  }) : _dio = dio ?? Dio();

  final Database database;
  final Dio _dio;

  Future<File> _fontFile() async {
    final directory = await getApplicationSupportDirectory();
    final fonts = Directory(p.join(directory.path, 'fonts'));
    if (!await fonts.exists()) await fonts.create(recursive: true);
    return File(p.join(fonts.path, 'indopak-nastaleeq-waqf-lazim-v4.2.1.ttf'));
  }

  Future<bool> isInstalled() async {
    final file = await _fontFile();
    if (!await file.exists()) return false;
    final bytes = await file.readAsBytes();
    final actual = _sha256(bytes);
    return actual == qfIndopakFontSha256;
  }

  Future<void> loadCached() async {
    final file = await _fontFile();
    if (!await file.exists()) {
      throw const IndopakFontException(
        IndopakFontFailure.missing,
        'The IndoPak font has not been downloaded yet.',
      );
    }
    final bytes = await file.readAsBytes();
    await _register(bytes);
    await _markInstalled();
  }

  Future<void> downloadAndLoad({
    ProgressCallback? onReceiveProgress,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<List<int>>(
      qfIndopakFontDownloadUrl,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: true,
        receiveTimeout: const Duration(minutes: 2),
      ),
      onReceiveProgress: onReceiveProgress,
      cancelToken: cancelToken,
    );
    final bytes = Uint8List.fromList(response.data ?? const <int>[]);
    if (bytes.isEmpty) {
      throw const IndopakFontException(
        IndopakFontFailure.missing,
        'Quran Foundation returned an empty IndoPak font file.',
      );
    }
    if (_sha256(bytes) != qfIndopakFontSha256) {
      throw const IndopakFontException(
        IndopakFontFailure.checksumMismatch,
        'The downloaded IndoPak font failed its SHA-256 integrity check.',
      );
    }

    final target = await _fontFile();
    final temporary = File('${target.path}.download');
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      // Verify the persisted bytes before replacing the previous cached copy.
      if (_sha256(await temporary.readAsBytes()) != qfIndopakFontSha256) {
        throw const IndopakFontException(
          IndopakFontFailure.checksumMismatch,
          'The cached IndoPak font failed its SHA-256 integrity check.',
        );
      }
      if (await target.exists()) await target.delete();
      await temporary.rename(target.path);
      await _register(bytes);
      await _markInstalled();
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Future<void> _register(Uint8List bytes) async {
    await loadIndopakFont(
      loadBytes: (_) async => ByteData.sublistView(bytes),
      expectedSha256: qfIndopakFontSha256,
    );
  }

  Future<void> _markInstalled() async {
    await database.update(
      'content_version',
      {'installed': 1, 'retrieved_on': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ?',
      whereArgs: [qfIndopakFontVersionId],
    );
    final rows = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayah_edition WHERE edition_id = ?',
      [qfIndopakEditionId],
    );
    final textInstalled = rows.single['c'] == 6236;
    await database.update(
      'script_edition',
      {'installed': textInstalled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [qfIndopakEditionId],
    );
  }

  String _sha256(List<int> bytes) {
    // Reuse the checksum implementation in the font loader's package.
    return sha256.convert(bytes).toString();
  }
}
