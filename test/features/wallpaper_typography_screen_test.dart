import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_engine.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings_store.dart';
import 'package:noor/features/wallpaper_studio/presentation/wallpaper_typography_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('text-size slider previews while dragging and saves on release', (
    tester,
  ) async {
    final root = await Directory.systemTemp.createTemp('noor-typography-');
    addTearDown(() => root.delete(recursive: true));
    SharedPreferences.setMockInitialValues({kAutoRootKey: root.path});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: WallpaperTypographyScreen()),
      ),
    );

    final slider = find.byType(Slider).first;
    await tester.ensureVisible(slider);
    await tester.pump(const Duration(milliseconds: 300));
    final before = container.read(wallpaperSettingsProvider).typography.clock.scale;

    await tester.drag(slider, const Offset(110, 0));
    await tester.pump(const Duration(milliseconds: 300));

    final after = container.read(wallpaperSettingsProvider).typography.clock.scale;
    expect(after, greaterThan(before));
    expect(
      container.read(wallpaperSettingsStoreProvider).load().typography.clock.scale,
      after,
      reason: 'The final slider value must be persisted after the drag ends.',
    );
  });

  testWidgets('letter-spacing slider previews and persists its final value', (
    tester,
  ) async {
    final root = await Directory.systemTemp.createTemp('noor-typography-');
    addTearDown(() => root.delete(recursive: true));
    SharedPreferences.setMockInitialValues({kAutoRootKey: root.path});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: WallpaperTypographyScreen()),
      ),
    );

    final sliders = find.byType(Slider);
    final slider = sliders.at(1);
    await tester.ensureVisible(slider);
    await tester.pump(const Duration(milliseconds: 300));
    final before = container.read(wallpaperSettingsProvider).typography.clock.letterSpacing;

    await tester.drag(slider, const Offset(110, 0));
    await tester.pump(const Duration(milliseconds: 300));

    final after = container.read(wallpaperSettingsProvider).typography.clock.letterSpacing;
    expect(after, greaterThan(before));
    expect(
      container.read(wallpaperSettingsStoreProvider).load().typography.clock.letterSpacing,
      after,
    );
  });
}
