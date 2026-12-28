import 'package:flutter/material.dart';

import '../presentation/scenery_painter.dart';

/// One built-in wallpaper background. Its id is 'gradient:N', so the
/// order of [wallpaperBackgrounds] is part of what users have saved: only ever
/// add new entries at the end.
class WallpaperBackground {
  const WallpaperBackground(
    this.top,
    this.bottom,
    this.text,
    this.accent, [
    this.scenery,
  ]);

  final Color top;
  final Color bottom;
  final Color text;
  final Color accent;
  final SceneryKind? scenery;
}

String backgroundIdFor(int index) => 'gradient:$index';

/// The position for a built-in id, or null if the id is not a valid built-in.
int? backgroundIndexFor(String id) {
  if (!id.startsWith('gradient:')) return null;
  final i = int.tryParse(id.substring('gradient:'.length));
  if (i == null || i < 0 || i >= wallpaperBackgrounds.length) return null;
  return i;
}

const wallpaperBackgrounds = <WallpaperBackground>[
  // 0-8: the original backgrounds. Do not reorder or edit.
  WallpaperBackground(
    Color(0xFF0B3D2E),
    Color(0xFF14614A),
    Color(0xFFF5EBD0),
    Color(0xFFD4AF37),
    SceneryKind.emeraldHills,
  ),
  WallpaperBackground(
    Color(0xFF0B1426),
    Color(0xFF1B2B4D),
    Color(0xFFEAF0FF),
    Color(0xFFC9A227),
    SceneryKind.navyNight,
  ),
  WallpaperBackground(
    Color(0xFF121212),
    Color(0xFF2A2A2A),
    Color(0xFFF2F2F2),
    Color(0xFFD4AF37),
    SceneryKind.charcoalRidge,
  ),
  WallpaperBackground(
    Color(0xFFFBF5E6),
    Color(0xFFEADFC0),
    Color(0xFF1F2A24),
    Color(0xFF8A6D1D),
    SceneryKind.ivoryDunes,
  ),
  WallpaperBackground(
    Color(0xFF2B1B4D),
    Color(0xFFE8704A),
    Color(0xFFF5EBD0),
    Color(0xFFFFD98A),
    SceneryKind.sunset,
  ),
  WallpaperBackground(
    Color(0xFF050B1F),
    Color(0xFF173A66),
    Color(0xFFEAF0FF),
    Color(0xFFE9C88A),
    SceneryKind.night,
  ),
  WallpaperBackground(
    Color(0xFF1E3C72),
    Color(0xFFCFE3F2),
    Color(0xFFF5F8FF),
    Color(0xFFFFE9A8),
    SceneryKind.mountains,
  ),
  WallpaperBackground(
    Color(0xFF14325C),
    Color(0xFF071F36),
    Color(0xFFFFF4DC),
    Color(0xFFFFD99A),
    SceneryKind.sea,
  ),
  WallpaperBackground(
    Color(0xFF071A2E),
    Color(0xFF1F7A7A),
    Color(0xFFF5EBD0),
    Color(0xFFE9C88A),
    SceneryKind.mosque,
  ),
  // 9-39: added later, always at the end.
  WallpaperBackground(
    Color(0xFF06302F),
    Color(0xFF0F6B63),
    Color(0xFFF2F7F4),
    Color(0xFFE0C068),
    SceneryKind.deepTealHills,
  ), // deep teal
  WallpaperBackground(
    Color(0xFF1B1030),
    Color(0xFF3C2466),
    Color(0xFFF3EEFF),
    Color(0xFFE8C27A),
    SceneryKind.plumNight,
  ), // midnight plum
  WallpaperBackground(
    Color(0xFF4A3220),
    Color(0xFFA9744A),
    Color(0xFFFFF3E0),
    Color(0xFFFFD98A),
    SceneryKind.desertDunes,
  ), // desert
  WallpaperBackground(
    Color(0xFF0F2A1A),
    Color(0xFF2F6B3F),
    Color(0xFFEAF5E6),
    Color(0xFFD9C16A),
    SceneryKind.forestPines,
  ), // forest
  WallpaperBackground(
    Color(0xFF062B4F),
    Color(0xFF0E7C9A),
    Color(0xFFEAF8FF),
    Color(0xFFFFE29A),
    SceneryKind.oceanWaves,
  ), // ocean
  WallpaperBackground(
    Color(0xFF3A1730),
    Color(0xFFB5546B),
    Color(0xFFFFF0F2),
    Color(0xFFFFD6A5),
    SceneryKind.roseDusk,
  ), // rose dusk
  WallpaperBackground(
    Color(0xFF1D2733),
    Color(0xFF3E5266),
    Color(0xFFEEF3F8),
    Color(0xFFD8B65A),
    SceneryKind.slateRidge,
  ), // slate
  WallpaperBackground(
    Color(0xFF0D0D0D),
    Color(0xFF1F1A10),
    Color(0xFFF7F1E1),
    Color(0xFFC9A227),
    SceneryKind.goldDunes,
  ), // charcoal gold
  WallpaperBackground(
    Color(0xFF3B0D1A),
    Color(0xFF7A1F3A),
    Color(0xFFFBEFE6),
    Color(0xFFE5C07B),
    SceneryKind.burgundyDusk,
  ), // burgundy
  WallpaperBackground(
    Color(0xFF021F1A),
    Color(0xFF0A5A47),
    Color(0xFFE8F7EF),
    Color(0xFFE3C565),
    SceneryKind.emeraldPines,
  ), // emerald night
  WallpaperBackground(
    Color(0xFF14143A),
    Color(0xFF3A3F9A),
    Color(0xFFECEEFF),
    Color(0xFFF1D48A),
    SceneryKind.indigoNight,
  ), // indigo
  WallpaperBackground(
    Color(0xFF2B2E12),
    Color(0xFF646B2A),
    Color(0xFFF6F5E3),
    Color(0xFFE6CF72),
    SceneryKind.oliveDunes,
  ), // olive
  WallpaperBackground(
    Color(0xFF3A1A0E),
    Color(0xFF9C4F2A),
    Color(0xFFFFF1E6),
    Color(0xFFFFD08A),
    SceneryKind.copperDunes,
  ), // copper
  WallpaperBackground(
    Color(0xFFF3F6EC),
    Color(0xFFD5E3C8),
    Color(0xFF1B2B22),
    Color(0xFF6E7F2A),
    SceneryKind.ivoryGreenHills,
  ), // ivory green
  WallpaperBackground(
    Color(0xFFEFF5FB),
    Color(0xFFC9DBEC),
    Color(0xFF14263A),
    Color(0xFF8A6D1D),
    SceneryKind.pearlWaves,
  ), // pearl blue
  WallpaperBackground(
    Color(0xFFFBEFEF),
    Color(0xFFEBCFCF),
    Color(0xFF3A1F24),
    Color(0xFF8A5A1D),
    SceneryKind.blushHills,
  ), // blush
  WallpaperBackground(
    Color(0xFFEAF7F1),
    Color(0xFFBFE3D2),
    Color(0xFF12302A),
    Color(0xFF8A6D1D),
    SceneryKind.mintPines,
  ), // mint
  WallpaperBackground(
    Color(0xFFF3EFFB),
    Color(0xFFD8CCEE),
    Color(0xFF2A1F44),
    Color(0xFF7A5C14),
    SceneryKind.lavenderMoon,
  ), // lavender
  WallpaperBackground(
    Color(0xFF0E2236),
    Color(0xFF2C5C86),
    Color(0xFFEAF3FB),
    Color(0xFFF0D58A),
    SceneryKind.steelWaves,
  ), // steel blue
  WallpaperBackground(
    Color(0xFF0A2420),
    Color(0xFF1E5B4B),
    Color(0xFFE9F6F0),
    Color(0xFFD6B85A),
    SceneryKind.pineNight,
  ), // pine
  WallpaperBackground(
    Color(0xFF2A1230),
    Color(0xFFC9622E),
    Color(0xFFFFF4E6),
    Color(0xFFFFE08F),
    SceneryKind.duskOrange,
  ), // dusk orange
  WallpaperBackground(
    Color(0xFF2A1A14),
    Color(0xFF5C3A2A),
    Color(0xFFF8EDE3),
    Color(0xFFE0B86A),
    SceneryKind.cocoaDunes,
  ), // cocoa
  WallpaperBackground(
    Color(0xFF0F3B3A),
    Color(0xFF4C8C84),
    Color(0xFFF4FBF8),
    Color(0xFFF0D58A),
    SceneryKind.tealSandDunes,
  ), // teal sand
  WallpaperBackground(
    Color(0xFF0A1530),
    Color(0xFF22386B),
    Color(0xFFF0F3FF),
    Color(0xFFD9B54A),
    SceneryKind.navyGoldHills,
  ), // navy gold
  WallpaperBackground(
    Color(0xFF2B0A22),
    Color(0xFF6A1E55),
    Color(0xFFFBEAF5),
    Color(0xFFF0CF88),
    SceneryKind.wineNight,
  ), // wine
  WallpaperBackground(
    Color(0xFF171B24),
    Color(0xFF2B3A55),
    Color(0xFFEDF1F8),
    Color(0xFFD4B25C),
    SceneryKind.graphiteWaves,
  ), // graphite blue
  WallpaperBackground(
    Color(0xFF0A2E26),
    Color(0xFF2E8B6E),
    Color(0xFFEAFBF4),
    Color(0xFFF3D77E),
    SceneryKind.jadePines,
  ), // jade
  WallpaperBackground(
    Color(0xFFF7EBD3),
    Color(0xFFDCC28E),
    Color(0xFF2B2112),
    Color(0xFF7A5A10),
    SceneryKind.sandDunes,
  ), // light sand
  WallpaperBackground(
    Color(0xFFEAF4FF),
    Color(0xFF9FC8EE),
    Color(0xFF10253D),
    Color(0xFF7A5A10),
    SceneryKind.skyHills,
  ), // light sky
  WallpaperBackground(
    Color(0xFF0F1F0F),
    Color(0xFF2E4A2A),
    Color(0xFFEEF6E8),
    Color(0xFFDDC066),
    SceneryKind.mossPines,
  ), // moss
  WallpaperBackground(
    Color(0xFF0B1F4D),
    Color(0xFF2457A6),
    Color(0xFFEAF1FF),
    Color(0xFFFFD98A),
    SceneryKind.royalWaves,
  ), // royal blue

  WallpaperBackground(Color(0xFF5C3B36), Color(0xFFA85B2B), Color(0xFFFFF2DE), Color(0xFFFFD58A), SceneryKind.nabawiCanopies),
  WallpaperBackground(Color(0xFF151B35), Color(0xFF4C2D3D), Color(0xFFFFF0D8), Color(0xFFFFC66E), SceneryKind.ramadanLantern),
  WallpaperBackground(Color(0xFF081D2B), Color(0xFF1C5260), Color(0xFFFFF1D8), Color(0xFFE8BD72), SceneryKind.mosqueArchInterior),
  WallpaperBackground(Color(0xFF31294A), Color(0xFFB96D57), Color(0xFFFFF0DD), Color(0xFFFFD58A), SceneryKind.camelCrescent),
  WallpaperBackground(Color(0xFF252B54), Color(0xFFB65F45), Color(0xFFFFF0DD), Color(0xFFFFD08A), SceneryKind.windowAtSunset),
  WallpaperBackground(Color(0xFF17253B), Color(0xFF94613E), Color(0xFFFFF0D8), Color(0xFFECCB87), SceneryKind.goldenCourtyard),
  // 46-51: additional automatic scenes; keep all saved gradient ids stable.
  WallpaperBackground(Color(0xFF151B32), Color(0xFF6C493D), Color(0xFFFFF4E6), Color(0xFFFFD58A), SceneryKind.starryDesert),
  WallpaperBackground(Color(0xFF063B4A), Color(0xFF1B9A9A), Color(0xFFFFF4E6), Color(0xFFFFE2A3), SceneryKind.turquoiseCoast),
  WallpaperBackground(Color(0xFF4B536B), Color(0xFF8C5B54), Color(0xFFFFF4E6), Color(0xFFFFE6B5), SceneryKind.dawnValley),
  WallpaperBackground(Color(0xFF26351D), Color(0xFF71804A), Color(0xFFFFF4E6), Color(0xFFE8D49A), SceneryKind.oliveGrove),
  WallpaperBackground(Color(0xFF101C36), Color(0xFF3E526D), Color(0xFFFFF4E6), Color(0xFFE6C98A), SceneryKind.moonlitDunes),
  WallpaperBackground(Color(0xFFE8E9E3), Color(0xFFB8C9C1), Color(0xFF24332D), Color(0xFF92713A), SceneryKind.pearlMosque),


  // 52-57: cinematic Islamic scenes inspired by the user's visual references.
  WallpaperBackground(Color(0xFF35244D), Color(0xFFB54D3C), Color(0xFFFFF0DD), Color(0xFFFFD08A), SceneryKind.sunsetMosque),
  WallpaperBackground(Color(0xFF101827), Color(0xFF53331F), Color(0xFFFFF0D8), Color(0xFFFFC96D), SceneryKind.quranLantern),
  WallpaperBackground(Color(0xFF27334A), Color(0xFFB76C70), Color(0xFFFFF0E8), Color(0xFFFFD9A0), SceneryKind.floralMosque),
  WallpaperBackground(Color(0xFF07172D), Color(0xFF174D66), Color(0xFFFFF1D8), Color(0xFFEBD49B), SceneryKind.moonlitWaterfront),
  WallpaperBackground(Color(0xFF23423A), Color(0xFF806044), Color(0xFFFFF2DE), Color(0xFFE9D19A), SceneryKind.minaretGarden),
  WallpaperBackground(Color(0xFF102B3A), Color(0xFF276B68), Color(0xFFFFF1D8), Color(0xFFE5C27A), SceneryKind.geometricSanctuary),
  // 58-61: additional sacred-architecture and Ramadan designs.
  WallpaperBackground(Color(0xFF08162C), Color(0xFF1B3551), Color(0xFFFFF2D9), Color(0xFFD9B65B), SceneryKind.kaabaNight),
  WallpaperBackground(Color(0xFF263B55), Color(0xFFB77D65), Color(0xFFFFF2E4), Color(0xFF4D9A70), SceneryKind.nabawiGreenDome),
  WallpaperBackground(Color(0xFF102A48), Color(0xFF246A83), Color(0xFFFFF3DC), Color(0xFFE2C47A), SceneryKind.geometricTileArch),
  WallpaperBackground(Color(0xFF111B36), Color(0xFF3D3154), Color(0xFFFFF1D9), Color(0xFFFFCB70), SceneryKind.ramadanCourtyard),

  // New scenes are appended so saved gradient:N wallpaper IDs never change.
  WallpaperBackground(Color(0xFF101A35), Color(0xFF51405B), Color(0xFFFFF2DE), Color(0xFFFFD58A), SceneryKind.ramadanSkyline),
  WallpaperBackground(Color(0xFF34465C), Color(0xFFB77B60), Color(0xFFFFF2E4), Color(0xFFE8C98A), SceneryKind.quranAtDawn),
  WallpaperBackground(Color(0xFF233C4A), Color(0xFF9A8066), Color(0xFF24332D), Color(0xFFE8D3A4), SceneryKind.grandCourtyard),
  WallpaperBackground(Color(0xFF0D263B), Color(0xFF276A70), Color(0xFFFFF3DC), Color(0xFFE7C77F), SceneryKind.sacredArchway),
];
