import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_mini_player.dart';

void main() {
  test('formats minutes and seconds', () {
    expect(formatClock(const Duration(seconds: 12)), '00:12');
    expect(formatClock(const Duration(seconds: 45)), '00:45');
    expect(formatClock(const Duration(minutes: 35, seconds: 37)), '35:37');
  });

  test('formats hours and clamps negatives', () {
    expect(
      formatClock(const Duration(hours: 2, minutes: 5, seconds: 9)),
      '2:05:09',
    );
    expect(formatClock(const Duration(seconds: -4)), '00:00');
  });
}
