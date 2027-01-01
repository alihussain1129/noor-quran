import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'wallpaper_renderer.dart';
import 'wallpaper_image_renderer.dart';
import 'wallpaper_settings.dart' show TextPanel, WallpaperAlign;
import 'wallpaper_typography.dart';

/// Candidate Tafseer texts, longest first. Each shorter one keeps whole
/// sentences only and ends with an ellipsis. The text is never cut inside a
/// sentence and never reworded.
List<String> tafseerFitCandidates(String text) {
  final t = text.trim();
  if (t.isEmpty) return const [];
  final sentences = t
      .split(RegExp(r'(?<=[۔.!?؟])\s+'))
      .where((s) => s.trim().isNotEmpty)
      .toList();
  final out = <String>[t];
  for (var n = sentences.length - 1; n >= 1; n--) {
    out.add('${sentences.take(n).join(' ')} …');
  }
  return out;
}

/// Keeps text readable on the panel that is actually drawn behind it.
/// A dark translucent panel always needs light text; a cream panel uses the
/// matching dark green. Other panels retain the wallpaper-adaptive colour.
Color wallpaperContentForegroundColor(
  Color adaptiveColor,
  TextPanel panel, {
  bool preserveRequestedColor = false,
}) {
  if (preserveRequestedColor) return adaptiveColor;
  return switch (panel) {
      TextPanel.dark => Colors.white,
      TextPanel.cream => const Color(0xFF123D2F),
      TextPanel.none || TextPanel.subtle => adaptiveColor,
    };
}

class _Item {
  const _Item(this.p, this.gap, {this.rule = false, this.customColor = false});
  final TextPainter p;
  final double gap;
  final bool rule;
  final bool customColor;
}

double _itemsHeight(List<_Item> items) =>
    items.fold<double>(0, (s, i) => s + i.gap + i.p.height);

