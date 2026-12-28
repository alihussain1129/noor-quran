import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_online_source.dart';

typedef _ResponseFactory = ResponseBody Function(RequestOptions options);

class _FixtureAdapter implements HttpClientAdapter {
  _FixtureAdapter(this.responseFactory);

  final _ResponseFactory responseFactory;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return responseFactory(options);
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _imagePage({
  String url = 'https://upload.wikimedia.org/wikipedia/commons/a/a1/Madinah.jpg',
  String thumbnail = 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a1/Madinah.jpg/640px-Madinah.jpg',
  String page = 'https://commons.wikimedia.org/wiki/File:Madinah.jpg',
  String license = 'CC BY-SA 4.0',
  String artist = '<a href="https://example.org">Example Photographer</a>',
  int width = 1080,
  int height = 1920,
}) => {
  'title': 'File:Madinah.jpg',
  'imageinfo': [
    {
      'url': url,
      'thumburl': thumbnail,
      'descriptionurl': page,
      'width': width,
      'height': height,
      'extmetadata': {
        'LicenseShortName': {'value': license},
        'LicenseUrl': {'value': 'https://creativecommons.org/licenses/by-sa/4.0/'},
        'Artist': {'value': artist},
      },
    },
  ],
};

ResponseBody _jsonResponse(Map<String, Object?> payload) =>
    ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('short search terms return without making an internet request', () async {
    final adapter = _FixtureAdapter((_) => _jsonResponse({}));
    final dio = Dio()..httpClientAdapter = adapter;
    final source = WallpaperOnlineSource(dio: dio);

    expect(await source.search(' '), isEmpty);
    expect(await source.search('a'), isEmpty);
    expect(adapter.requests, 0);
    dio.close(force: true);
  });

  test('search parses reusable image metadata and keeps licence link', () async {
    final adapter = _FixtureAdapter((_) => _jsonResponse({
      'query': {
        'pages': [
          _imagePage(),
          _imagePage(
            url: 'https://example.org/not-a-wikimedia-image.jpg',
          ),
          _imagePage(
            license: '',
          ),
          _imagePage(
            width: 400,
            height: 700,
          ),
        ],
      },
    }));
    final dio = Dio()..httpClientAdapter = adapter;
    final source = WallpaperOnlineSource(dio: dio);

    final results = await source.search('Madinah mosque');
    expect(results, hasLength(1));
    expect(results.single.displayName, 'Madinah');
    expect(results.single.downloadUrl, contains('/thumb/'));
    expect(results.single.sourceUrl,
        'https://upload.wikimedia.org/wikipedia/commons/a/a1/Madinah.jpg');
    expect(results.single.license, 'CC BY-SA 4.0');
    expect(results.single.licenseUrl, 'https://creativecommons.org/licenses/by-sa/4.0/');
    expect(results.single.artist, 'Example Photographer');
    expect(results.single.width, 1080);
    expect(results.single.height, 1920);
    dio.close(force: true);
  });

  test('search assigns photos to virtual subject collections', () {
    expect(WallpaperOnlineSource.collectionForQuery('Makkah Kaaba photography'), 'Makkah');
    expect(WallpaperOnlineSource.collectionForQuery('Madinah Prophet Mosque'), 'Madinah');
    expect(WallpaperOnlineSource.collectionForQuery('Ramadan lantern night'), 'Ramadan');
    expect(WallpaperOnlineSource.collectionForQuery('Eid al Fitr mosque'), 'Eid');
    expect(WallpaperOnlineSource.collectionForQuery('Islamic mosaic architecture'), 'Islamic Architecture');
    expect(WallpaperOnlineSource.collectionForQuery('forest lake landscape'), 'Nature & Landscapes');
    expect(WallpaperOnlineSource.collectionForQuery('mosque crescent moon'), 'Mosques');
  });

