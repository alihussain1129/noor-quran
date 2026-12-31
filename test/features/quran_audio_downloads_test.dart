import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_audio_downloads.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('noor-audio-download-');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('rejects empty, hidden, and path-like file names', () async {
    final downloads = QuranAudioDownloads(storageDirectory: root);

    for (final name in ['', ' ', '.', '..', '.hidden.mp3', '../escape.mp3',
      'folder/audio.mp3', r'folder\\audio.mp3', ' audio.mp3']) {
      await expectLater(
        downloads.download(
          source: Uri.https('audio.example', '/track.mp3'),
          fileName: name,
          onProgress: null,
        ),
        throwsArgumentError,
        reason: 'Rejected file name: "$name"',
      );
    }
    expect(await root.list().toList(), isEmpty);
  });

  test('failed replacement preserves the previous downloaded audio', () async {
    final destination = File('${root.path}/track.mp3');
    await destination.writeAsBytes([1, 2, 3]);
    final dio = Dio()
      ..httpClientAdapter = _ResponseAdapter(
        (options) => ResponseBody.fromBytes(
          [9, 8, 7],
          503,
          headers: {Headers.contentTypeHeader: ['audio/mpeg']},
        ),
      );
    final downloads = QuranAudioDownloads(dio: dio, storageDirectory: root);

    await expectLater(
      downloads.download(
        source: Uri.https('audio.example', '/track.mp3'),
        fileName: 'track.mp3',
        onProgress: null,
      ),
      throwsA(isA<DioException>()),
    );

    expect(await destination.readAsBytes(), [1, 2, 3]);
    expect(
      (await root.list().toList()).map((entry) => entry.uri.pathSegments.last),
      ['track.mp3'],
    );
  });

  test('successful download replaces the old file and hides temporary files',
      () async {
    final destination = File('${root.path}/track.mp3');
    await destination.writeAsBytes([1, 2, 3]);
    final dio = Dio()
      ..httpClientAdapter = _ResponseAdapter(
        (options) => ResponseBody.fromBytes(
          [0x49, 0x44, 0x33, 4, 5, 6, 7],
          200,
          headers: {Headers.contentTypeHeader: ['audio/mpeg']},
        ),
      );
    final downloads = QuranAudioDownloads(dio: dio, storageDirectory: root);

    final result = await downloads.download(
      source: Uri.https('audio.example', '/track.mp3'),
      fileName: 'track.mp3',
      onProgress: null,
    );

    expect(result.path, destination.path);
    expect(await destination.readAsBytes(), [0x49, 0x44, 0x33, 4, 5, 6, 7]);
    expect(
      (await downloads.listDownloaded()).map((file) => file.path),
      [destination.path],
    );
    expect((await root.list().toList()).length, 1);
  });
}

class _ResponseAdapter implements HttpClientAdapter {
  _ResponseAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => respond(options);

  @override
  void close({bool force = false}) {}
}