/// A transparent screen-sized image with the text of one wallpaper: Arabic,
/// translation, optional Tafseer, then the reference (and the grade and credit
/// for hadith).
///
/// The Arabic and the translation are never shortened or reworded. If they
/// cannot fit legibly this throws. Tafseer is shrunk first and then reduced
/// to whole sentences. [onNotice] gets 'tafseer-trimmed' or 'tafseer-omitted'.
Future<Uint8List> renderContentLayerPng({
  required int width,
  required int height,
  String? arabic,
  bool arabicIsQuran = true,
  String? translation,
  bool urdu = false,
  required String reference,
  WallpaperTextStyle referenceStyle = const WallpaperTextStyle(),
  bool referenceIsArabic = false,
  String? note,
  String? credit,
  required Color color,
  Color? arabicColor,
  Color? translationColor,
  bool shadow = true,
  double shadowStrength = 0.6,
  String? tafseer,
  String? tafseerLabel,
  String? tafseerNote,
  bool tafseerRtl = true,
  String tafseerFont = 'NotoNastaliqUrdu',
  double arabicScale = 1.0,
  double translationScale = 1.0,
  double tafseerScale = 1.0,
  double arabicSpacing = 1.0,
  double translationSpacing = 1.0,
  double tafseerSpacing = 1.0,
  double contentSpacing = 1.0,
  WallpaperAlign align = WallpaperAlign.center,
  TextPanel panel = TextPanel.none,
  Uint8List? backgroundPng,
  double backgroundOverlayOpacity = 0,
  bool adaptTextColor = true,
  bool preserveRequestedColor = false,
  bool customColorAyah = true,
  bool customColorTranslation = true,
  bool customColorReference = true,
  void Function(String code)? onNotice,
}) async {
  final ar = arabic;
  final hasArabic = ar != null && ar.trim().isNotEmpty;
  final tr = translation?.trim();
  final hasTranslation = tr != null && tr.isNotEmpty;
  final nt = note?.trim();
  final cr = credit?.trim();
  final tf = tafseer?.trim();
  final hasTafseer = tf != null && tf.isNotEmpty;
  final tl = tafseerLabel?.trim();
  final tn = tafseerNote?.trim();
  final hasTafseerNote = tn != null && tn.isNotEmpty;
  if (!hasArabic && !hasTranslation && !hasTafseer && !hasTafseerNote) {
    throw ArgumentError('There is no text to draw.');
  }
  if (hasArabic && arabicIsQuran) await ensureWallpaperFont();

  final w = width.toDouble();
  final h = height.toDouble();
  final k = w / 360;
  final tall = hasTafseer || hasTafseerNote;
  final band = Rect.fromLTRB(
    28 * k,
    h * (tall ? 0.30 : 0.34),
    w - 28 * k,
    h * (tall ? 0.74 : 0.70),
  );
  final pad = panel == TextPanel.none ? 0.0 : 16 * k;
  final textWidth = band.width - 2 * pad;
  final avail = band.height - 2 * pad;
  final c = wallpaperContentForegroundColor(
    color,
    panel,
    preserveRequestedColor: preserveRequestedColor,
  );
  final useShadow = shadow && panel != TextPanel.cream;
  final halo = adaptiveWallpaperShadowColor(c);
  final shadows = useShadow
      ? <Shadow>[
          Shadow(
            color: halo.withValues(alpha: shadowStrength.clamp(0, 1)),
            blurRadius: 6 * k,
            offset: Offset(0, 2 * k),
          ),
        ]
      : const <Shadow>[];
  final ta = switch (align) {
    WallpaperAlign.start => TextAlign.start,
    WallpaperAlign.center => TextAlign.center,
    WallpaperAlign.end => TextAlign.end,
  };

  TextPainter layout(String text, TextStyle style, TextDirection dir) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: dir,
        textAlign: ta,
      )..layout(minWidth: textWidth, maxWidth: textWidth);

  List<_Item>? attempt(double scale, String? tfText) {
    final items = <_Item>[];
    final gap = 10 * k * contentSpacing;
    void add(TextPainter p, {double? g, bool rule = false, bool customColor = false}) {
      items.add(
        _Item(
          p,
          items.isEmpty ? 0 : (g ?? gap),
          rule: rule && items.isNotEmpty,
          customColor: customColor,
        ),
      );
    }

    final both = hasArabic && hasTranslation;
    if (ar != null && hasArabic) {
      add(
        layout(
          ar,
          TextStyle(
            fontFamily: arabicIsQuran ? wallpaperFontFamily : 'NotoNaskhArabic',
            fontFamilyFallback: arabicIsQuran ? const <String>[] : null,
            fontSize: (both ? 22 : 26) * k * scale * arabicScale,
            height: 2.0 * arabicSpacing,
            color: arabicColor ?? c,
            shadows: shadows,
          ),
          TextDirection.rtl,
        ),
        customColor: (arabicColor != null) || (preserveRequestedColor && customColorAyah),
      );
    }
    if (tr != null && hasTranslation) {
      final base = urdu ? (hasArabic ? 16.0 : 20.0) : (hasArabic ? 14.0 : 18.0);
      add(
        layout(
          tr,
          TextStyle(
            fontFamily: urdu ? 'NotoNastaliqUrdu' : 'Manrope',
            fontSize: base * k * scale * translationScale,
            height: (urdu ? 2.0 : 1.5) * translationSpacing,
            color: (translationColor ?? c).withValues(alpha: 0.95),
            shadows: shadows,
          ),
          urdu ? TextDirection.rtl : TextDirection.ltr,
        ),
        customColor: (translationColor != null) || (preserveRequestedColor && customColorTranslation),
      );
    }
    if (tfText != null || hasTafseerNote) {
      final tdir = tafseerRtl ? TextDirection.rtl : TextDirection.ltr;
      final tfHeight = tafseerRtl ? 2.0 : 1.5;
      var sectionStart = true;
      void addTf(TextPainter p) {
        add(
          p,
          g: sectionStart ? 18 * k * contentSpacing : null,
          rule: sectionStart,
          customColor: preserveRequestedColor && customColorAyah,
        );
        sectionStart = false;
      }

      if (tl != null && tl.isNotEmpty) {
        addTf(
          layout(
            tl,
            TextStyle(
              fontFamily: tafseerFont,
              fontSize: 10 * k * scale,
              height: tfHeight,
              color: c.withValues(alpha: 0.7),
              shadows: shadows,
            ),
            tdir,
          ),
        );
      }
      if (tfText != null) {
        addTf(
          layout(
            tfText,
            TextStyle(
              fontFamily: tafseerFont,
              fontSize: (tafseerRtl ? 14 : 12) * k * scale * tafseerScale,
              height: tfHeight * tafseerSpacing,
              color: c.withValues(alpha: 0.9),
              shadows: shadows,
            ),
            tdir,
          ),
        );
      }
      if (tn != null && hasTafseerNote) {
        addTf(
          layout(
            tn,
            TextStyle(
              fontFamily: tafseerFont,
              fontSize: 11 * k * scale,
              height: tfHeight,
              color: c.withValues(alpha: 0.75),
              shadows: shadows,
            ),
            tdir,
          ),
        );
      }
    }
    add(
      layout(
        reference,
        TextStyle(
          fontFamily: referenceIsArabic ? 'NotoNaskhArabic' : referenceStyle.androidFamily,
          fontSize: 13 * k * scale * referenceStyle.scale,
          fontWeight: referenceStyle.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: referenceStyle.italic ? FontStyle.italic : FontStyle.normal,
          letterSpacing: referenceStyle.letterSpacing * k,
          height: referenceIsArabic ? 1.8 : null,
          color: (referenceStyle.color == null ? c : Color(referenceStyle.color!)).withValues(alpha: 0.85),
          shadows: shadows,
        ),
        referenceIsArabic ? TextDirection.rtl : TextDirection.ltr,
      ),
      customColor: referenceStyle.color != null || (preserveRequestedColor && customColorReference),
    );
    if (nt != null && nt.isNotEmpty) {
      add(
        layout(
          nt,
          TextStyle(
            fontFamily: urdu ? 'NotoNastaliqUrdu' : 'Manrope',
            fontSize: 11 * k * scale,
            height: urdu ? 2.0 : 1.4,
            color: c.withValues(alpha: 0.8),
            shadows: shadows,
          ),
          urdu ? TextDirection.rtl : TextDirection.ltr,
        ),
      );
    }
    if (cr != null && cr.isNotEmpty) {
      add(
        layout(
          cr,
          TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10 * k * scale,
            color: c.withValues(alpha: 0.7),
            shadows: shadows,
          ),
          TextDirection.ltr,
        ),
        customColor: preserveRequestedColor && customColorReference,
      );
    }
    return _itemsHeight(items) <= avail ? items : null;
  }

  List<_Item>? fitAt(String? tfText, double floor) {
    for (var i = 0; ; i++) {
      final s = 1.0 - i * 0.05;
      if (s < floor - 1e-9) return null;
      final r = attempt(s, tfText);
      if (r != null) return r;
    }
  }

  List<_Item>? items;
  if (hasTafseer) {
    const minTf = 0.7;
    final cands = tafseerFitCandidates(tf);
    if (cands.isNotEmpty && attempt(minTf, cands.last) != null) {
      var lo = 0;
      var hi = cands.length - 1;
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        if (attempt(minTf, cands[mid]) != null) {
          hi = mid;
        } else {
          lo = mid + 1;
        }
      }
      items = fitAt(cands[lo], minTf);
      if (items != null && lo > 0) onNotice?.call('tafseer-trimmed');
    }
    if (items == null) onNotice?.call('tafseer-omitted');
  }
  items ??= fitAt(null, 0.45);
  if (items == null) {
    throw StateError('The text does not fit the wallpaper.');
  }

  final total = _itemsHeight(items);
  final top = band.top + (band.height - total) / 2;

  // Choose the foreground independently for each actual text block. A
  // bright translation must not inherit white from a dark Arabic region,
  // and a dark reference must not inherit black from a bright upper region.
  if (adaptTextColor && backgroundPng != null) {
    var sampleY = top;
    for (final item in items) {
      sampleY += item.gap;
      final span = item.p.text;
      if (!item.customColor && span is TextSpan && span.text != null && span.style != null) {
        final sampleRegion = Rect.fromLTRB(
          (band.left + pad) / w,
          sampleY / h,
          (band.right - pad) / w,
          (sampleY + item.p.height) / h,
        );
        final localColor = await adaptiveWallpaperTextColor(
          backgroundPng,
          width: width,
          height: height,
          blackOverlayOpacity: backgroundOverlayOpacity,
          sampleRegion: sampleRegion,
        );
        final originalStyle = span.style!;
        final alpha = originalStyle.color?.a ?? 1.0;
        final localShadows = originalStyle.shadows
            ?.map((shadow) => Shadow(
                  color: adaptiveWallpaperShadowColor(localColor)
                      .withValues(alpha: shadow.color.a),
                  blurRadius: shadow.blurRadius,
                  offset: shadow.offset,
                ))
            .toList(growable: false);
        item.p.text = TextSpan(
          text: span.text,
          style: originalStyle.copyWith(
            color: wallpaperContentForegroundColor(localColor, panel)
                .withValues(alpha: alpha),
            shadows: localShadows,
          ),
        );
        item.p.layout(minWidth: textWidth, maxWidth: textWidth);
      }
      sampleY += item.p.height;
    }
  }

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

  if (panel != TextPanel.none) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTRB(band.left, top - pad, band.right, top + total + pad),
      Radius.circular(22 * k),
    );
    final fill = switch (panel) {
      TextPanel.subtle => Colors.white.withValues(alpha: 0.12),
      TextPanel.cream => const Color(0xF2F7F1E3),
      TextPanel.dark => const Color(0xA00B1F18),
      TextPanel.none => Colors.transparent,
    };
    final border = switch (panel) {
      TextPanel.subtle => Colors.white.withValues(alpha: 0.18),
      _ => const Color(0x99C9A24B),
    };
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * k,
    );
  }

  final rulePaint = Paint()
    ..color = const Color(0x99C9A24B)
    ..strokeWidth = 1 * k;
  final cx = band.center.dx;
  var y = top;
  for (final it in items) {
    y += it.gap;
    if (it.rule) {
      canvas.drawLine(
        Offset(cx - 20 * k, y - it.gap / 2),
        Offset(cx + 20 * k, y - it.gap / 2),
        rulePaint,
      );
    }
    it.p.paint(canvas, Offset(band.left + pad, y));
    y += it.p.height;
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('Could not encode the text layer.');
  }
  return data.buffer.asUint8List();
}
