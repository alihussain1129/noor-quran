import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/more/data/ramadan.dart';
import 'package:noor/features/wallpaper_studio/data/hijri.dart';

DateTime _firstOfRamadan(DateTime from, {int offset = 0}) {
  for (var i = 0; i < 800; i++) {
    final d = DateTime(from.year, from.month, from.day + i);
    final h = hijriFromGregorian(d, offsetDays: offset);
    if (h.month == 9 && h.day == 1) return d;
  }
  throw StateError('not found');
}

void main() {
  final first = _firstOfRamadan(DateTime(2027, 1, 1));

  test('on the first day it is Ramadan, day 1', () {
    final r = ramadanInfo(first);
    expect(r.isRamadan, isTrue);
    expect(r.dayNumber, 1);
    expect(r.start, first);
    expect(r.daysUntilStart, 0);
  });

  test('day number follows the date', () {
    final r = ramadanInfo(DateTime(first.year, first.month, first.day + 4));
    expect(r.dayNumber, 5);
    expect(r.start, first);
    expect(r.daysLeft, r.length - 5);
  });

  test('the day before, it is not Ramadan and it is 1 day away', () {
    final r = ramadanInfo(DateTime(first.year, first.month, first.day - 1));
    expect(r.isRamadan, isFalse);
    expect(r.dayNumber, isNull);
    expect(r.daysLeft, isNull);
    expect(r.daysUntilStart, 1);
    expect(r.start, first);
  });

  test('length is 29 or 30 and Eid is the first of Shawwal', () {
    final r = ramadanInfo(first);
    expect(r.length, anyOf(29, 30));
    final eid = hijriFromGregorian(r.eid);
    expect(eid.month, 10);
    expect(eid.day, 1);
    final last = hijriFromGregorian(r.lastDay);
    expect(last.month, 9);
  });

  test('the last day is still Ramadan and the next day is not', () {
    final r = ramadanInfo(first);
    expect(ramadanInfo(r.lastDay).isRamadan, isTrue);
    expect(ramadanInfo(r.lastDay).dayNumber, r.length);
    final after = ramadanInfo(r.eid);
    expect(after.isRamadan, isFalse);
    expect(after.start.isAfter(r.eid), isTrue);
  });

  test('after Ramadan the next one is about a year away', () {
    final r = ramadanInfo(DateTime(first.year, first.month, first.day + 60));
    expect(r.isRamadan, isFalse);
    expect(r.daysUntilStart, inInclusiveRange(290, 360));
  });

  test('the moon-sighting offset moves the start by one day', () {
    final base = ramadanInfo(DateTime(2027, 1, 1));
    final plus = ramadanInfo(DateTime(2027, 1, 1), offsetDays: 1);
    final minus = ramadanInfo(DateTime(2027, 1, 1), offsetDays: -1);
    expect(plus.start, _firstOfRamadan(DateTime(2027, 1, 1), offset: 1));
    expect(minus.start, _firstOfRamadan(DateTime(2027, 1, 1), offset: -1));
    expect(base.start.difference(plus.start).inDays.abs(), 1);
    expect(base.start.difference(minus.start).inDays.abs(), 1);
  });

  test('time of day and daylight-saving shifts do not change the day', () {
    final a = ramadanInfo(DateTime(first.year, first.month, first.day, 0, 5));
    final b = ramadanInfo(DateTime(first.year, first.month, first.day, 23, 55));
    expect(a.dayNumber, 1);
    expect(b.dayNumber, 1);
  });
}
