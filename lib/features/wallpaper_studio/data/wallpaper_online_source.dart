import 'dart:typed_data';

import 'package:dio/dio.dart';

class WallpaperOnlineImage {
  const WallpaperOnlineImage({
    required this.title,
    required this.thumbnailUrl,
    required this.downloadUrl,
    required this.filePageUrl,
    required this.license,
    required this.artist,
    required this.width,
    required this.height,
    required this.extension,
  });

  final String title;
  final String thumbnailUrl;
  final String downloadUrl;
  final String filePageUrl;
  final String license;
  final String artist;
  final int width;
  final int height;
  final String extension;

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
  WallpaperOnlineSource({Dio? dio}) : _dio = dio ?? Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: const {'User-Agent': 'NoorQuran/1.0 (Islamic wallpaper library)'},
    ),
  );

  final Dio _dio;
  static const _api = 'https://commons.wikimedia.org/w/api.php';
  static const maxImageBytes = 25 * 1024 * 1024;

  Future<List<WallpaperOnlineImage>> search(String query) async {
    final term = query.trim();
    if (term.length < 2) return const [];
    final response = await _dio.get<dynamic>(
      _api,
      queryParameters: {
        'action': 'query',
        'generator': 'search',
        'gsrsearch': term,
        'gsrnamespace': 6,
        'gsrlimit': 24,
        'prop': 'imageinfo',
        'iiprop': 'url|size|extmetadata',
        'iiurlwidth': 640,
        'iiextmetadatafilter': 'LicenseShortName|Artist|Credit|UsageTerms|LicenseUrl',
        'format': 'json',
        'formatversion': 2,
      },
    );
    final data = response.data;
    if (data is! Map) { return const []; }
    final queryData = data['query'];
    if (queryData is! Map || queryData['pages'] is! List) { return const []; }

    final results = <WallpaperOnlineImage>[];
    for (final page in queryData['pages'] as List) {
      if (page is! Map || page['imageinfo'] is! List ||
          (page['imageinfo'] as List).isEmpty) continue;
      final info = (page['imageinfo'] as List).first;
      if (info is! Map) continue;
      final url = info['url']?.toString() ?? '';
      final thumb = info['thumburl']?.toString() ?? url;
      final filePage = info['descriptionurl']?.toString() ?? '';
      final uri = Uri.tryParse(url);
      final thumbUri = Uri.tryParse(thumb);
      final pageUri = Uri.tryParse(filePage);
      if (uri == null || uri.scheme != 'https' ||
          uri.host != 'upload.wikimedia.org' ||
          thumbUri == null || thumbUri.scheme != 'https' ||
          thumbUri.host != 'upload.wikimedia.org' ||
          pageUri == null || pageUri.scheme != 'https' ||
          pageUri.host != 'commons.wikimedia.org') continue;

      final extension = _extension(uri.path);
      if (extension == null) continue;
      final width = _asInt(info['width']);
      final height = _asInt(info['height']);
      if (width < 700 || height < 900) continue;

      final metadata = info['extmetadata'];
      if (metadata is! Map) continue;
      final license = _metadataValue(metadata, 'LicenseShortName');
      if (license.isEmpty) continue;
      final artist = _metadataValue(metadata, 'Artist').isNotEmpty
          ? _metadataValue(metadata, 'Artist')
          : _metadataValue(metadata, 'Credit');
      results.add(WallpaperOnlineImage(
        title: page['title']?.toString() ?? 'Islamic wallpaper',
        thumbnailUrl: thumb,
        downloadUrl: url,
        filePageUrl: filePage,
        license: license,
        artist: artist.isEmpty ? 'Not credited on source page' : artist,
        width: width,
        height: height,
        extension: extension,
      ));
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
    if (uri == null || uri.scheme != 'https' ||
        uri.host != 'upload.wikimedia.org') {
      throw const FormatException('This image source is not allowed.');
    }
    final response = await _dio.get<List<int>>(
      image.downloadUrl,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: false,
        headers: const {'Accept': 'image/jpeg,image/png,image/webp'},
      ),
    );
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
        bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    final isPng = bytes.length >= 8 &&
        bytes[0] == 0x89 && bytes[1] == 0x50 &&
        bytes[2] == 0x4E && bytes[3] == 0x47 &&
        bytes[4] == 0x0D && bytes[5] == 0x0A &&
        bytes[6] == 0x1A && bytes[7] == 0x0A;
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
      throw const FormatException('The downloaded image file failed its format check.');
    }
    return Uint8List.fromList(bytes);
  }

  static String? _extension(String path) {
    final lower = path.toLowerCase();
    for (final ext in ['.jpg', '.jpeg', '.png', '.webp']) {
      if (lower.endsWith(ext)) return ext;
    }
    return null;
  }

  static int _asInt(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  static String _metadataValue(Map<dynamic, dynamic> metadata, String key) {
    final field = metadata[key];
    if (field is! Map<dynamic, dynamic>) { return ''; }
    return (field['value']?.toString() ?? '')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
), '')
      .replaceAll('_', ' ')
      .trim();
}

