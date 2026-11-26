import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';

void main() {
  test('book 0 and number 0 are shown as not placed', () {
    final r = HadithRow.fromMap({'id': '299', 'book': 0, 'hno': 0, 'ar': 'x'});
    expect(r.book, isNull);
    expect(r.hno, isNull);
  });

  test('real placement is kept', () {
    final r = HadithRow.fromMap({'id': '1', 'book': 3, 'hno': 4, 'ar': 'x'});
    expect(r.book, 3);
    expect(r.hno, 4);
  });
}
