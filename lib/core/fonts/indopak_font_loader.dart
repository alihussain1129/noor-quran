import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../content/font_registry.dart';

enum IndopakFontFailure { missing, checksumMismatch, registrationFailed }

/// Thrown when the required Quran Foundation IndoPak font is not usable.
/// IndoPak text must never be shown in another font: waqf signs and
/// verse-end markers would render incorrectly.
class IndopakFontException implements Exception {
  const IndopakFontException(this.failure, this.message);
  final IndopakFontFailure failure;
  final String message;
  @override
  String toString() => 'IndopakFontException(${failure.name}): $message';
}

typedef FontBytesLoader = Future<ByteData> Function(String asset);
typedef FontRegistrar = Future<void> Function(String family, ByteData data);

Future<void> _registerWithFlutter(String family, ByteData data) async {
  final loader = FontLoader(family)..addFont(Future.value(data));
  await loader.load();
}

/// Loads and registers the font. Verifies the bytes against the registered
/// checksum before registering, so a wrong or corrupted file is rejected.
Future<void> loadIndopakFont({
  FontBytesLoader? loadBytes,
  FontRegistrar? register,
  String? expectedSha256,
}) async {
  final load = loadBytes ?? rootBundle.load;
  final reg = register ?? _registerWithFlutter;
  final want = expectedSha256 ?? qfIndopakFontSha256;

  final ByteData data;
  try {
    data = await load(qfIndopakFontAsset);
  } catch (_) {
    throw const IndopakFontException(
      IndopakFontFailure.missing,
      'The Quran Foundation IndoPak Nastaleeq font is not installed in this '
      'build. IndoPak text cannot be shown without it. Reinstall the app or '
      'update to a build that includes the font.',
    );
  }

  final bytes =
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final got = sha256.convert(bytes).toString();
  if (got != want) {
    throw IndopakFontException(
      IndopakFontFailure.checksumMismatch,
      'The IndoPak font file does not match the registered version '
      '(expected $want, found $got).',
    );
  }

  try {
    await reg(qfIndopakFontFamily, data);
  } catch (e) {
    throw IndopakFontException(
      IndopakFontFailure.registrationFailed,
      'The IndoPak font could not be registered: $e',
    );
  }
}

/// Style for IndoPak Quran text: the compatible font only, no fallback list.
TextStyle indopakQuranStyle({double size = 28, double height = 2.2}) =>
    TextStyle(
      fontFamily: qfIndopakFontFamily,
      fontFamilyFallback: const <String>[],
      fontSize: size,
      height: height,
    );
