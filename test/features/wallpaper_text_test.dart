import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_text.dart';

String t(int s, int a, String stored, [String? b = 'BISM']) =>
    wallpaperAyahText(surah: s, ayah: a, stored: stored, bismillah: b);

void main() {
  test('removes the exact Bismillah prefix from the first ayah', () {
    expect(t(2, 1, 'BISM rest'), 'rest');
  });
  test('keeps Al-Fatihah and At-Tawbah untouched', () {
    expect(t(1, 1, 'BISM'), 'BISM');
    expect(t(9, 1, 'BISM rest'), 'BISM rest');
  });
  test('keeps other ayahs untouched', () {
    expect(t(2, 2, 'BISM rest'), 'BISM rest');
  });
  test('keeps stored text when the prefix does not match exactly', () {
    expect(t(2, 1, 'OTHER rest'), 'OTHER rest');
    expect(t(2, 1, 'BISM rest', null), 'BISM rest');
  });
  test('never returns an empty string', () {
    expect(t(2, 1, 'BISM'), 'BISM');
  });
}
