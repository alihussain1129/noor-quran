import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/localization/generated/app_localizations.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/quran/data/tafseer_inline.dart';
import 'package:noor/features/quran/data/translation_settings.dart';
import 'package:noor/features/quran/data/translation_providers.dart';
import 'package:noor/features/quran/data/translation_repository.dart';
import 'package:noor/features/quran/presentation/reader_content_switches.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([Map<String, Object> v = const {}]) async {
  SharedPreferences.setMockInitialValues(v);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

Future<ProviderContainer> _containerWithTranslations({
  required bool installed,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      translationPacksProvider.overrideWith(
        (ref) async => installed
            ? const [
                TranslationPack(
                  id: 'test.translation',
                  sourceId: 'test.source',
                  language: 'en',
                  isRtl: false,
                  title: 'Test translation',
                  translator: 'Test translator',
                ),
              ]
            : const [],
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('defaults: Tarjuma ON, Tafseer OFF', () async {
    final c = await _container();
    expect(c.read(tarjumaVisibleProvider), true);
    expect(c.read(tafseerInlineProvider).enabled, false);
  });

  test('all four combinations work independently', () async {
    final c = await _container();
    for (final tj in [true, false]) {
      for (final tf in [true, false]) {
        await c.read(tarjumaVisibleProvider.notifier).set(tj);
        await c.read(tafseerInlineProvider.notifier).setEnabled(tf);
        expect(c.read(tarjumaVisibleProvider), tj);
        expect(c.read(tafseerInlineProvider).enabled, tf);
      }
    }
  });

  test('turning Tafseer off keeps Tarjuma, and the reverse', () async {
    final c = await _container();
    await c.read(tarjumaVisibleProvider.notifier).set(true);
    await c.read(tafseerInlineProvider.notifier).setEnabled(true);
    await c.read(tafseerInlineProvider.notifier).setEnabled(false);
    expect(c.read(tarjumaVisibleProvider), true);
    await c.read(tafseerInlineProvider.notifier).setEnabled(true);
    await c.read(tarjumaVisibleProvider.notifier).set(false);
    expect(c.read(tafseerInlineProvider).enabled, true);
  });

  test('both switches and the edition persist across restart', () async {
    final c1 = await _container();
    await c1.read(tarjumaVisibleProvider.notifier).set(false);
    await c1.read(tafseerInlineProvider.notifier).setEnabled(true);
    await c1.read(tafseerInlineProvider.notifier).setPack('some.pack');
    final prefs = await SharedPreferences.getInstance();
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(tarjumaVisibleProvider), false);
    expect(c2.read(tafseerInlineProvider).enabled, true);
    expect(c2.read(tafseerInlineProvider).packId, 'some.pack');
  });

  test('Tarjuma OFF leaves per-pack and English preferences alone', () async {
    final c = await _container({'reader.show_english': true});
    await c.read(tarjumaVisibleProvider.notifier).set(false);
    expect(c.read(showEnglishProvider), true);
    expect(c.read(hiddenTranslationsProvider), isEmpty);
  });

  testWidgets('hides Tarjuma when no translation pack is installed', (
    tester,
  ) async {
    final c = await _containerWithTranslations(installed: false);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ReaderContentSwitches(
              accent: Colors.green,
              text: Colors.black,
              muted: Colors.grey,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tarjuma-switch')), findsNothing);
    expect(find.byKey(const Key('tafseer-switch')), findsOneWidget);
  });

  testWidgets('tapping each pill changes only its own switch', (t) async {
    final c = await _containerWithTranslations(installed: true);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ReaderContentSwitches(
              accent: Colors.green,
              text: Colors.black,
              muted: Colors.grey,
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(const Key('tafseer-switch')));
    await t.pump();
    expect(c.read(tafseerInlineProvider).enabled, true);
    expect(c.read(tarjumaVisibleProvider), true);
    await t.tap(find.byKey(const Key('tarjuma-switch')));
    await t.pump();
    expect(c.read(tarjumaVisibleProvider), false);
    expect(c.read(tafseerInlineProvider).enabled, true);
  });
}
