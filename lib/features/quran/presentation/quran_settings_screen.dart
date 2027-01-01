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
    final colors = theme.colorScheme;
    final settings = ref.watch(readerSettingsProvider);
    final notifier = ref.read(readerSettingsProvider.notifier);
    final tarjumaVisible = ref.watch(tarjumaVisibleProvider);
    final showEnglish = ref.watch(showEnglishProvider);
    final indopakInstalled = ref.watch(indopakEditionInstalledProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.primary, colors.primary.withValues(alpha: .82)],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.onPrimary.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.tune_rounded, color: colors.onPrimary, size: 25),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your reading experience',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onPrimary, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('A comfortable layout for every reading session.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onPrimary.withValues(alpha: .86))),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _SettingsHeading(title: 'ARABIC & SCRIPT', subtitle: 'Choose the text appearance you read best.'),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.format_size_rounded,
          title: 'Arabic text size',
          subtitle: 'Adjust the size of Quranic Arabic.',
          child: Column(
            children: [
              Slider(
                value: settings.arabicSize,
                min: ReaderSettings.minArabicSize,
                max: ReaderSettings.maxArabicSize,
                divisions: 12,
                label: settings.arabicSize.round().toString(),
                onChanged: notifier.setArabicSize,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text('${settings.arabicSize.round()} pt',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.menu_book_rounded,
          title: 'Quran script',
          subtitle: 'Select your preferred Arabic script edition.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: settings.scriptEditionId == tanzilEditionId ||
                        (settings.scriptEditionId == qfIndopakEditionId &&
                            indopakInstalled.value == true)
                    ? settings.scriptEditionId
                    : tanzilEditionId,
                decoration: const InputDecoration(
                  labelText: 'Arabic script edition',
                  prefixIcon: Icon(Icons.auto_stories_rounded),
                ),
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
                  padding: EdgeInsets.only(top: 10),
                  child: LinearProgressIndicator(),
                ),
              if (indopakInstalled.value != true)
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Text(
                    'IndoPak becomes available after its Quran text and font are installed from content downloads.',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _SettingsHeading(title: 'TRANSLATION', subtitle: 'Set the fonts and translations shown with each Ayah.'),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.translate_rounded,
          title: 'Urdu translation font',
          subtitle: 'Choose the style that is easiest to read.',
          child: SegmentedButton<UrduReaderFont>(
            segments: const [
              ButtonSegment(value: UrduReaderFont.nastaliq, label: Text('Nastaliq')),
              ButtonSegment(value: UrduReaderFont.naskh, label: Text('Naskh')),
            ],
            selected: {settings.urduFont},
            onSelectionChanged: (values) => notifier.setUrduFont(values.first),
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.language_rounded,
          title: 'English translation font',
          subtitle: 'Choose the English reading typeface.',
          child: SegmentedButton<EnglishReaderFont>(
            segments: const [
              ButtonSegment(value: EnglishReaderFont.manrope, label: Text('Manrope')),
              ButtonSegment(value: EnglishReaderFont.system, label: Text('System')),
            ],
            selected: {settings.englishFont},
            onSelectionChanged: (values) => notifier.setEnglishFont(values.first),
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.notes_rounded,
          title: 'Show Tarjuma',
          subtitle: 'Display Urdu translation alongside Arabic Ayahs.',
          trailing: Switch.adaptive(
            value: tarjumaVisible,
            onChanged: (value) => ref.read(tarjumaVisibleProvider.notifier).set(value),
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.translate_rounded,
          title: 'English translation',
          subtitle: 'Show English when a translation is available.',
          trailing: Switch.adaptive(
            value: showEnglish,
            onChanged: (value) => ref.read(showEnglishProvider.notifier).set(value),
          ),
        ),
        const SizedBox(height: 22),
        _SettingsHeading(title: 'READING EXPERIENCE', subtitle: 'Fine-tune how you move through the Quran.'),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.graphic_eq_rounded,
          title: 'Word highlighting',
          subtitle: 'Highlight Arabic words during supported recitations.',
          trailing: Switch.adaptive(
            value: settings.wordHighlightEnabled,
            onChanged: notifier.setWordHighlightEnabled,
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.view_agenda_outlined,
          title: 'Reading layout',
          subtitle: 'Choose how Ayahs flow on the page.',
          child: SegmentedButton<ReadingMode>(
            segments: const [
              ButtonSegment(value: ReadingMode.continuous, label: Text('Continuous'), icon: Icon(Icons.article_outlined)),
              ButtonSegment(value: ReadingMode.ayahByAyah, label: Text('Ayah by Ayah'), icon: Icon(Icons.format_list_numbered_rounded)),
            ],
            selected: {settings.mode},
            onSelectionChanged: (values) => notifier.setMode(values.first),
          ),
        ),
        const SizedBox(height: 10),
        _SettingsCard(
          icon: Icons.height_rounded,
          title: 'Line spacing',
          subtitle: 'Give Arabic and translation lines more room.',
          child: Slider(
            value: settings.lineHeight,
            min: ReaderSettings.minLineHeight,
            max: ReaderSettings.maxLineHeight,
            divisions: 6,
            label: settings.lineHeight.toStringAsFixed(1),
            onChanged: notifier.setLineHeight,
          ),
        ),
      ],
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.labelLarge?.copyWith(
          letterSpacing: 1.15, fontWeight: FontWeight.w800,
          color: theme.colorScheme.primary)),
        const SizedBox(height: 4),
        Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NoorRadius.card),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: .7),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: colors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (child != null) ...[
              const SizedBox(height: 14),
              child!,
            ],
          ],
        ),
      ),
    );
  }
}
