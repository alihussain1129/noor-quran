import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';

Map<String, dynamic> _arb(String lang) =>
    jsonDecode(File('lib/core/localization/app_$lang.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> m) =>
    m.keys.where((k) => !k.startsWith('@')).toSet();

Set<String> _placeholders(String s) =>
    RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  final en = _arb('en');

  for (final lang in ['ar', 'ur']) {
    final other = _arb(lang);

    test('$lang has exactly the English keys', () {
      expect(_keys(other), _keys(en));
    });

    test('$lang keeps the same placeholders as English', () {
      for (final k in _keys(en)) {
        expect(
          _placeholders(other[k] as String),
          _placeholders(en[k] as String),
          reason: '$lang / $k',
        );
      }
    });

    test('$lang has no empty strings', () {
      for (final k in _keys(other)) {
        expect((other[k] as String).trim(), isNotEmpty, reason: '$lang / $k');
      }
    });
  }

  test('Arabic and Urdu reader strings are really translated', () {
    final e = lookupAppLocalizations(const Locale('en'));
    final a = lookupAppLocalizations(const Locale('ar'));
    final u = lookupAppLocalizations(const Locale('ur'));
    expect(e.readerPlay, 'Play');
    expect(a.readerPlay, isNot('Play'));
    expect(u.readerPlay, isNot('Play'));
    expect(e.readerBookmarkAyah(5), 'Bookmark ayah 5');
    expect(u.readerBookmarkAyah(5), contains('5'));
  });
}
