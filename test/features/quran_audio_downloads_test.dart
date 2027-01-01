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

  test('stale partial files are removed but downloaded audio is preserved', () async {
    final downloads = QuranAudioDownloads(storageDirectory: root);
    final completed = File('${root.path}/completed.mp3');
    final partial = File('${root.path}/unfinished.mp3.part');
    await completed.writeAsBytes([0x49, 0x44, 0x33, 1, 2, 3]);
    await partial.writeAsBytes([1, 2, 3]);
    final now = DateTime.now();
    await partial.setLastModified(now.subtract(const Duration(days: 2)));

    final cleaned = await downloads.cleanupStaleTemporaryFiles(now: now);

    expect(cleaned, 1);
    expect(await completed.exists(), isTrue);
    expect(await partial.exists(), isFalse);
  });

  test('stale backup is restored when its downloaded destination is missing', () async {
    final downloads = QuranAudioDownloads(storageDirectory: root);
    final backup = File('${root.path}/track.mp3.backup');
    await backup.writeAsBytes([0x49, 0x44, 0x33, 4, 5, 6]);
    final now = DateTime.now();
    await backup.setLastModified(now.subtract(const Duration(days: 2)));

    final cleaned = await downloads.cleanupStaleTemporaryFiles(now: now);

    expect(cleaned, 1);
    expect(await File('${root.path}/track.mp3').readAsBytes(),
        [0x49, 0x44, 0x33, 4, 5, 6]);
    expect(await backup.exists(), isFalse);
  });

  test('recent transfer files are not touched', () async {
    final downloads = QuranAudioDownloads(storageDirectory: root);
    final partial = File('${root.path}/recent.mp3.part');
    await partial.writeAsBytes([1, 2, 3]);

    final cleaned = await downloads.cleanupStaleTemporaryFiles();

    expect(cleaned, 0);
    expect(await partial.exists(), isTrue);
  });

  test('timing sidecars are not exposed as downloaded audio files', () async {
    final downloads = QuranAudioDownloads(storageDirectory: root);
    final audio = File('${root.path}/mishary_hafs_surah_001.mp3');
    await audio.writeAsBytes([0x49, 0x44, 0x33, 1, 2, 3]);
    await File('${audio.path}.word-timings.json').writeAsString('{"surah":1}');
    await File('${audio.path}.word-timings.json.part').writeAsString('partial');

    final files = await downloads.listDownloaded();

    expect(files.map((file) => file.uri.pathSegments.last), [
      'mishary_hafs_surah_001.mp3',
    ]);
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
