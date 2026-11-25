import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/app.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_providers.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('More opens the sources screen with licence status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({'onboarding.completed': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          contentRegistryProvider.overrideWith(
            (ref) async => const [
              RegistryEntry(
                source: ContentSource(
                  id: 'x',
                  name: 'Test Source',
                  url: 'https://example.org',
                  category: 'quran_text',
                ),
                licence: ContentLicence(
                  id: 'l',
                  sourceId: 'x',
                  status: VerificationStatus.licencePending,
                ),
              ),
            ],
          ),
        ],
        child: const NoorApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Content sources & licences'));
    await tester.pumpAndSettle();

    expect(find.text('Test Source'), findsOneWidget);
    expect(find.text('Licence pending'), findsOneWidget);
    expect(find.text('Not cleared for bundling'), findsOneWidget);
  });
}
