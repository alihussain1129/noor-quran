import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'scenery_theme.dart';

/// Background scenes drawn fully in code. No images, no licences, works offline.
enum SceneryKind {
  sunset,
  night,
  mountains,
  sea,
  mosque,
  emeraldHills(
    SceneTheme(
      'Emerald hills',
      Color(0xFF0B3D2E),
      Color(0xFF14614A),
      Color(0xFFD4AF37),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.78,
      bodyY: 0.2,
      light: false,
    ),
  ),
  navyNight(
    SceneTheme(
      'Navy night',
      Color(0xFF0B1426),
      Color(0xFF1B2B4D),
      Color(0xFFC9A227),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.74,
      bodyY: 0.18,
      light: false,
    ),
  ),
  charcoalRidge(
    SceneTheme(
      'Charcoal ridge',
      Color(0xFF121212),
      Color(0xFF2A2A2A),
      Color(0xFFD4AF37),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.26,
      bodyY: 0.16,
      light: false,
    ),
  ),
  ivoryDunes(
    SceneTheme(
      'Ivory dunes',
      Color(0xFFFBF5E6),
      Color(0xFFEADFC0),
      Color(0xFF8A6D1D),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.72,
      bodyY: 0.36,
      light: true,
    ),
  ),
  deepTealHills(
    SceneTheme(
      'Deep teal hills',
      Color(0xFF06302F),
      Color(0xFF0F6B63),
      Color(0xFFE0C068),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.7,
      bodyY: 0.2,
      light: false,
    ),
  ),
  plumNight(
    SceneTheme(
      'Midnight plum',
      Color(0xFF1B1030),
      Color(0xFF3C2466),
      Color(0xFFE8C27A),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.28,
      bodyY: 0.18,
      light: false,
    ),
  ),
  desertDunes(
    SceneTheme(
      'Desert dunes',
      Color(0xFF4A3220),
      Color(0xFFA9744A),
      Color(0xFFFFD98A),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.7,
      bodyY: 0.34,
      light: false,
    ),
  ),
  forestPines(
    SceneTheme(
      'Forest pines',
      Color(0xFF0F2A1A),
      Color(0xFF2F6B3F),
      Color(0xFFD9C16A),
      WallpaperSceneStyle.pines,
      SceneBody.moon,
      bodyX: 0.76,
      bodyY: 0.18,
      light: false,
    ),
  ),
  oceanWaves(
    SceneTheme(
      'Ocean waves',
      Color(0xFF062B4F),
      Color(0xFF0E7C9A),
      Color(0xFFFFE29A),
      WallpaperSceneStyle.waves,
      SceneBody.sun,
      bodyX: 0.3,
      bodyY: 0.42,
      light: false,
    ),
  ),
  roseDusk(
    SceneTheme(
      'Rose dusk',
      Color(0xFF3A1730),
      Color(0xFFB5546B),
      Color(0xFFFFD6A5),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.5,
      bodyY: 0.46,
      light: false,
    ),
  ),
  slateRidge(
    SceneTheme(
      'Slate ridge',
      Color(0xFF1D2733),
      Color(0xFF3E5266),
      Color(0xFFD8B65A),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.8,
      bodyY: 0.22,
      light: false,
    ),
  ),
  goldDunes(
    SceneTheme(
      'Charcoal gold dunes',
      Color(0xFF0D0D0D),
      Color(0xFF1F1A10),
      Color(0xFFC9A227),
      WallpaperSceneStyle.dunes,
      SceneBody.moon,
      bodyX: 0.3,
      bodyY: 0.18,
      light: false,
    ),
  ),
  burgundyDusk(
    SceneTheme(
      'Burgundy dusk',
      Color(0xFF3B0D1A),
      Color(0xFF7A1F3A),
      Color(0xFFE5C07B),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.7,
      bodyY: 0.48,
      light: false,
    ),
  ),
  emeraldPines(
    SceneTheme(
      'Emerald pines',
      Color(0xFF021F1A),
      Color(0xFF0A5A47),
      Color(0xFFE3C565),
      WallpaperSceneStyle.pines,
      SceneBody.moon,
      bodyX: 0.74,
      bodyY: 0.2,
      light: false,
    ),
  ),
  indigoNight(
    SceneTheme(
      'Indigo night',
      Color(0xFF14143A),
      Color(0xFF3A3F9A),
      Color(0xFFF1D48A),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.8,
      bodyY: 0.16,
      light: false,
    ),
  ),
  oliveDunes(
    SceneTheme(
      'Olive dunes',
      Color(0xFF2B2E12),
      Color(0xFF646B2A),
      Color(0xFFE6CF72),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.28,
      bodyY: 0.4,
      light: false,
    ),
  ),
  copperDunes(
    SceneTheme(
      'Copper dunes',
      Color(0xFF3A1A0E),
      Color(0xFF9C4F2A),
      Color(0xFFFFD08A),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.68,
      bodyY: 0.44,
      light: false,
    ),
  ),
  ivoryGreenHills(
    SceneTheme(
      'Ivory green hills',
      Color(0xFFF3F6EC),
      Color(0xFFD5E3C8),
      Color(0xFF6E7F2A),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.74,
      bodyY: 0.3,
      light: true,
    ),
  ),
  pearlWaves(
    SceneTheme(
      'Pearl blue waves',
      Color(0xFFEFF5FB),
      Color(0xFFC9DBEC),
      Color(0xFF8A6D1D),
      WallpaperSceneStyle.waves,
      SceneBody.sun,
      bodyX: 0.7,
      bodyY: 0.34,
      light: true,
    ),
  ),
  blushHills(
    SceneTheme(
      'Blush hills',
      Color(0xFFFBEFEF),
      Color(0xFFEBCFCF),
      Color(0xFF8A5A1D),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.3,
      bodyY: 0.32,
      light: true,
    ),
  ),
  mintPines(
    SceneTheme(
      'Mint pines',
      Color(0xFFEAF7F1),
      Color(0xFFBFE3D2),
      Color(0xFF8A6D1D),
      WallpaperSceneStyle.pines,
      SceneBody.sun,
      bodyX: 0.72,
      bodyY: 0.3,
      light: true,
    ),
  ),
  lavenderMoon(
    SceneTheme(
      'Lavender moon',
      Color(0xFFF3EFFB),
      Color(0xFFD8CCEE),
      Color(0xFF7A5C14),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.76,
      bodyY: 0.24,
      light: true,
    ),
  ),
  steelWaves(
    SceneTheme(
      'Steel blue waves',
      Color(0xFF0E2236),
      Color(0xFF2C5C86),
      Color(0xFFF0D58A),
      WallpaperSceneStyle.waves,
      SceneBody.moon,
      bodyX: 0.74,
      bodyY: 0.2,
      light: false,
    ),
  ),
  pineNight(
    SceneTheme(
      'Pine night',
      Color(0xFF0A2420),
      Color(0xFF1E5B4B),
      Color(0xFFD6B85A),
      WallpaperSceneStyle.pines,
      SceneBody.moon,
      bodyX: 0.3,
      bodyY: 0.18,
      light: false,
    ),
  ),
  duskOrange(
    SceneTheme(
      'Dusk orange',
      Color(0xFF2A1230),
      Color(0xFFC9622E),
      Color(0xFFFFE08F),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.5,
      bodyY: 0.5,
      light: false,
    ),
  ),
  cocoaDunes(
    SceneTheme(
      'Cocoa dunes',
      Color(0xFF2A1A14),
      Color(0xFF5C3A2A),
      Color(0xFFE0B86A),
      WallpaperSceneStyle.dunes,
      SceneBody.moon,
      bodyX: 0.72,
      bodyY: 0.2,
      light: false,
    ),
  ),
  tealSandDunes(
    SceneTheme(
      'Teal sand dunes',
      Color(0xFF0F3B3A),
      Color(0xFF4C8C84),
      Color(0xFFF0D58A),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.3,
      bodyY: 0.4,
      light: false,
    ),
  ),
  navyGoldHills(
    SceneTheme(
      'Navy gold hills',
      Color(0xFF0A1530),
      Color(0xFF22386B),
      Color(0xFFD9B54A),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.78,
      bodyY: 0.18,
      light: false,
    ),
  ),
  wineNight(
    SceneTheme(
      'Wine night',
      Color(0xFF2B0A22),
      Color(0xFF6A1E55),
      Color(0xFFF0CF88),
      WallpaperSceneStyle.hills,
      SceneBody.moon,
      bodyX: 0.26,
      bodyY: 0.2,
      light: false,
    ),
  ),
  graphiteWaves(
    SceneTheme(
      'Graphite waves',
      Color(0xFF171B24),
      Color(0xFF2B3A55),
      Color(0xFFD4B25C),
      WallpaperSceneStyle.waves,
      SceneBody.moon,
      bodyX: 0.7,
      bodyY: 0.22,
      light: false,
    ),
  ),
  jadePines(
    SceneTheme(
      'Jade pines',
      Color(0xFF0A2E26),
      Color(0xFF2E8B6E),
      Color(0xFFF3D77E),
      WallpaperSceneStyle.pines,
      SceneBody.moon,
      bodyX: 0.76,
      bodyY: 0.22,
      light: false,
    ),
  ),
  sandDunes(
    SceneTheme(
      'Light sand dunes',
      Color(0xFFF7EBD3),
      Color(0xFFDCC28E),
      Color(0xFF7A5A10),
      WallpaperSceneStyle.dunes,
      SceneBody.sun,
      bodyX: 0.7,
      bodyY: 0.34,
      light: true,
    ),
  ),
  skyHills(
    SceneTheme(
      'Light sky hills',
      Color(0xFFEAF4FF),
      Color(0xFF9FC8EE),
      Color(0xFF7A5A10),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.3,
      bodyY: 0.28,
      light: true,
    ),
  ),
  mossPines(
    SceneTheme(
      'Moss pines',
      Color(0xFF0F1F0F),
      Color(0xFF2E4A2A),
      Color(0xFFDDC066),
      WallpaperSceneStyle.pines,
      SceneBody.moon,
      bodyX: 0.72,
      bodyY: 0.18,
      light: false,
    ),
  ),
  royalWaves(
    SceneTheme(
      'Royal blue waves',
      Color(0xFF0B1F4D),
      Color(0xFF2457A6),
      Color(0xFFFFD98A),
      WallpaperSceneStyle.waves,
      SceneBody.moon,
      bodyX: 0.76,
      bodyY: 0.2,
      light: false,
    ),
  ),
  nabawiCanopies,
  ramadanLantern,
  mosqueArchInterior,
  camelCrescent,
  windowAtSunset,
  goldenCourtyard,
  starryDesert(
    SceneTheme(
      'Starry desert',
      Color(0xFF151B32),
      Color(0xFF6C493D),
      Color(0xFFFFD58A),
      WallpaperSceneStyle.dunes,
      SceneBody.moon,
      bodyX: 0.78,
      bodyY: 0.16,
      light: false,
    ),
  ),
  turquoiseCoast(
    SceneTheme(
      'Turquoise coast',
      Color(0xFF063B4A),
      Color(0xFF1B9A9A),
      Color(0xFFFFE2A3),
      WallpaperSceneStyle.waves,
      SceneBody.sun,
      bodyX: 0.28,
      bodyY: 0.36,
      light: false,
    ),
  ),
  dawnValley(
    SceneTheme(
      'Dawn valley',
      Color(0xFF4B536B),
      Color(0xFFE7A77A),
      Color(0xFFFFE6B5),
      WallpaperSceneStyle.hills,
      SceneBody.sun,
      bodyX: 0.52,
      bodyY: 0.42,
      light: false,
    ),
  ),
  oliveGrove(
    SceneTheme(
      'Olive grove',
      Color(0xFF26351D),
      Color(0xFF71804A),
      Color(0xFFE8D49A),
      WallpaperSceneStyle.pines,
      SceneBody.sun,
      bodyX: 0.72,
      bodyY: 0.3,
      light: false,
    ),
  ),
  moonlitDunes(
    SceneTheme(
      'Moonlit dunes',
      Color(0xFF101C36),
      Color(0xFF3E526D),
      Color(0xFFE6C98A),
      WallpaperSceneStyle.dunes,
      SceneBody.moon,
      bodyX: 0.3,
      bodyY: 0.18,
      light: false,
    ),
  ),
  sunsetMosque,
  quranLantern,
  floralMosque,
  moonlitWaterfront,
  minaretGarden,
  geometricSanctuary,
  pearlMosque(
    SceneTheme(
      'Pearl mosque',
      Color(0xFFE8E9E3),
      Color(0xFFB8C9C1),
      Color(0xFF92713A),
      WallpaperSceneStyle.courtyardColumns,
      SceneBody.sun,
      bodyX: 0.72,
      bodyY: 0.3,
      light: true,
    ),
  ),
  kaabaNight,
  nabawiGreenDome,
  geometricTileArch,
  ramadanCourtyard,
  ramadanSkyline,
  quranAtDawn,
  grandCourtyard,
  sacredArchway;

