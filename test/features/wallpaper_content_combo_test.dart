import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/content_layer.dart';

const _ar = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';
const _tr = 'Translation text for the test.';
const _tf = 'پہلا جملہ۔ دوسرا جملہ۔ تیسرا جملہ۔';

Future<Uint8List> _render({
  String? arabic,
  String? translation,
  String? tafseer,
  String? tafseerLabel,
  String? tafseerNote,
  void Function(String code)? onNotice,
}) => renderContentLayerPng(
  width: 1080,
  height: 2340,
  arabic: arabic,
  translation: translation,
  tafseer: tafseer,
  tafseerLabel: tafseerLabel,
  tafseerNote: tafseerNote,
  reference: 'Al-Baqarah 2:255',
  color: Colors.white,
  onNotice: onNotice,
);

void _expectPng(Uint8List b) {
  expect(b.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  final d = ByteData.sublistView(b, 16, 24);
  expect(d.getUint32(0), 1080);
  expect(d.getUint32(4), 2340);
}

void main() {
  group('tafseerFitCandidates', () {
    test('empty text gives no candidates', () {
      expect(tafseerFitCandidates('   '), isEmpty);
    });

    test('longest first, whole sentences only, ellipsis when shortened', () {
      expect(tafseerFitCandidates('a. b. c.'), ['a. b. c.', 'a. b. …', 'a. …']);
    });

    test('a single sentence is never cut', () {
      expect(tafseerFitCandidates('only one'), ['only one']);
    });
  });

  group('content combinations render a valid PNG', () {
    final cases = <String, Map<String, String?>>{
      'Arabic only': {'arabic': _ar},
      'Arabic + Tarjuma': {'arabic': _ar, 'translation': _tr},
      'Arabic + Tafseer': {'arabic': _ar, 'tafseer': _tf},
      'Arabic + Tarjuma + Tafseer': {
        'arabic': _ar,
        'translation': _tr,
        'tafseer': _tf,
        'tafseerLabel': 'Test Tafseer',
      },
      'Tarjuma + Tafseer without Arabic': {'translation': _tr, 'tafseer': _tf},
    };
    cases.forEach((name, c) {
      testWidgets(name, (tester) async {
        await tester.runAsync(() async {
          final png = await _render(
            arabic: c['arabic'],
            translation: c['translation'],
            tafseer: c['tafseer'],
            tafseerLabel: c['tafseerLabel'],
          );
          _expectPng(png);
        });
      });
    });

    testWidgets('coverage note alone renders', (tester) async {
      await tester.runAsync(() async {
        final png = await _render(
          arabic: _ar,
          translation: _tr,
          tafseerNote: 'Covered by the Tafseer of Ayah 1.',
        );
        _expectPng(png);
      });
    });
  });

  group('long Tafseer', () {
    testWidgets('never crashes and only reports known notice codes', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final notices = <String>[];
        final png = await _render(
          arabic: _ar,
          translation: _tr,
          tafseer: List.filled(400, 'یہ ایک جملہ ہے۔').join(' '),
          onNotice: notices.add,
        );
        _expectPng(png);
        for (final n in notices) {
          expect(['tafseer-trimmed', 'tafseer-omitted'], contains(n));
        }
      });
    });
  });

  testWidgets('Arabic that cannot fit throws instead of being cut', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await expectLater(
        _render(arabic: 'word ' * 3000),
        throwsA(isA<StateError>()),
      );
    });
  });
}
