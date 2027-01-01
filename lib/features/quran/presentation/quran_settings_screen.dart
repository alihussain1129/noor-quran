import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/reader_settings.dart';
import '../data/translation_settings.dart';

class QuranSettingsScreen extends ConsumerWidget {
  const QuranSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(readerSettingsProvider);
    final tarjumaVisible = ref.watch(tarjumaVisibleProvider);
    final showEnglish = ref.watch(showEnglishProvider);
    final highlight = settings.wordHighlightEnabled;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        Text('Reading preferences', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text('Make the Quran reading experience comfortable for you.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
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
                onChanged: (value) => ref.read(readerSettingsProvider.notifier).setArabicSize(value),
              ),
              Align(alignment: Alignment.centerRight, child: Text('${settings.arabicSize.round()} pt', style: theme.textTheme.labelMedium)),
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
            onChanged: (value) => ref.read(readerSettingsProvider.notifier).setWordHighlightEnabled(value),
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
                onSelectionChanged: (values) => ref.read(readerSettingsProvider.notifier).setMode(values.first),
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
                onChanged: (value) => ref.read(readerSettingsProvider.notifier).setLineHeight(value),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}