/// Searches Wikimedia Commons and only offers image files with a declared
/// reuse licence. Downloaded images are copied into Noor's private offline
/// wallpaper collection; the source and attribution remain attached to them.
class WallpaperOnlineSource {
  WallpaperOnlineSource({Dio? dio}) : _dio = dio ?? Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: const {'User-Agent': 'NoorQuran/1.0 (Islamic wallpaper library)'},
    ),
  );

  final Dio _dio;
  static const _api = 'https://commons.wikimedia.org/w/api.php';
  static const maxImageBytes = 25 * 1024 * 1024;

  Future<List<WallpaperOnlineImage>> search(String query) async {
    final term = query.trim();
    if (term.length < 2) return const [];
    final response = await _dio.get<dynamic>(
      _api,
      queryParameters: {
        'action': 'query',
        'generator': 'search',
        'gsrsearch': term,
        'gsrnamespace': 6,
        'gsrlimit': 24,
        'prop': 'imageinfo',
        'iiprop': 'url|size|extmetadata',
        'iiurlwidth': 640,
        'iiextmetadatafilter': 'LicenseShortName|Artist|Credit|UsageTerms|LicenseUrl',
        'format': 'json',
        'formatversion': 2,
      },
    );
    final data = response.data;
    if (data is! Map) return const [];
    final queryData = data['query'];
    if (queryData is! Map || queryData['pages'] is! List) return const [];

    final results = <WallpaperOnlineImage>[];
    for (final page in queryData['pages'] as List) {
      if (page is! Map || page['imageinfo'] is! List ||
          (page['imageinfo'] as List).isEmpty) continue;
      final info = (page['imageinfo'] as List).first;
      if (info is! Map) continue;
      final url = info['url']?.toString() ?? '';
      final thumb = info['thumburl']?.toString() ?? url;
      final filePage = info['descriptionurl']?.toString() ?? '';
      final uri = Uri.tryParse(url);
      final thumbUri = Uri.tryParse(thumb);
      final pageUri = Uri.tryParse(filePage);
      if (uri == null || uri.scheme != 'https' ||
          uri.host != 'upload.wikimedia.org' ||
          thumbUri == null || thumbUri.scheme != 'https' ||
          thumbUri.host != 'upload.wikimedia.org' ||
          pageUri == null || pageUri.scheme != 'https' ||
          pageUri.host != 'commons.wikimedia.org') continue;

      final extension = _extension(uri.path);
      if (extension == null) continue;
      final width = _asInt(info['width']);
      final height = _asInt(info['height']);
      if (width < 700 || height < 900) continue;

      final metadata = info['extmetadata'];
      if (metadata is! Map) continue;
      final license = _metadataValue(metadata, 'LicenseShortName');
      if (license.isEmpty) continue;
      final artist = _metadataValue(metadata, 'Artist').isNotEmpty
          ? _metadataValue(metadata, 'Artist')
          : _metadataValue(metadata, 'Credit');
      results.add(WallpaperOnlineImage(
        title: page['title']?.toString() ?? 'Islamic wallpaper',
        thumbnailUrl: thumb,
        downloadUrl: url,
        filePageUrl: filePage,
        license: license,
        artist: artist.isEmpty ? 'Not credited on source page' : artist,
        width: width,
        height: height,
        extension: extension,
      ));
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
    if (uri == null || uri.scheme != 'https' ||
        uri.host != 'upload.wikimedia.org') {
      throw const FormatException('This image source is not allowed.');
    }
    final response = await _dio.get<List<int>>(
      image.downloadUrl,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: false,
        headers: const {'Accept': 'image/jpeg,image/png,image/webp'},
      ),
    );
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
    return Uint8List.fromList(bytes);
  }

  static String? _extension(String path) {
    final lower = path.toLowerCase();
    for (final ext in ['.jpg', '.jpeg', '.png', '.webp']) {
      if (lower.endsWith(ext)) return ext;
    }
    return null;
  }

  static int _asInt(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  static String _metadataValue(Map metadata, String key) {
    final field = metadata[key];
    if (field is! Map) return '';
    return (field['value']?.toString() ?? '')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
