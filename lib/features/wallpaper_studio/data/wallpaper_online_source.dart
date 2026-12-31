import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class WallpaperOnlineImage {
  const WallpaperOnlineImage({
    required this.title,
    required this.thumbnailUrl,
    required this.downloadUrl,
    required this.sourceUrl,
    required this.filePageUrl,
    required this.license,
    required this.licenseUrl,
    required this.artist,
    required this.width,
    required this.height,
    required this.extension,
    this.collection = 'Other',
  });

  final String title;
  final String thumbnailUrl;
  /// Resized Wikimedia thumbnail used for a phone-friendly offline download.
  final String downloadUrl;
  /// Original full-resolution file URL retained for attribution and deduplication.
  final String sourceUrl;
  final String filePageUrl;
  final String license;
  final String licenseUrl;
  final String artist;
  final int width;
  final int height;
  final String extension;
  final String collection;

  String get displayName => title
      .replaceFirst(RegExp(r'^File:', caseSensitive: false), '')
      .replaceAll(RegExp(r'\.[^.]+$'), '')
      .replaceAll('_', ' ')
      .trim();
}

/// Searches Wikimedia Commons and only offers image files with a declared
/// reuse licence. Downloaded images are copied into Noor's private offline
/// wallpaper collection; the source and attribution remain attached to them.
class WallpaperOnlineSource {
  WallpaperOnlineSource({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 75),
                headers: const {
                  'User-Agent': 'NoorQuran/1.0 (Islamic wallpaper library)',
                },
              ),
            );

  final Dio _dio;
  static const _api = 'https://commons.wikimedia.org/w/api.php';
  static const maxImageBytes = 25 * 1024 * 1024;

  Future<List<WallpaperOnlineImage>> search(String query) async {
    final term = query.trim();
    if (term.length < 2) {
      return const [];
    }

    Response<dynamic>? response;
    DioException? lastError;
    for (var attempt = 0; attempt < 3 && response == null; attempt++) {
      try {
        response = await _dio.get<dynamic>(
          _api,
          queryParameters: {
            'action': 'query',
            'generator': 'search',
            'gsrsearch': term,
            'gsrnamespace': 6,
            'gsrlimit': 50,
            'prop': 'imageinfo',
            'iiprop': 'url|size|extmetadata',
            'iiurlwidth': 1080,
            'iiextmetadatafilter':
                'LicenseShortName|Artist|Credit|UsageTerms|LicenseUrl',
            'format': 'json',
            'formatversion': 2,
          },
        );
      } on DioException catch (error) {
        lastError = error;
        final status = error.response?.statusCode;
        final transient = status == null || status == 408 || status == 429 || status >= 500;
        if (!transient || attempt == 2) rethrow;
        final retryAfter = int.tryParse(
          error.response?.headers.value('retry-after') ?? '',
        );
        final delay = retryAfter == null
            ? Duration(milliseconds: 900 * (attempt + 1))
            : Duration(seconds: retryAfter.clamp(1, 8).toInt());
        await Future<void>.delayed(delay);
      }
    }
    if (response == null) {
      if (lastError != null) throw lastError;
      return const [];
    }

    final data = response.data;
    if (data is! Map<dynamic, dynamic>) {
      return const [];
    }
    final queryData = data['query'];
    if (queryData is! Map<dynamic, dynamic> ||
        queryData['pages'] is! List) {
      return const [];
    }

    final results = <WallpaperOnlineImage>[];
    for (final page in queryData['pages'] as List) {
      if (page is! Map<dynamic, dynamic> ||
          page['imageinfo'] is! List ||
          (page['imageinfo'] as List).isEmpty) {
        continue;
      }

      final info = (page['imageinfo'] as List).first;
      if (info is! Map<dynamic, dynamic>) {
        continue;
      }
      final url = info['url']?.toString() ?? '';
      final thumb = info['thumburl']?.toString() ?? url;
      final filePage = info['descriptionurl']?.toString() ?? '';
      final uri = Uri.tryParse(url);
      final thumbUri = Uri.tryParse(thumb);
      final pageUri = Uri.tryParse(filePage);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host != 'upload.wikimedia.org' ||
          thumbUri == null ||
          thumbUri.scheme != 'https' ||
          thumbUri.host != 'upload.wikimedia.org' ||
          pageUri == null ||
          pageUri.scheme != 'https' ||
          pageUri.host != 'commons.wikimedia.org') {
        continue;
      }

      // Download the resized 1080px derivative rather than a potentially
      // enormous camera original. It is sharp enough for phone wallpapers and
      // keeps a 100-photo offline collection practical on device storage.
      final extension = _extension(thumbUri.path);
      if (extension == null) {
        continue;
      }
      final width = _asInt(info['width']);
      final height = _asInt(info['height']);
      if (width < 700 || height < 700) {
        continue;
      }

      final metadata = info['extmetadata'];
      if (metadata is! Map<dynamic, dynamic>) {
        continue;
      }
      final license = _metadataValue(metadata, 'LicenseShortName');
      final licenseUrl = _metadataValue(metadata, 'LicenseUrl');
      if (!_isReuseCompatibleLicense(license, licenseUrl)) {
        continue;
      }
      final artist = _metadataValue(metadata, 'Artist').isNotEmpty
          ? _metadataValue(metadata, 'Artist')
          : _metadataValue(metadata, 'Credit');

      results.add(
        WallpaperOnlineImage(
          title: page['title']?.toString() ?? 'File:Islamic wallpaper',
          thumbnailUrl: thumb,
          downloadUrl: thumb,
          sourceUrl: url,
          filePageUrl: filePage,
          license: license,
          licenseUrl: licenseUrl,
          artist: artist.isEmpty ? 'Not credited on source page' : artist,
          width: width,
          height: height,
          extension: extension,
          collection: collectionForQuery(term),
        ),
      );
    }

    results.sort((a, b) {
      final aPortrait = a.height >= a.width ? 0 : 1;
      final bPortrait = b.height >= b.width ? 0 : 1;
      return aPortrait.compareTo(bPortrait);
    });
    return results;
  }

  Future<Uint8List> download(WallpaperOnlineImage image) async {
    final uri = Uri.tryParse(image.downloadUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'upload.wikimedia.org') {
      throw const FormatException('This image source is not allowed.');
    }

    final cancelToken = CancelToken();
    Response<List<int>>? response;
    DioException? lastError;
    for (var attempt = 0; attempt < 3 && response == null; attempt++) {
      try {
        response = await _dio.get<List<int>>(
          image.downloadUrl,
          cancelToken: cancelToken,
          onReceiveProgress: (received, total) {
            if (received > maxImageBytes || total > maxImageBytes) {
              cancelToken.cancel('Wallpaper exceeds the 25 MB download limit.');
            }
          },
          options: Options(
            responseType: ResponseType.bytes,
            followRedirects: true,
            maxRedirects: 5,
            headers: const {'Accept': 'image/jpeg,image/png,image/webp'},
          ),
        );
      } on DioException catch (error) {
        if (cancelToken.isCancelled) {
          throw const FormatException('The image is larger than the 25 MB download limit.');
        }
        lastError = error;
        final status = error.response?.statusCode;
        final transient = status == null || status == 408 || status == 429 || status >= 500;
        if (!transient || attempt == 2) rethrow;
        final retryAfter = int.tryParse(
          error.response?.headers.value('retry-after') ?? '',
        );
        final delay = retryAfter == null
            ? Duration(milliseconds: 900 * (attempt + 1))
            : Duration(seconds: retryAfter.clamp(1, 8).toInt());
        await Future<void>.delayed(delay);
      }
    }
    if (response == null) {
      throw lastError ?? StateError('Wallpaper download did not return a response.');
    }
    if (response.statusCode != 200 ||
        response.realUri.scheme != 'https' ||
        response.realUri.host != 'upload.wikimedia.org') {
      throw const FormatException('The photo host did not return a valid Wikimedia image.');
    }
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty || bytes.length > maxImageBytes) {
      throw const FormatException('The image is empty or larger than 25 MB.');
    }

    final type = response.headers.value(Headers.contentTypeHeader) ?? '';
    if (!type.startsWith('image/jpeg') &&
        !type.startsWith('image/png') &&
        !type.startsWith('image/webp')) {
      throw const FormatException('The downloaded file is not a supported image.');
    }

    final isJpeg = bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final isPng = bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A;
    final isWebp = bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';

    final matchesExtension = switch (image.extension) {
      '.jpg' || '.jpeg' => isJpeg,
      '.png' => isPng,
      '.webp' => isWebp,
      _ => false,
    };
    if (!matchesExtension) {
      throw const FormatException(
        'The downloaded image file failed its format check.',
      );
    }
    return Uint8List.fromList(bytes);
  }


  @visibleForTesting
  static String collectionForQuery(String query) {
    final value = query.toLowerCase();
    if (value.contains('makkah') || value.contains('kaaba') || value.contains('haram')) return 'Makkah';
    if (value.contains('madinah') || value.contains('medina') || value.contains('prophet mosque') || value.contains('nabawi')) return 'Madinah';
    if (value.contains('ramadan') || value.contains('fanous') || value.contains('lantern')) return 'Ramadan';
    if (value.contains('eid')) return 'Eid';
    if (value.contains('nature') || value.contains('garden') || value.contains('landscape') || value.contains('desert') || value.contains('mountain') || value.contains('forest') || value.contains('ocean') || value.contains('waterfall') || value.contains('grove')) return 'Nature & Landscapes';
    if (value.contains('architecture') || value.contains('mosaic') || value.contains('tilework') || value.contains('archway') || value.contains('courtyard')) return 'Islamic Architecture';
    if (value.contains('mosque')) return 'Mosques';
    return 'Islamic Places';
  }

  /// Accept only licences that clearly permit reuse and adaptation.
  /// Non-commercial-only and no-derivatives licences are intentionally
  /// excluded; a non-empty licence label alone is not permission.
  @visibleForTesting
  static bool isReuseCompatibleLicense(String label, String licenseUrl) {
    final normalized =
        label.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final uri = Uri.tryParse(licenseUrl.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        (uri.host != 'creativecommons.org' &&
            uri.host != 'www.creativecommons.org')) {
      return normalized == 'public domain' ||
          normalized == 'public domain mark';
    }

    final path = uri.path.toLowerCase();
    return switch (normalized) {
      'cc0' || 'cc0 1.0' || 'cc0 1.0 universal' =>
        path == '/publicdomain/zero/1.0/' ||
            path == '/publicdomain/zero/1.0',
      'cc by 4.0' => path == '/licenses/by/4.0/',
      'cc by-sa 4.0' => path == '/licenses/by-sa/4.0/',
      'cc by 3.0' => path == '/licenses/by/3.0/',
      'cc by-sa 3.0' => path == '/licenses/by-sa/3.0/',
      'cc by 2.5' => path == '/licenses/by/2.5/',
      'cc by-sa 2.5' => path == '/licenses/by-sa/2.5/',
      'cc by 2.0' => path == '/licenses/by/2.0/',
      'cc by-sa 2.0' => path == '/licenses/by-sa/2.0/',
      'public domain' || 'public domain mark' => true,
      _ => false,
    };
  }

  static bool _isReuseCompatibleLicense(String label, String licenseUrl) =>
      isReuseCompatibleLicense(label, licenseUrl);

  static String? _extension(String path) {
    final lower = path.toLowerCase();
    for (final extension in ['.jpg', '.jpeg', '.png', '.webp']) {
      if (lower.endsWith(extension)) {
        return extension;
      }
    }
    return null;
  }

  static int _asInt(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  static String _metadataValue(
    Map<dynamic, dynamic> metadata,
    String key,
  ) {
    final field = metadata[key];
    if (field is! Map<dynamic, dynamic>) {
      return '';
    }
    return (field['value']?.toString() ?? '')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
