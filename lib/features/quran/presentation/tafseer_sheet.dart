import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/tafseer_providers.dart';
import 'ayah_translations.dart' show urduFontFamily;
import 'quran_text_style.dart' show uthmaniFontFamily;

String _plain(String body, String format) =>
    format == 'html' ? body.replaceAll(RegExp(r'<[^>]*>'), '') : body;

/// Tafseer of one ayah from every installed tafseer pack, each labelled with
/// its author. Text is shown exactly as stored.
class TafseerSheet extends ConsumerWidget {
  const TafseerSheet({super.key, required this.surah, required this.ayah});
  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = NoorReaderPalette.of(context);
    final packs = ref
        .watch(tafseerPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <TafseerPack>[]);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.of(context).tafseerTitle('$surah:$ayah'),
                style: TextStyle(
                  color: p.accentText,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: NoorSpacing.sm),
              for (final pack in packs)
                _PackSection(pack: pack, surah: surah, ayah: ayah, palette: p),
            ],
          ),
        ),
      ),
    );
  }
}

class _PackSection extends ConsumerWidget {
  const _PackSection({
    required this.pack,
    required this.surah,
    required this.ayah,
    required this.palette,
  });
  final TafseerPack pack;
  final int surah;
  final int ayah;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final dir = pack.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final entry = ref.watch(
      tafseerEntryProvider((pack: pack.id, surah: surah, ayah: ayah)),
    );
    final family = switch (pack.language) {
      'ur' => urduFontFamily,
      'ar' => uthmaniFontFamily,
      _ => null,
    };
    final big = pack.language == 'ur' || pack.language == 'ar';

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
            pack.author,
            textDirection: dir,
            style: TextStyle(
              color: p.accentText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          entry.when(
            loading: () => const SizedBox.shrink(),
            error: (e, s) => Text(
              AppLocalizations.of(context).tafseerCouldNotRead,
              style: TextStyle(color: p.muted),
            ),
            data: (e) {
              if (e == null) {
                return Text(
                  AppLocalizations.of(context).tafseerNoEntry,
                  style: TextStyle(color: p.muted),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (e.isRange)
                    Text(
                      AppLocalizations.of(context)
                          .tafseerCovers(e.ayahStart, e.ayahEnd),
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  Text(
                    _plain(e.body, pack.textFormat),
                    textDirection: dir,
                    style: TextStyle(
                      color: p.text,
                      fontFamily: family,
                      fontSize: big ? 19 : 15,
                      height: big ? 2.0 : 1.55,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
