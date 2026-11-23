import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_layer.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_library.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_wallpaper_snapshot.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_publisher.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

// Synthetic fixtures only. None of this is real hadith content.
const _arText = 'نص تجريبي للاختبار\n';
const _urText = 'اردو تجرباتی متن  ';
const _enText = 'Synthetic English text.\n';

HadithLibrary _library({required bool terms}) {
  final lib = HadithLibrary.parse(
    jsonEncode({
      'v': 1,
      'source': 'synthetic test fixture',
      'termsChecked': terms,
      'items': [
        {
          'id': 't1',
          'reference': 'Test Ref 1',
          'ar': {
            'text': _arText,
            'grade': 'Ar grade',
            'attribution': 'Ar attribution',
          },
          'ur': {
            'text': _urText,
            'grade': 'Ur grade',
            'attribution': 'Ur attribution',
          },
          'en': {
            'text': _enText,
            'grade': 'En grade',
            'attribution': 'En attribution',
          },
        },
        {
          'id': 't2',
          'reference': 'Test Ref 2',
          'en': {
            'text': _enText,
            'grade': 'En grade 2',
            'attribution': 'En attribution 2',
          },
        },
      ],
    }),
  );
  return lib!;
}

Map<String, Object?> _snapshot(Map<String, Object?>? content) => {
  'v': 1,
  'settings': <String, Object?>{},
  'ayah': {
    'surah': 1,
    'ayah': 1,
    'arabic': 'x',
    'reference': '1:1',
    'translation': null,
    'translationLang': 'urdu',
  },
  'content': content,
};

Map<String, Object?> _content({String? translation, String? arabic}) => {
  'v': 1,
  'kind': 'hadith',
  'id': 't1',
  'arabic': arabic,
  'translation': translation,
  'translationLang': 'english',
  'reference': 'Test Ref 1',
  'grade': 'Test grade',
  'attribution': 'Test attribution',
};

