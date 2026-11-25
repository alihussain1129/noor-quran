import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/app.dart';
import 'package:noor/core/content/content_models.dart';
import 'package:noor/core/content/content_providers.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

// All names are fake on purpose.
RegistryEntry _entry(
  String id,
  String category,
  VerificationStatus status, {
  bool? allowed,
}) => RegistryEntry(
  source: ContentSource(id: id, name: 'Source $id', category: category),
  licence: ContentLicence(
    id: 'l$id',
    sourceId: id,
    status: status,
    redistributionAllowed: allowed,
    offlineStorageAllowed: allowed,
  ),
);

void main() {
  testWidgets('only uncleared translation packs get the release label', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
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
            (ref) async => [
              _entry('a', 'translation', VerificationStatus.licencePending),
              _entry(
                'b',
                'translation',
                VerificationStatus.verified,
                allowed: true,
              ),
              _entry('c', 'quran_text', VerificationStatus.licencePending),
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

    expect(find.text('Source a'), findsOneWidget);
    expect(find.text('Source b'), findsOneWidget);
    expect(find.text('Source c'), findsOneWidget);
    expect(
      find.text('Reported non-commercial. Not cleared for release.'),
      findsOneWidget,
    );
  });
}
