import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/live_destination.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';
import 'package:noor/features/wallpaper_studio/presentation/live_destination_sheet.dart';

const _android13 = LiveWallpaperTargets(
  sdk: 33,
  perScreenKnown: false,
  home: false,
  lock: null,
);

LiveWallpaperTargets _after({
  required int sdk,
  required bool per,
  required bool home,
  bool? lock,
}) =>
    LiveWallpaperTargets(sdk: sdk, perScreenKnown: per, home: home, lock: lock);

void main() {
  group('support decision', () {
    test('Android 13: home and both go through the system dialog', () {
      expect(
        liveSupportFor(LiveDestination.homeOnly, _android13),
        LiveSupport.viaSystemDialog,
      );
      expect(
        liveSupportFor(LiveDestination.both, _android13),
        LiveSupport.viaSystemDialog,
      );
    });

    test('Android 13: live lock-only is not available', () {
      expect(
        liveSupportFor(LiveDestination.lockOnly, _android13),
        LiveSupport.staticFallbackOnly,
      );
    });

    test('per-screen Android: lock-only goes through the system dialog', () {
      final t = _after(sdk: 35, per: true, home: false, lock: false);
      expect(
        liveSupportFor(LiveDestination.lockOnly, t),
        LiveSupport.viaSystemDialog,
      );
    });

    test('dialog row names match Samsung wording', () {
      expect(systemDialogChoice(LiveDestination.homeOnly), 'Home screen');
      expect(
        systemDialogChoice(LiveDestination.both),
        'Home screen and lock screen',
      );
    });
  });

  group('verification on Android 13 (no per-screen data)', () {
    test('cancelled preview is reported as not applied', () {
      final o = verifyLiveOutcome(
        LiveDestination.both,
        _after(sdk: 33, per: false, home: false),
      );
      expect(o.kind, LiveOutcomeKind.notApplied);
    });

    test('both requested: home confirmed, lock honestly unknown', () {
      final o = verifyLiveOutcome(
        LiveDestination.both,
        _after(sdk: 33, per: false, home: true),
      );
      expect(o.kind, LiveOutcomeKind.homeConfirmedLockUnknown);
      expect(o.message, contains('cannot report the lock screen'));
    });

    test('home only: home confirmed, never claims lock', () {
      final o = verifyLiveOutcome(
        LiveDestination.homeOnly,
        _after(sdk: 33, per: false, home: true),
      );
      expect(o.kind, LiveOutcomeKind.homeConfirmedLockUnknown);
    });

    test('lock-only can never be reported as applied here', () {
      final o = verifyLiveOutcome(
        LiveDestination.lockOnly,
        _after(sdk: 33, per: false, home: true),
      );
      expect(o.kind, LiveOutcomeKind.notApplied);
    });
  });

  group('verification with per-screen data', () {
    test('both confirmed', () {
      final o = verifyLiveOutcome(
        LiveDestination.both,
        _after(sdk: 35, per: true, home: true, lock: true),
      );
      expect(o.kind, LiveOutcomeKind.confirmed);
    });

    test('both requested but only home applied is partial', () {
      final o = verifyLiveOutcome(
        LiveDestination.both,
        _after(sdk: 35, per: true, home: true, lock: false),
      );
      expect(o.kind, LiveOutcomeKind.partial);
    });

    test('home only confirmed when lock is not live', () {
      final o = verifyLiveOutcome(
        LiveDestination.homeOnly,
        _after(sdk: 35, per: true, home: true, lock: false),
      );
      expect(o.kind, LiveOutcomeKind.confirmed);
    });

    test('lock only confirmed', () {
      final o = verifyLiveOutcome(
        LiveDestination.lockOnly,
        _after(sdk: 35, per: true, home: false, lock: true),
      );
      expect(o.kind, LiveOutcomeKind.confirmed);
    });

    test('nothing live anywhere is not applied', () {
      final o = verifyLiveOutcome(
        LiveDestination.both,
        _after(sdk: 35, per: true, home: false, lock: false),
      );
      expect(o.kind, LiveOutcomeKind.notApplied);
    });
  });

  group('destination sheet', () {
    Future<void> openSheet(
      WidgetTester tester,
      LiveWallpaperTargets targets,
      void Function(LiveDestination?) onResult,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async => onResult(
                    await showLiveDestinationSheet(context, targets),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows all three choices and returns the selection', (
      tester,
    ) async {
      LiveDestination? picked;
      await openSheet(tester, _android13, (r) => picked = r);
      expect(find.text('Lock screen only'), findsOneWidget);
      expect(find.text('Home screen only'), findsOneWidget);
      expect(find.text('Lock screen and home screen'), findsOneWidget);

      await tester.tap(find.text('Home screen only'));
      await tester.pump();
      await tester.ensureVisible(find.text('Open Android preview'));
      await tester.tap(find.text('Open Android preview'));
      await tester.pumpAndSettle();
      expect(picked, LiveDestination.homeOnly);
    });

    testWidgets('lock-only on Android 13 explains the limit', (tester) async {
      LiveDestination? picked;
      await openSheet(tester, _android13, (r) => picked = r);
      await tester.tap(find.text('Lock screen only'));
      await tester.pump();
      expect(find.text('Set static lock image'), findsOneWidget);
      expect(find.text('Open Android preview'), findsNothing);
      expect(find.textContaining('static lock-screen image only'), findsOneWidget);
      expect(find.textContaining('home screen will remain unchanged'), findsOneWidget);
      await tester.ensureVisible(find.text('Set static lock image'));
      await tester.tap(find.text('Set static lock image'));
      await tester.pumpAndSettle();
      expect(picked, LiveDestination.lockOnly);
    });
  });
}