  const SceneryKind([this.theme]);

  final SceneTheme? theme;
}

extension SceneryKindLabel on SceneryKind {
  String get label => switch (this) {
    SceneryKind.sunset => 'Sunset',
    SceneryKind.night => 'Night sky',
    SceneryKind.mountains => 'Mountains',
    SceneryKind.sea => 'Sea',
    SceneryKind.mosque => 'Mosque',
    SceneryKind.nabawiCanopies => 'Nabawi canopy courtyard',
    SceneryKind.ramadanLantern => 'Ramadan lantern glow',
    SceneryKind.mosqueArchInterior => 'Mosque arch interior',
    SceneryKind.camelCrescent => 'Camel beneath the crescent',
    SceneryKind.windowAtSunset => 'Mosque through the window',
    SceneryKind.goldenCourtyard => 'Golden mosque courtyard',
    SceneryKind.sunsetMosque => 'Mosque at sunset',
    SceneryKind.quranLantern => 'Quran and lantern',
    SceneryKind.floralMosque => 'Floral mosque arch',
    SceneryKind.moonlitWaterfront => 'Moonlit mosque waterfront',
    SceneryKind.minaretGarden => 'Minaret garden',
    SceneryKind.geometricSanctuary => 'Geometric sanctuary',
    SceneryKind.kaabaNight => 'Kaaba beneath the night sky',
    SceneryKind.nabawiGreenDome => 'Green dome at dawn',
    SceneryKind.geometricTileArch => 'Blue geometric arch',
    SceneryKind.ramadanCourtyard => 'Ramadan courtyard lanterns',
    SceneryKind.ramadanSkyline => 'Ramadan skyline at night',
    SceneryKind.quranAtDawn => 'Quran at the first light',
    SceneryKind.grandCourtyard => 'Grand marble courtyard',
    SceneryKind.sacredArchway => 'Ornate sacred archway',
    _ => theme?.label ?? '',
  };
}

