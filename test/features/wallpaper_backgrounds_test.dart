import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_backgrounds.dart';
import 'package:noor/features/wallpaper_studio/presentation/scenery_painter.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('there are 62 backgrounds', () {
    expect(wallpaperBackgrounds, hasLength(62));
  });

  test('the original 9 keep their exact order and values', () {
    const tops = [
      0xFF0B3D2E,
      0xFF0B1426,
      0xFF121212,
      0xFFFBF5E6,
      0xFF2B1B4D,
      0xFF050B1F,
      0xFF1E3C72,
      0xFF14325C,
      0xFF071A2E,
    ];
    final kinds = [
      null,
      null,
      null,
      null,
      SceneryKind.sunset,
      SceneryKind.night,
      SceneryKind.mountains,
      SceneryKind.sea,
      SceneryKind.mosque,
    ];
    for (var i = 0; i < 9; i++) {
      expect(wallpaperBackgrounds[i].top.toARGB32(), tops[i], reason: 'top $i');
      if (kinds[i] == null) {
        expect(wallpaperBackgrounds[i].scenery, isNotNull, reason: 'scene $i');
      } else {
        expect(wallpaperBackgrounds[i].scenery, kinds[i], reason: 'scene $i');
      }
    }
  });

  test('the new cinematic Islamic scenes are part of the built-in rotation', () {
    expect(wallpaperBackgrounds.skip(40).map((b) => b.scenery), containsAll([
      SceneryKind.nabawiCanopies, SceneryKind.ramadanLantern,
      SceneryKind.mosqueArchInterior, SceneryKind.camelCrescent,
      SceneryKind.windowAtSunset, SceneryKind.goldenCourtyard,
      SceneryKind.starryDesert, SceneryKind.turquoiseCoast,
      SceneryKind.dawnValley, SceneryKind.oliveGrove,
      SceneryKind.moonlitDunes, SceneryKind.pearlMosque,
      SceneryKind.sunsetMosque, SceneryKind.quranLantern,
      SceneryKind.floralMosque, SceneryKind.moonlitWaterfront,
      SceneryKind.minaretGarden, SceneryKind.geometricSanctuary,
      SceneryKind.kaabaNight, SceneryKind.nabawiGreenDome,
      SceneryKind.geometricTileArch, SceneryKind.ramadanCourtyard,
    ]));
  });

  test('every background has a scene', () {
    for (var i = 0; i < wallpaperBackgrounds.length; i++) {
      expect(wallpaperBackgrounds[i].scenery, isNotNull, reason: 'scene $i');
    }
  });

  test('ids map to positions and unknown ids are rejected', () {
    expect(backgroundIdFor(0), 'gradient:0');
    expect(backgroundIndexFor('gradient:61'), 61);
    expect(backgroundIndexFor('gradient:62'), isNull);
    expect(backgroundIndexFor('gradient:-1'), isNull);
    expect(backgroundIndexFor('file:/x.png'), isNull);
    expect(backgroundIndexFor('gradient:abc'), isNull);
  });

  test('new backgrounds keep text readable on both gradient colours', () {
    for (var i = 9; i < wallpaperBackgrounds.length; i++) {
      final b = wallpaperBackgrounds[i];
      expect(
        _contrast(b.text, b.top),
        greaterThanOrEqualTo(3.0),
        reason: 'top $i',
      );
      expect(
        _contrast(b.text, b.bottom),
        greaterThanOrEqualTo(3.0),
        reason: 'bottom $i',
      );
    }
  });
}
