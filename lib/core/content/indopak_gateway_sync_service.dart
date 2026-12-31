import 'package:dio/dio.dart';
import 'package:sqflite/sqflite.dart';

import 'indopak_edition_installer.dart';
import 'script_editions.dart';
import '../fonts/indopak_font_download_service.dart';

class IndopakGatewaySyncService {
  IndopakGatewaySyncService({
    required this.database,
    Dio? dio,
  }) : _dio = dio ?? Dio();

  final Database database;
  final Dio _dio;

  Future<int> syncAndInstall({
    required String gatewayUrl,
    required String gatewayKey,
  }) async {
    final uri = Uri.tryParse(gatewayUrl.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const FormatException(
        'Enter the HTTPS address of your Noor Quran sync gateway.',
      );
    }
    if (gatewayKey.trim().length < 32) {
      throw const FormatException('The gateway access key is invalid.');
    }

    final base = uri.toString().replaceFirst(RegExp(r'/+$'), '');
    final options = Options(
      headers: {'x-noor-sync-key': gatewayKey.trim()},
      receiveTimeout: const Duration(minutes: 3),
      sendTimeout: const Duration(seconds: 30),
    );

    await _dio.post<dynamic>(
      '$base/api/v1/quran/indopak/sync',
      options: options,
    );
    final response = await _dio.get<Map<String, dynamic>>(
      '$base/api/v1/quran/indopak/snapshot',
      options: options,
    );
    final payload = response.data;
    if (payload == null || payload['editionId'] != qfIndopakEditionId) {
      throw const FormatException('The sync gateway returned an unknown Quran edition.');
    }

    final rawRecords = payload['records'];
    final checksum = payload['checksumSha256'];
    final syncedAtRaw = payload['syncedAt'];
    final syncedAt = syncedAtRaw is String ? DateTime.tryParse(syncedAtRaw) : null;
    if (rawRecords is! List || checksum is! String || syncedAt == null) {
      throw const FormatException('The sync gateway returned an incomplete Quran package.');
    }

    final records = <IndopakAyahRecord>[];
    for (final raw in rawRecords) {
      if (raw is! Map) {
        throw const FormatException('The Quran package contains an invalid verse record.');
      }
      final surah = raw['surah'];
      final ayah = raw['ayah'];
      final text = raw['text'];
      if (surah is! num || ayah is! num || text is! String) {
        throw const FormatException('The Quran package contains an invalid verse record.');
      }
      records.add(
        IndopakAyahRecord(
          surah: surah.toInt(),
          ayah: ayah.toInt(),
          text: text,
        ),
      );
    }

    final fontInstalled = await IndopakFontDownloadService(
      database: database,
    ).isInstalled();
    await IndopakEditionInstaller(database).install(
      records: records,
      expectedSha256: checksum,
      compatibleFontInstalled: fontInstalled,
      retrievedAtUtc: syncedAt,
    );
    return records.length;
  }
}