class SceneryPainter extends CustomPainter {
  const SceneryPainter(this.kind);

  final SceneryKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final theme = kind.theme ?? switch (kind) {
      SceneryKind.nabawiCanopies => const SceneTheme('Nabawi canopy courtyard', Color(0xFF5C3B36), Color(0xFFA85B2B), Color(0xFFFFD58A), WallpaperSceneStyle.umbrellaCourtyard, SceneBody.sun, bodyX: 0.16, bodyY: 0.36),
      SceneryKind.ramadanLantern => const SceneTheme('Ramadan lantern glow', Color(0xFF151B35), Color(0xFF4C2D3D), Color(0xFFFFC66E), WallpaperSceneStyle.lanternStillLife, SceneBody.moon),
      SceneryKind.mosqueArchInterior => const SceneTheme('Mosque arch interior', Color(0xFF081D2B), Color(0xFF1C5260), Color(0xFFE8BD72), WallpaperSceneStyle.mosqueArch, SceneBody.none),
      SceneryKind.camelCrescent => const SceneTheme('Camel beneath the crescent', Color(0xFF31294A), Color(0xFFB96D57), Color(0xFFFFD58A), WallpaperSceneStyle.camelSilhouette, SceneBody.moon, bodyX: 0.8, bodyY: 0.17),
      SceneryKind.windowAtSunset => const SceneTheme('Mosque through the window', Color(0xFF252B54), Color(0xFFB65F45), Color(0xFFFFD08A), WallpaperSceneStyle.windowMosque, SceneBody.sun, bodyX: 0.53, bodyY: 0.52),
      SceneryKind.goldenCourtyard => const SceneTheme('Golden mosque courtyard', Color(0xFF17253B), Color(0xFF94613E), Color(0xFFECCB87), WallpaperSceneStyle.courtyardColumns, SceneBody.none),
      SceneryKind.sunsetMosque => const SceneTheme('Mosque at sunset', Color(0xFF35244D), Color(0xFFE4774F), Color(0xFFFFD08A), WallpaperSceneStyle.mosqueWaterfront, SceneBody.sun, bodyX: 0.5, bodyY: 0.46),
      SceneryKind.quranLantern => const SceneTheme('Quran and lantern', Color(0xFF101827), Color(0xFF53331F), Color(0xFFFFC96D), WallpaperSceneStyle.quranStillLife, SceneBody.none),
      SceneryKind.floralMosque => const SceneTheme('Floral mosque arch', Color(0xFF27334A), Color(0xFFB76C70), Color(0xFFFFD9A0), WallpaperSceneStyle.floralMosqueArch, SceneBody.sun, bodyX: 0.5, bodyY: 0.36),
      SceneryKind.moonlitWaterfront => const SceneTheme('Moonlit mosque waterfront', Color(0xFF07172D), Color(0xFF174D66), Color(0xFFEBD49B), WallpaperSceneStyle.mosqueWaterfront, SceneBody.moon, bodyX: 0.78, bodyY: 0.16),
      SceneryKind.minaretGarden => const SceneTheme('Minaret garden', Color(0xFF23423A), Color(0xFFB28B65), Color(0xFFE9D19A), WallpaperSceneStyle.pines, SceneBody.sun, bodyX: 0.25, bodyY: 0.3),
      SceneryKind.geometricSanctuary => const SceneTheme('Geometric sanctuary', Color(0xFF102B3A), Color(0xFF276B68), Color(0xFFE5C27A), WallpaperSceneStyle.mosqueArch, SceneBody.none),
      SceneryKind.kaabaNight => const SceneTheme('Kaaba beneath the night sky', Color(0xFF08162C), Color(0xFF1B3551), Color(0xFFD9B65B), WallpaperSceneStyle.kaabaCourtyard, SceneBody.moon, bodyX: 0.78, bodyY: 0.16),
      SceneryKind.nabawiGreenDome => const SceneTheme('Green dome at dawn', Color(0xFF263B55), Color(0xFFB77D65), Color(0xFF4D9A70), WallpaperSceneStyle.nabawiDome, SceneBody.sun, bodyX: 0.2, bodyY: 0.32),
      SceneryKind.geometricTileArch => const SceneTheme('Blue geometric arch', Color(0xFF102A48), Color(0xFF246A83), Color(0xFFE2C47A), WallpaperSceneStyle.geometricTilework, SceneBody.none),
      SceneryKind.ramadanCourtyard => const SceneTheme('Ramadan courtyard lanterns', Color(0xFF111B36), Color(0xFF3D3154), Color(0xFFFFCB70), WallpaperSceneStyle.lanternCourtyard, SceneBody.moon),
      SceneryKind.ramadanSkyline => const SceneTheme('Ramadan skyline at night', Color(0xFF101A35), Color(0xFF51405B), Color(0xFFFFD58A), WallpaperSceneStyle.mosqueWaterfront, SceneBody.moon, bodyX: 0.76, bodyY: 0.16),
      SceneryKind.quranAtDawn => const SceneTheme('Quran at the first light', Color(0xFF34465C), Color(0xFFB77B60), Color(0xFFE8C98A), WallpaperSceneStyle.quranStillLife, SceneBody.sun, bodyX: 0.22, bodyY: 0.3),
      SceneryKind.grandCourtyard => const SceneTheme('Grand marble courtyard', Color(0xFF233C4A), Color(0xFF9A8066), Color(0xFFE8D3A4), WallpaperSceneStyle.courtyardColumns, SceneBody.sun, bodyX: 0.5, bodyY: 0.24, light: true),
      SceneryKind.sacredArchway => const SceneTheme('Ornate sacred archway', Color(0xFF0D263B), Color(0xFF276A70), Color(0xFFE7C77F), WallpaperSceneStyle.geometricTilework, SceneBody.none),
      _ => null,
    };
    if (theme != null) {
      paintSceneTheme(canvas, size, theme);
      return;
    }
    switch (kind) {
      case SceneryKind.sunset:
        _sunset(canvas, size);
      case SceneryKind.night:
        _night(canvas, size);
      case SceneryKind.mountains:
        _mountains(canvas, size);
      case SceneryKind.sea:
        _sea(canvas, size);
      case SceneryKind.mosque:
        _mosque(canvas, size);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(SceneryPainter old) => old.kind != kind;

  // ---------- helpers ----------

  void _sky(Canvas c, Size s, List<Color> colors, [List<double>? stops]) {
    final rect = Offset.zero & s;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      ).createShader(rect);
    c.drawRect(rect, paint);
  }

