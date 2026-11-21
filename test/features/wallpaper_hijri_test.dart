import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/hijri.dart';

void main() {
  test('Gregorian proleptic epoch maps to 1 Muharram 1 AH', () {
    expect(julianDayNumber(622, 7, 19), 1948440);
    expect(hijriFromGregorian(DateTime(622, 7, 19)), const HijriDate(1, 1, 1));
  });

  test('1 January 2000 is 24 Ramadan 1420 (tabular)', () {
    final h = hijriFromGregorian(DateTime(2000, 1, 1));
    expect((h.year, h.month, h.day), (1420, 9, 24));
    expect(h.monthName, 'Ramadan');
  });

  test('offset moves the date by one day either way and is clamped', () {
    final base = hijriFromGregorian(DateTime(2000, 1, 1));
    expect(
      hijriFromGregorian(DateTime(2000, 1, 1), offsetDays: 1).day,
      base.day + 1,
    );
    expect(
      hijriFromGregorian(DateTime(2000, 1, 1), offsetDays: -1).day,
      base.day - 1,
    );
    expect(
      hijriFromGregorian(DateTime(2000, 1, 1), offsetDays: 9),
      hijriFromGregorian(DateTime(2000, 1, 1), offsetDays: 1),
    );
  });

  test('every day for 40 years is valid and advances by one day', () {
    var prev = hijriFromGregorian(DateTime(2000, 1, 1));
    var d = DateTime(2000, 1, 2);
    final end = DateTime(2040, 1, 1);
    while (d.isBefore(end)) {
      final h = hijriFromGregorian(d);
      expect(h.month, inInclusiveRange(1, 12));
      expect(h.day, inInclusiveRange(1, 30));
      final sameMonth = h.year == prev.year && h.month == prev.month;
      if (sameMonth) {
        expect(h.day, prev.day + 1);
      } else {
        expect(h.day, 1);
        expect(prev.day, inInclusiveRange(29, 30));
      }
      prev = h;
      d = DateTime(d.year, d.month, d.day + 1);
    }
  });

  test('month names line up in both languages', () {
    expect(hijriMonthNames.length, 12);
    expect(hijriMonthNamesAr.length, 12);
  });
}
