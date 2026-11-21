import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/font_registry.dart';
import 'package:noor/core/fonts/indopak_font_loader.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
  final data = ByteData.sublistView(bytes);
  final hash = sha256.convert(bytes).toString();

  test(
    'registers the font under the IndoPak family when the hash matches',
    () async {
      final registered = <String>[];
      String? requested;
      await loadIndopakFont(
        loadBytes: (asset) async {
          requested = asset;
          return data;
        },
        register: (family, d) async => registered.add(family),
        expectedSha256: hash,
      );
      expect(requested, qfIndopakFontAsset);
      expect(registered, [qfIndopakFontFamily]);
    },
  );

  test('a missing asset gives a clear, actionable error', () async {
    await expectLater(
      loadIndopakFont(
        loadBytes: (asset) async => throw Exception('no such asset'),
        register: (f, d) async => fail('must not register'),
      ),
      throwsA(
        isA<IndopakFontException>()
            .having((e) => e.failure, 'failure', IndopakFontFailure.missing)
            .having((e) => e.message, 'message', contains('not installed')),
      ),
    );
  });

  test('a wrong file is rejected and never registered', () async {
    var registered = false;
    await expectLater(
      loadIndopakFont(
        loadBytes: (asset) async => data,
        register: (f, d) async => registered = true,
        expectedSha256: 'deadbeef',
      ),
      throwsA(
        isA<IndopakFontException>().having(
          (e) => e.failure,
          'failure',
          IndopakFontFailure.checksumMismatch,
        ),
      ),
    );
    expect(registered, isFalse);
  });

  test('a registration failure is reported, not swallowed', () async {
    await expectLater(
      loadIndopakFont(
        loadBytes: (asset) async => data,
        register: (f, d) async => throw StateError('engine said no'),
        expectedSha256: hash,
      ),
      throwsA(
        isA<IndopakFontException>().having(
          (e) => e.failure,
          'failure',
          IndopakFontFailure.registrationFailed,
        ),
      ),
    );
  });

  test('the IndoPak text style uses only the compatible font', () {
    final s = indopakQuranStyle();
    expect(s.fontFamily, qfIndopakFontFamily);
    expect(s.fontFamilyFallback, isEmpty);
  });

  test('the default expected hash is the registered font checksum', () {
    expect(
      qfIndopakFontSha256,
      '4c8f002e7538ef6351ac676eb0f2c1708ecd17f6f8a5fc4a19dbc8eaf4dddff5',
    );
  });
}