  void _stars(Canvas c, Size s, {int count = 90, double maxY = 0.6}) {
    final r = math.Random(7);
    final p = Paint();
    for (var i = 0; i < count; i++) {
      final x = r.nextDouble() * s.width;
      final y = r.nextDouble() * s.height * maxY;
      final radius = 0.8 + r.nextDouble() * 1.8;
      p.color = Colors.white.withValues(alpha: 0.35 + r.nextDouble() * 0.6);
      c.drawCircle(Offset(x, y), radius, p);
    }
  }

  void _glowCircle(Canvas c, Offset o, double radius, Color color) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.9);
    c.drawCircle(o, radius * 1.8, glow);
    c.drawCircle(o, radius, Paint()..color = color);
  }

  void _moon(Canvas c, Offset o, double radius) {
    _glowCircle(c, o, radius, const Color(0xFFF4EBD0));
    // crescent: cut a circle out of the moon with the sky colour
    final cut = Paint()..color = const Color(0xFF0B1B3A);
    c.drawCircle(o.translate(radius * 0.45, -radius * 0.1), radius * 0.92, cut);
  }

  void _ridge(
    Canvas c,
    Size s, {
    required double base,
    required double amp,
    required Color color,
    required double phase,
  }) {
    final path = Path()..moveTo(0, s.height);
    const steps = 56;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final v =
          0.55 * math.sin(t * math.pi * 2.2 + phase) +
          0.30 * math.sin(t * math.pi * 5.1 + phase * 2) +
          0.15 * math.sin(t * math.pi * 11 + phase * 3);
      path.lineTo(s.width * t, s.height * base - amp * s.height * v);
    }
    path
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  // ---------- scenes ----------

  void _sunset(Canvas c, Size s) {
    _sky(
      c,
      s,
      const [
        Color(0xFF2B1B4D),
        Color(0xFF8E3B6B),
        Color(0xFFE8704A),
        Color(0xFFFFC46B),
      ],
      const [0.0, 0.35, 0.7, 1.0],
    );
    _glowCircle(
      c,
      Offset(s.width * 0.5, s.height * 0.62),
      s.width * 0.14,
      const Color(0xFFFFE2A0),
    );
    _ridge(
      c,
      s,
      base: 0.76,
      amp: 0.05,
      color: const Color(0xFF5A2A5A),
      phase: 0.6,
    );
    _ridge(
      c,
      s,
      base: 0.84,
      amp: 0.05,
      color: const Color(0xFF2E1740),
      phase: 2.1,
    );
    _ridge(
      c,
      s,
      base: 0.92,
      amp: 0.04,
      color: const Color(0xFF160B26),
      phase: 4.0,
    );
  }

  void _night(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF050B1F), Color(0xFF0B1B3A), Color(0xFF173A66)]);
    _stars(c, s, count: 140, maxY: 0.8);
    _moon(c, Offset(s.width * 0.72, s.height * 0.2), s.width * 0.09);
    _ridge(
      c,
      s,
      base: 0.9,
      amp: 0.03,
      color: const Color(0xFF07101F),
      phase: 1.3,
    );
  }

  void _mountains(Canvas c, Size s) {
    _sky(c, s, const [Color(0xFF1E3C72), Color(0xFF5B8FC7), Color(0xFFCFE3F2)]);
    _glowCircle(
      c,
      Offset(s.width * 0.78, s.height * 0.18),
      s.width * 0.07,
      const Color(0xFFFFF3C4),
    );
    _ridge(
      c,
      s,
      base: 0.62,
      amp: 0.10,
      color: const Color(0xFF8FA9C4),
      phase: 0.3,
    );
    _ridge(
      c,
      s,
      base: 0.72,
      amp: 0.10,
      color: const Color(0xFF5B7A99),
      phase: 1.7,
    );
    _ridge(
      c,
      s,
      base: 0.82,
      amp: 0.08,
      color: const Color(0xFF34506E),
      phase: 3.2,
    );
    _ridge(
      c,
      s,
      base: 0.92,
      amp: 0.06,
      color: const Color(0xFF1B2F46),
      phase: 5.0,
    );
  }

  void _sea(Canvas c, Size s) {
    final horizon = s.height * 0.58;
    final sky = Rect.fromLTWH(0, 0, s.width, horizon);
    c.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14325C), Color(0xFFF2A65A), Color(0xFFFFD99A)],
          stops: [0.0, 0.75, 1.0],
        ).createShader(sky),
    );
    _glowCircle(
      c,
      Offset(s.width * 0.5, horizon - s.width * 0.04),
      s.width * 0.1,
      const Color(0xFFFFEBB8),
    );
    final water = Rect.fromLTRB(0, horizon, s.width, s.height);
    c.drawRect(
      water,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F6E8C), Color(0xFF0E3B5E), Color(0xFF071F36)],
        ).createShader(water),
    );
    // light path on the water
    final glint = Paint()
      ..color = const Color(0xFFFFE9B0).withValues(alpha: 0.5);
    final r = math.Random(3);
    for (var i = 0; i < 26; i++) {
      final y = horizon + 6 + i * (s.height - horizon) / 30;
      final w = s.width * (0.04 + i * 0.012) * (0.6 + r.nextDouble() * 0.7);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(s.width * 0.5, y),
            width: w,
            height: 3 + i * 0.12,
          ),
          const Radius.circular(3),
        ),
        glint,
      );
    }
  }

  void _mosque(Canvas c, Size s) {
    _sky(
      c,
      s,
      const [
        Color(0xFF071A2E),
        Color(0xFF0F3B52),
        Color(0xFF1F7A7A),
        Color(0xFFE9C88A),
      ],
      const [0.0, 0.45, 0.78, 1.0],
    );
    _stars(c, s, count: 70, maxY: 0.45);
    _moon(c, Offset(s.width * 0.8, s.height * 0.15), s.width * 0.06);

    final w = s.width;
    final gy = s.height * 0.8; // ground line
    final dark = Paint()..color = const Color(0xFF040C14);
    final cx = w * 0.5;

    // main hall and dome
    c.drawRect(
      Rect.fromLTRB(w * 0.28, gy - s.height * 0.07, w * 0.72, gy),
      dark,
    );
    final domeR = w * 0.17;
    final domeBase = gy - s.height * 0.07;
    c.drawPath(
      Path()
        ..moveTo(cx - domeR, domeBase)
        ..arcToPoint(
          Offset(cx + domeR, domeBase),
          radius: Radius.circular(domeR),
          clockwise: true,
        )
        ..close(),
      dark,
    );
    c.drawRect(
      Rect.fromLTWH(cx - 2, domeBase - domeR - w * 0.05, 4, w * 0.05),
      dark,
    );
    c.drawCircle(Offset(cx, domeBase - domeR - w * 0.055), 6, dark);

    // small side domes
    for (final dx in [-0.22, 0.22]) {
      final sx = cx + w * dx;
      final r = w * 0.065;
      c.drawPath(
        Path()
          ..moveTo(sx - r, domeBase)
          ..arcToPoint(
            Offset(sx + r, domeBase),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..close(),
        dark,
      );
    }

    // minarets
    for (final x in [w * 0.18, w * 0.82]) {
      final mw = w * 0.032;
      final top = gy - s.height * 0.3;
      c.drawRect(Rect.fromLTRB(x - mw, top, x + mw, gy), dark);
      c.drawRect(
        Rect.fromLTRB(x - mw * 1.8, top, x + mw * 1.8, top + s.height * 0.012),
        dark,
      );
      c.drawPath(
        Path()
          ..moveTo(x - mw * 1.3, top)
          ..lineTo(x, top - s.height * 0.07)
          ..lineTo(x + mw * 1.3, top)
          ..close(),
        dark,
      );
    }

    // ground
    c.drawRect(Rect.fromLTRB(0, gy, w, s.height), dark);
  }
}

/// Draws a scene to PNG bytes, ready to use as a wallpaper background.
Future<Uint8List> renderSceneryPng(
  SceneryKind kind, {
  int width = 1080,
  int height = 2400,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  SceneryPainter(kind).paint(canvas, Size(width.toDouble(), height.toDouble()));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) {
    throw StateError('Could not encode scenery image');
  }
  return data.buffer.asUint8List();
}