  test('only explicitly reuse-compatible licences are accepted', () {
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY-SA 4.0',
        'https://creativecommons.org/licenses/by-sa/4.0/',
      ),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY 4.0',
        'https://creativecommons.org/licenses/by/4.0/',
      ),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY 2.5',
        'https://creativecommons.org/licenses/by/2.5/',
      ),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY-SA 2.0',
        'https://creativecommons.org/licenses/by-sa/2.0/',
      ),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC0 1.0 Universal',
        'https://creativecommons.org/publicdomain/zero/1.0/',
      ),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense('Public domain', ''),
      isTrue,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY-NC 4.0',
        'https://creativecommons.org/licenses/by-nc/4.0/',
      ),
      isFalse,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY-ND 4.0',
        'https://creativecommons.org/licenses/by-nd/4.0/',
      ),
      isFalse,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY-SA 4.0',
        'https://creativecommons.org/licenses/by/4.0/',
      ),
      isFalse,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense(
        'CC BY 4.0',
        'https://example.org/licenses/by/4.0/',
      ),
      isFalse,
    );
    expect(
      WallpaperOnlineSource.isReuseCompatibleLicense('Unknown', ''),
      isFalse,
    );
  });

  test('search retries a transient Wikimedia API failure once', () async {
    var attempt = 0;
    final adapter = _FixtureAdapter((_) {
      attempt++;
      if (attempt == 1) {
        return ResponseBody.fromString(
          'temporary error',
          503,
          headers: {Headers.contentTypeHeader: ['text/plain']},
        );
      }
      return ResponseBody.fromString(
        '{"query":{"pages":[]}}',
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    });
    final dio = Dio()..httpClientAdapter = adapter;
    final source = WallpaperOnlineSource(dio: dio);
    expect(await source.search('Makkah mosque'), isEmpty);
    expect(adapter.requests, 2);
    dio.close(force: true);
  });

  test('download accepts matching JPEG signature and rejects mismatched bytes', () async {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
    final adapter = _FixtureAdapter((_) => ResponseBody.fromBytes(
      jpeg,
      200,
      headers: {Headers.contentTypeHeader: ['image/jpeg']},
    ));
    final dio = Dio()..httpClientAdapter = adapter;
    final source = WallpaperOnlineSource(dio: dio);
    const image = WallpaperOnlineImage(
      title: 'File:Test.jpg',
      thumbnailUrl: 'https://upload.wikimedia.org/thumb.jpg',
      downloadUrl: 'https://upload.wikimedia.org/thumb/test.jpg',
      sourceUrl: 'https://upload.wikimedia.org/test.jpg',
      filePageUrl: 'https://commons.wikimedia.org/wiki/File:Test.jpg',
      license: 'CC BY-SA 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
      artist: 'Test photographer',
      width: 1080,
      height: 1920,
      extension: '.jpg',
    );

    expect(await source.download(image), jpeg);
    dio.close(force: true);

    final invalidAdapter = _FixtureAdapter((_) => ResponseBody.fromBytes(
      Uint8List.fromList([1, 2, 3, 4]),
      200,
      headers: {Headers.contentTypeHeader: ['image/jpeg']},
    ));
    final invalidDio = Dio()..httpClientAdapter = invalidAdapter;
    final invalidSource = WallpaperOnlineSource(dio: invalidDio);
    await expectLater(invalidSource.download(image), throwsFormatException);
    invalidDio.close(force: true);
  });

  test('download rejects URLs outside Wikimedia upload host', () async {
    final adapter = _FixtureAdapter((_) => _jsonResponse({}));
    final dio = Dio()..httpClientAdapter = adapter;
    final source = WallpaperOnlineSource(dio: dio);
    const image = WallpaperOnlineImage(
      title: 'File:Unsafe.jpg',
      thumbnailUrl: 'https://example.org/thumb.jpg',
      downloadUrl: 'https://example.org/unsafe.jpg',
      sourceUrl: 'https://example.org/unsafe.jpg',
      filePageUrl: 'https://commons.wikimedia.org/wiki/File:Unsafe.jpg',
      license: 'CC BY-SA 4.0',
      licenseUrl: '',
      artist: 'Unknown',
      width: 1080,
      height: 1920,
      extension: '.jpg',
    );

    await expectLater(source.download(image), throwsFormatException);
    expect(adapter.requests, 0);
    dio.close(force: true);
  });
}
