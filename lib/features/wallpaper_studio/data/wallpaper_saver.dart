import 'dart:typed_data';

import 'package:gal/gal.dart';

/// Saves a PNG to the phone's gallery in an album called Noor.
Future<void> saveWallpaperPng(Uint8List bytes) =>
    Gal.putImageBytes(bytes, album: 'Noor');
