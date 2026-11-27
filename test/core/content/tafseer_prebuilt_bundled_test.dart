import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_prebuilt_bundled.dart';

void main() {
  ByteData bd(List<int> v) => ByteData.view(Uint8List.fromList(v).buffer);

  test(
    'returns null and writes nothing when the assets are not bundled',
    () async {
      final tmp = Directory.systemTemp.createTempSync('noor-stage-');
      final stage = Directory('${tmp.path}/stage');
      final result = await stageBundledPrebuiltTafseer(
        stagingDir: stage,
        fileName: 'x.db',
        loadAsset: (_) async => throw StateError('missing asset'),
      );
      expect(result, isNull);
      expect(stage.existsSync(), isFalse);
      tmp.deleteSync(recursive: true);
    },
  );

  test('copies the database and manifest when both are bundled', () async {
    final tmp = Directory.systemTemp.createTempSync('noor-stage-');
    final stage = Directory('${tmp.path}/stage');
    final result = await stageBundledPrebuiltTafseer(
      stagingDir: stage,
      fileName: 'x.db',
      loadAsset: (key) async =>
          key.endsWith('.manifest.json') ? bd([123, 125]) : bd([1, 2, 3]),
    );
    expect(result?.path, stage.path);
    expect(File('${stage.path}/x.db').readAsBytesSync(), [1, 2, 3]);
    expect(File('${stage.path}/x.db.manifest.json').readAsBytesSync(), [
      123,
      125,
    ]);
    tmp.deleteSync(recursive: true);
  });
}
