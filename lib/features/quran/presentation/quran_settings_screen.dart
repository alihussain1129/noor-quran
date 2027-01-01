import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/script_editions.dart';
import '../data/quran_providers.dart';
import '../data/reader_settings.dart';
import '../data/translation_settings.dart';

class QuranSettingsScreen extends ConsumerWidget {
  const QuranSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);
    final tarjumaVisible = ref.watch(tarjumaVisibleProvider);
    final showEnglish = ref.watch(showEnglishProvider);
    final indopakInstalled = ref.watch(indopakEditionInstalledProvider);
    final highlight = settings.wordHighlightEnabled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        Text('Reading preferences', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text('Choose how Arabic text and translations appear while reading.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Arabic text size', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Slider(
                value: settings.arabicSize,
                min: ReaderSettings.minArabicSize,
                max: ReaderSettings.maxArabicSize,
                divisions: 12,
                label: settings.arabicSize.round().toString(),
                onChanged: notifier.setArabicSize,
              ),
              Align(alignment: Alignment.centerRight, child: Text('${settings.arabicSize.round()} pt', style: theme.textTheme.labelMedium)),
            ]),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quran script', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: settings.scriptEditionId == tanzilEditionId ||
                        (settings.scriptEditionId == qfIndopakEditionId &&
                            indopakInstalled.value == true)
                    ? settings.scriptEditionId
                    : tanzilEditionId,
                decoration: const InputDecoration(labelText: 'Arabic script edition'),
                items: [
                  const DropdownMenuItem(value: tanzilEditionId, child: Text('Uthmani script')),
                  DropdownMenuItem(
                    value: qfIndopakEditionId,
                    enabled: indopakInstalled.value == true,
                    child: Text(indopakInstalled.value == true
                        ? 'IndoPak Nastaleeq'
                        : 'IndoPak Nastaleeq · download required'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) notifier.setScriptEdition(value);
                },
              ),
              if (indopakInstalled.isLoading)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(),
                ),
              if (indopakInstalled.value != true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('IndoPak becomes selectable after its Quran text and font are installed from the content downloads.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ),
            ]),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Urdu translation font', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<UrduReaderFont>(
                segments: const [
                  ButtonSegment(value: UrduReaderFont.nastaliq, label: Text('Nastaliq')),
                  ButtonSegment(value: UrduReaderFont.naskh, label: Text('Naskh')),
                ],
                selected: {settings.urduFont},
                onSelectionChanged: (values) => notifier.setUrduFont(values.first),
              ),
              const SizedBox(height: 14),
              Text('English translation font', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<EnglishReaderFont>(
                segments: const [
                  ButtonSegment(value: EnglishReaderFont.manrope, label: Text('Manrope')),
                  ButtonSegment(value: EnglishReaderFont.system, label: Text('System')),
                ],
                selected: {settings.englishFont},
                onSelectionChanged: (values) => notifier.setEnglishFont(values.first),
              ),
            ]),
          ),
        ),
        Card(
          child: SwitchListTile(
            value: tarjumaVisible,
            onChanged: (value) => ref.read(tarjumaVisibleProvider.notifier).set(value),
            title: const Text('Show Tarjuma'),
            subtitle: const Text('Display translation alongside Arabic Ayahs in the reader.'),
          ),
        ),
        Card(
          child: SwitchListTile(
            value: showEnglish,
            onChanged: (value) => ref.read(showEnglishProvider.notifier).set(value),
            title: const Text('Include English translation'),
            subtitle: const Text('Show English when an English translation is available.'),
          ),
        ),
        Card(
          child: SwitchListTile(
            value: highlight,
            onChanged: notifier.setWordHighlightEnabled,
            title: const Text('Word highlighting'),
            subtitle: const Text('Highlight Arabic words during supported recitations.'),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Reading layout', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<ReadingMode>(
                segments: const [
                  ButtonSegment(value: ReadingMode.continuous, label: Text('Continuous'), icon: Icon(Icons.article_outlined)),
                  ButtonSegment(value: ReadingMode.ayahByAyah, label: Text('Ayah by Ayah'), icon: Icon(Icons.format_list_numbered_rounded)),
                ],
                selected: {settings.mode},
                onSelectionChanged: (values) => notifier.setMode(values.first),
              ),
            ]),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Line spacing', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Slider(
                value: settings.lineHeight,
                min: ReaderSettings.minLineHeight,
                max: ReaderSettings.maxLineHeight,
                divisions: 6,
                label: settings.lineHeight.toStringAsFixed(1),
                onChanged: notifier.setLineHeight,
              ),
            ]),
          ),
        ),
      ],
    );
  }
}
