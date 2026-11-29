import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/ayah_timeline.dart';

void main() {
  final t = AyahTimeline.tryCreate(const [
    AyahSpan(1, 6000, 10000),
    AyahSpan(2, 10000, 15000),
    AyahSpan(3, 16000, 20000),
  ])!;

  test('intro shows no ayah, even after a restart from a later ayah', () {
    expect(t.followAt(0, null), isNull);
    expect(t.followAt(3000, 3), isNull);
  });

  test('follows the recitation forward', () {
    expect(t.followAt(6000, null), 1);
    expect(t.followAt(10000, 1), 2);
    expect(t.followAt(17000, 2), 3);
  });

  test('a gap keeps the previous ayah instead of a false one', () {
    expect(t.followAt(15500, 2), 2);
  });

  test('after the last ayah the last one stays', () {
    expect(t.followAt(25000, 3), 3);
  });

  test('seeking backwards updates the ayah', () {
    expect(t.followAt(7000, 3), 1);
  });
}
