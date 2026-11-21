import 'package:flutter/material.dart';

/// Tanzil Uthmani text is shown in the bundled Noto Naskh Arabic font only.
/// No fallback list: a missing glyph must be visible, not silently replaced.
const uthmaniFontFamily = 'KFGQPCUthmanicHafs';

TextStyle uthmaniQuranStyle({required double size, required double height}) =>
    TextStyle(
      fontFamily: uthmaniFontFamily,
      fontFamilyFallback: const <String>[],
      fontSize: size,
      height: height,
    );
