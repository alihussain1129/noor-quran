import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Flutter cannot list an asset conditionally, so the only way to keep the
/// Sa'di pack out of the APK is to keep it out of assets/ until the owner has
/// recorded a complete licence review.
void main() {
  const sourceId = 'quranenc_urdu_saadi_ur';

  bool ownerCleared() {
    final f = File('assets/content/reviews/$sourceId.json');
    if (!f.existsSync()) return false;
    try {
      final m = jsonDecode(f.readAsStringSync());
      return m is Map &&
          m['ownerPersonallyReviewed'] == true &&
          m['acceptTerms'] == true &&
          m['redistributionAllowed'] == true &&
          m['offlineStorageAllowed'] == true;
    } catch (_) {
      return false;
    }
  }

  test('no Sa\'di content is under assets/ without an owner review', () {
    if (ownerCleared()) return;
    final stray = Directory('assets')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path)
        .where((path) => !path.startsWith('assets/content/reviews/'))
        .where((path) {
          final lower = path.toLowerCase();
          return lower.contains('saadi') ||
              (lower.startsWith('assets/content/tafseer') &&
                  !lower.endsWith('.gitkeep'));
        })
        .toList();
    expect(stray, isEmpty);
  });
}
