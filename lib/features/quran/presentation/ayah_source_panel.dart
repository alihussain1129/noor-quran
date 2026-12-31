import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../data/quran_providers.dart';
import '../data/translation_providers.dart';
import '../data/translation_settings.dart';
import '../data/reader_settings.dart';
import 'quran_ayah_presentation.dart';

/// Read-only panel: the Arabic of one ayah and its Urdu translation(s), shown
/// above a commentary. It only reads existing Quran providers.
class AyahSourcePanel extends ConsumerWidget {
  const AyahSourcePanel({
    super.key,
    required this.surah,
    required this.ayah,
    required this.palette,
    this.arabicStyle,
  });

  final int surah;
  final int ayah;
  final NoorReaderPalette palette;

  /// Pass the reader's Arabic style so the verse looks the same as in the
  /// Quran reader. Falls back to a plain style when null.
  final TextStyle? arabicStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final ayahs = ref
        .watch(surahAyahsProvider(surah))
        .maybeWhen(data: (v) => v, orElse: () => null);
    if (ayahs == null) return const SizedBox.shrink();
    String? arabic;
    for (final a in ayahs) {
      if (a.number == ayah) {
        final bismillah = ref
            .watch(bismillahProvider)
            .maybeWhen(data: (v) => v, orElse: () => null);
        arabic = tanzilAyahBodyForDisplay(a.text, ayah == 1 ? bismillah : null);
        break;
      }
    }
    if (arabic == null || arabic.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final hidden = ref.watch(hiddenTranslationsProvider);
    final urdu = ref
        .watch(translationPacksProvider)
        .maybeWhen(
          data: (v) => v
              .where((t) => t.language == 'ur' && !hidden.contains(t.id))
              .toList(),
          orElse: () => const <TranslationPack>[],
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            arabic,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: (arabicStyle ?? const TextStyle(fontSize: 26, height: 2.0))
                .copyWith(color: p.text),
          ),
          for (final t in urdu) ...[
            const SizedBox(height: 10),
            Text(
              t.translator,
              style: TextStyle(
                color: p.accentText,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            _UrduLine(pack: t.id, surah: surah, ayah: ayah, color: p.text),
          ],
        ],
      ),
    );
  }
}

class _UrduLine extends ConsumerWidget {
  const _UrduLine({
    required this.pack,
    required this.surah,
    required this.ayah,
    required this.color,
  });

  final String pack;
  final int surah;
  final int ayah;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urduFont = ref.watch(readerSettingsProvider).urduFont;
    final text = ref
        .watch(translationSurahProvider((pack: pack, surah: surah)))
        .maybeWhen(data: (m) => m[ayah], orElse: () => null);
    if (text == null || text.trim().isEmpty) return const SizedBox.shrink();
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        color: color,
        fontFamily: urduFont == UrduReaderFont.nastaliq
            ? 'NotoNastaliqUrdu'
            : 'NotoNaskhArabic',
        fontSize: 19,
        height: 2.0,
      ),
    );
  }
}
