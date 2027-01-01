import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/surah_meta_data.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/tafseer_providers.dart';

/// The two requested editions remain clearly marked until a licensed pack is
/// installed. No substitute Tafseer content is bundled or displayed.
const _wanted = <(String, String, String)>[
  ('bayan', 'Bayan-ul-Quran', 'Maulana Ashraf Ali Thanvi'),
  ('tafhim', 'Tafhim-ul-Quran', 'Sayyid Abul A’la Maududi'),
];

class TafseerHomeScreen extends ConsumerStatefulWidget {
  const TafseerHomeScreen({super.key});

  @override
  ConsumerState<TafseerHomeScreen> createState() => _TafseerHomeScreenState();
}

class _TafseerHomeScreenState extends ConsumerState<TafseerHomeScreen> {
  String? _packId;
  int _surah = 1;
  int _ayah = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final legacy = ref.watch(tafseerPacksProvider).asData?.value ?? const <TafseerPack>[];
    final blocks = ref.watch(tafseerBlocksPacksProvider).asData?.value ?? const <TafseerBlocksPackInfo>[];
    final editions = <({String id, String title, String author})>[
      for (final item in blocks) (id: item.id, title: item.title, author: item.author),
      for (final item in legacy) (id: item.id, title: item.title, author: item.author),
    ];
    final selected = editions.any((item) => item.id == _packId)
        ? _packId
        : (editions.isEmpty ? null : editions.first.id);
    final selectedEdition = selected == null
        ? null
        : editions.firstWhere((item) => item.id == selected);
    final surah = surahMetaData[_surah - 1];

    bool installed(String key) => editions.any(
      (item) => '${item.title} ${item.author}'.toLowerCase().contains(key),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tafseer', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Search installed Tafseer',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/quran/tafseer-search'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: .65),
              borderRadius: BorderRadius.circular(NoorRadius.card),
            ),
            child: Row(
              children: [
                Icon(Icons.menu_book_rounded, color: cs.primary, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Explore Tafseer', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('Choose an installed edition, Surah and Ayah.',
                        style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('SELECT EDITION', style: theme.textTheme.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w800, letterSpacing: .8)),
          const SizedBox(height: 8),
          if (editions.isEmpty)
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('No Tafseer edition is installed.'),
                    const SizedBox(height: 8),
                    Text('Install an edition you are authorized to use. Noor will not substitute or invent Tafseer content.',
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            )
          else
            DropdownButtonFormField<String>(
              value: selected,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.library_books_outlined),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final item in editions)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(item.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() => _packId = value),
            ),
          for (final (key, name, author) in _wanted)
            if (!installed(key))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('$name · $author — not installed',
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/quran/tafseer-packs'),
              icon: const Icon(Icons.library_add_outlined),
              label: const Text('Manage editions'),
            ),
          ),
          const SizedBox(height: 12),
          Text('SELECT SURAH & AYAH', style: theme.textTheme.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w800, letterSpacing: .8)),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            value: _surah,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Surah',
              prefixIcon: Icon(Icons.menu_book_outlined),
              border: OutlineInputBorder(),
            ),
            items: [
              for (final item in surahMetaData)
                DropdownMenuItem(
                  value: item.number,
                  child: Text('${item.number}. ${item.transliteration} · ${item.ayahs} Ayahs'),
                ),
            ],
            onChanged: (value) => setState(() {
              if (value != null) {
                _surah = value;
                _ayah = 1;
              }
            }),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: _ayah.clamp(1, surah.ayahs),
            decoration: const InputDecoration(
              labelText: 'Ayah',
              prefixIcon: Icon(Icons.format_list_numbered_rounded),
              border: OutlineInputBorder(),
            ),
            items: [
              for (var number = 1; number <= surah.ayahs; number++)
                DropdownMenuItem(value: number, child: Text('Ayah $number')),
            ],
            onChanged: (value) => setState(() {
              if (value != null) _ayah = value;
            }),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: selected == null
                ? null
                : () => context.push(
                    '/quran/tafseer/$_surah/$_ayah?pack=${Uri.encodeQueryComponent(selected)}',
                  ),
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('Open Tafseer'),
          ),
          if (selectedEdition != null) ...[
            const SizedBox(height: 8),
            Text('Selected edition: ${selectedEdition.title} · ${selectedEdition.author}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}
