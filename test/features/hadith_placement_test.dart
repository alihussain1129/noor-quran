import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_list_screen.dart';

HadithRow _r({int? book, int? hno, String? src}) =>
    HadithRow(id: '1', book: book, hno: hno, bookSource: src, ar: 'x');

void main() {
  test('placement labels say where the book number came from', () {
    expect(
      placementLabel(_r(book: 1, hno: 2, src: 'reference')),
      'Book 1, no. 2',
    );
    expect(placementLabel(_r(book: 1, src: 'reference')), 'Book 1');
    expect(
      placementLabel(_r(book: 6, src: 'range')),
      "Book 6 (derived from the source's book ranges)",
    );
    expect(placementLabel(_r()), 'Not placed in a book');
  });
}
