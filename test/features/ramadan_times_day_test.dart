import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/more/data/ramadan.dart';

void main() {
  test('before Ramadan the times are for its first day, not for today', () {
    final info = ramadanInfo(DateTime(2026, 11, 25));
    expect(info.isRamadan, isFalse);
    expect(info.timesDay, DateTime(2027, 2, 8));
  });

  test('during Ramadan the times are for today', () {
    final info = ramadanInfo(DateTime(2027, 2, 20, 15, 30));
    expect(info.isRamadan, isTrue);
    expect(info.dayNumber, 13);
    expect(info.timesDay, DateTime(2027, 2, 20));
  });
}
