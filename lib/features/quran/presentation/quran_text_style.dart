import 'package:flutter/material.dart';

import '../../../core/content/script_editions.dart';
import '../../../core/fonts/indopak_font_loader.dart';

/// Tanzil Uthmani text is shown in the bundled Uthmani font only.
const uthmaniFontFamily = 'KFGQPCUthmanicHafs';

TextStyle uthmaniQuranStyle({required double size, required double height}) =>
    TextStyle(
      fontFamily: uthmaniFontFamily,
      fontFamilyFallback: const <String>[],
      fontSize: size,
      height: height,
    );

TextStyle quranTextStyle({
  required String editionId,
  required double size,
  required double height,
}) {
  if (editionId == qfIndopakEditionId) {
    return indopakQuranStyle(size: size, height: height);
  }
  return uthmaniQuranStyle(size: size, height: height);
}