bool _isPng(Uint8List b) =>
    b.length > 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('hadith content', () {
    test('text is kept exactly, grade comes from the shown translation', () {
      final c = hadithContentFromLibrary(
        library: _library(terms: true),
        id: 't1',
        lang: TranslationLang.urdu,
        showArabic: true,
        showTranslation: true,
      )!;
      expect(c['kind'], 'hadith');
      expect(c['id'], 't1');
      expect(c['arabic'], _arText);
      expect(c['translation'], _urText);
      expect(c['translationLang'], 'urdu');
      expect(c['reference'], 'Test Ref 1');
      expect(c['grade'], 'Ur grade');
      expect(c['attribution'], 'Ur attribution');
    });

    test('unverified terms give nothing', () {
      expect(
        hadithContentFromLibrary(
          library: _library(terms: false),
          id: 't1',
          lang: TranslationLang.english,
          showArabic: false,
          showTranslation: true,
        ),
        isNull,
      );
    });

    test('missing requested parts are rejected, not dropped', () {
      final lib = _library(terms: true);
      expect(
        hadithContentFromLibrary(
          library: lib,
          id: 't2',
          lang: TranslationLang.english,
          showArabic: true,
          showTranslation: true,
        ),
        isNull,
      );
      expect(
        hadithContentFromLibrary(
          library: lib,
          id: 't2',
          lang: TranslationLang.urdu,
          showArabic: false,
          showTranslation: true,
        ),
        isNull,
      );
      expect(
        hadithContentFromLibrary(
          library: lib,
          id: 't1',
          lang: TranslationLang.english,
          showArabic: false,
          showTranslation: false,
        ),
        isNull,
      );
      expect(
        hadithContentFromLibrary(
          library: lib,
          id: 'nope',
          lang: TranslationLang.english,
          showArabic: false,
          showTranslation: true,
        ),
        isNull,
      );
    });

    test('translation only has no arabic', () {
      final c = hadithContentFromLibrary(
        library: _library(terms: true),
        id: 't2',
        lang: TranslationLang.english,
        showArabic: false,
        showTranslation: true,
      )!;
      expect(c['arabic'], isNull);
      expect(c['translation'], _enText);
      expect(c['grade'], 'En grade 2');
    });

    test('withHadithContent clears ayah and keeps the rest', () {
      final out = withHadithContent(
        {
          'v': 1,
          'dateKey': 'k',
          'ayah': {'a': 1},
        },
        {'kind': 'hadith'},
      );
      expect(out['ayah'], isNull);
      expect(out['dateKey'], 'k');
      expect((out['content']! as Map)['kind'], 'hadith');
    });
  });

  group('hadith layer', () {
    testWidgets('arabic + urdu, arabic + english, translation only', (
      tester,
    ) async {
      final a = await tester.runAsync(
        () => renderHadithLayerPng(
          width: 360,
          height: 800,
          arabic: 'نص تجريبي',
          translation: 'اردو تجرباتی',
          urdu: true,
          reference: 'Ref',
          grade: 'Grade',
          attribution: 'Attr',
          color: const Color(0xFFFFFFFF),
        ),
      );
      final b = await tester.runAsync(
        () => renderHadithLayerPng(
          width: 1080,
          height: 2400,
          arabic: 'نص تجريبي',
          translation: 'Short english.',
          reference: 'Ref',
          grade: 'Grade',
          attribution: 'Attr',
          color: const Color(0xFFFFFFFF),
          shadow: false,
        ),
      );
      final c = await tester.runAsync(
        () => renderHadithLayerPng(
          width: 360,
          height: 640,
          translation: 'Short english.',
          reference: 'Ref',
          grade: 'Grade',
          attribution: 'Attr',
          color: const Color(0xFFFFFFFF),
        ),
      );
      expect(_isPng(a!), isTrue);
      expect(_isPng(b!), isTrue);
      expect(_isPng(c!), isTrue);
    });

    testWidgets('text that cannot fit throws', (tester) async {
      final long = List.filled(3000, 'word').join(' ');
      await tester.runAsync(() async {
        await expectLater(
          renderHadithLayerPng(
            width: 360,
            height: 800,
            translation: long,
            reference: 'Ref',
            grade: 'Grade',
            attribution: 'Attr',
            color: const Color(0xFFFFFFFF),
          ),
          throwsA(isA<HadithLayerException>()),
        );
      });
    });

    testWidgets('missing parts throw', (tester) async {
      await tester.runAsync(() async {
        await expectLater(
          renderHadithLayerPng(
            width: 360,
            height: 800,
            reference: 'Ref',
            grade: 'Grade',
            attribution: 'Attr',
            color: const Color(0xFFFFFFFF),
          ),
          throwsA(isA<HadithLayerException>()),
        );
        await expectLater(
          renderHadithLayerPng(
            width: 360,
            height: 800,
            translation: 'x',
            reference: ' ',
            grade: 'Grade',
            attribution: 'Attr',
            color: const Color(0xFFFFFFFF),
          ),
          throwsA(isA<HadithLayerException>()),
        );
      });
    });

    test('font names match the ones registered in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(hadithArabicFont, 'NotoNaskhArabic');
      expect(hadithUrduFont, 'NotoNastaliqUrdu');
      expect(hadithEnglishFont, 'Manrope');
      for (final f in [hadithArabicFont, hadithUrduFont, hadithEnglishFont]) {
        expect(pubspec, contains('family: $f'));
      }
    });
  });

  group('hadith publisher', () {
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(liveWallpaperChannelName),
            (call) async {
              calls.add(call);
              return true;
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(liveWallpaperChannelName),
            null,
          );
    });

    testWidgets('sends the hadith, a PNG layer, and no ayah', (tester) async {
      final ok = await tester.runAsync(
        () => publishLiveContent(
          snapshot: _snapshot(
            _content(translation: 'Short english.', arabic: 'نص تجريبي'),
          ),
          width: 360,
          height: 800,
        ),
      );
      expect(ok, isTrue);
      expect(calls, hasLength(1));
      expect(calls.single.method, 'saveContent');
      final args = calls.single.arguments as Map;
      expect(_isPng(args['layer'] as Uint8List), isTrue);
      final sent = jsonDecode(args['json'] as String) as Map;
      expect(sent['ayah'], isNull);
      expect((sent['content'] as Map)['kind'], 'hadith');
      expect((sent['content'] as Map)['translation'], 'Short english.');
    });

    testWidgets('a hadith that cannot be drawn sends nothing', (tester) async {
      final ok = await tester.runAsync(
        () => publishLiveContent(
          snapshot: _snapshot(
            _content(translation: List.filled(3000, 'word').join(' ')),
          ),
          width: 360,
          height: 800,
        ),
      );
      expect(ok, isFalse);
      expect(calls, isEmpty);
    });

    testWidgets('invalid content sends nothing', (tester) async {
      final badKind = {..._content(translation: 'x'), 'kind': 'other'};
      final noGrade = {..._content(translation: 'x'), 'grade': null};
      for (final c in [badKind, noGrade]) {
        final ok = await tester.runAsync(
          () => publishLiveContent(
            snapshot: _snapshot(c),
            width: 360,
            height: 800,
          ),
        );
        expect(ok, isFalse);
      }
      expect(calls, isEmpty);
    });
  });
}
