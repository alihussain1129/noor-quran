import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/surah_meta_data.dart';
import '../data/tafseer_blocks_providers.dart';
import '../data/tafseer_providers.dart';

/// The two editions requested. They are listed as "not installed" until a
/// pack whose title or author names them is installed. Nothing is substituted.
const _wanted = <(String, String, String)>[
  ('bayan', 'Bayan-ul-Quran', 'Maulana Ashraf Ali Thanvi'),
  ('tafhim', 'Tafhim-ul-Quran', 'Sayyid Abul A\u2019la Maududi'),
];

class TafseerHomeScreen extends ConsumerStatefulWidget {
  const TafseerHomeScreen({super.key});

  @override
  ConsumerState<TafseerHomeScreen> createState() => _TafseerHomeScreenState();
}

class _TafseerHomeScreenState extends ConsumerState<TafseerHomeScreen> {
  String? _packId;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v1 = ref
        .watch(tafseerPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <TafseerPack>[]);
    final blocks = ref
        .watch(tafseerBlocksPacksProvider)
        .maybeWhen(
          data: (v) => v,
          orElse: () => const <TafseerBlocksPackInfo>[],
        );
    final editions = <({String id, String title, String author})>[
      for (final b in blocks) (id: b.id, title: b.title, author: b.author),
      for (final p in v1) (id: p.id, title: p.title, author: p.author),
    ];
    final selected = editions.any((e) => e.id == _packId)
        ? _packId
        : (editions.isEmpty ? null : editions.first.id);

    bool installed(String key) => editions.any(
      (e) => '${e.title} ${e.author}'.toLowerCase().contains(key),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tafseer',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/more/tafseer-search'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Text(
            'Edition',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          if (editions.isEmpty)
            const Text('No tafseer edition is installed.')
          else
            Wrap(
              spacing: 8,
              children: [
                for (final e in editions)
                  ChoiceChip(
                    label: Text('${e.title} \u00b7 ${e.author}'),
                    selected: e.id == selected,
                    onSelected: (_) => setState(() => _packId = e.id),
                  ),
              ],
            ),
          const SizedBox(height: NoorSpacing.sm),
          for (final (key, name, author) in _wanted)
            if (!installed(key))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline_rounded),
                title: Text(name),
                subtitle: Text(
                  '$author \u00b7 Not installed. No authorized file has been added yet.',
                ),
                onTap: () => context.push('/more/tafseer-packs'),
              ),
          TextButton.icon(
            onPressed: () => context.push('/more/tafseer-packs'),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Manage editions'),
          ),
          const Divider(),
          for (var i = 0; i < surahMetaData.length; i++)
            ListTile(
              title: Text('${i + 1}. ${surahMetaData[i].transliteration}'),
              subtitle: Text('${surahMetaData[i].ayahs} ayahs'),
              enabled: selected != null,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _AyahPicker(surah: i + 1, packId: selected!),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AyahPicker extends StatelessWidget {
  const _AyahPicker({required this.surah, required this.packId});
  final int surah;
  final String packId;

  @override
  Widget build(BuildContext context) {
    final meta = surahMetaData[surah - 1];
    return Scaffold(
      appBar: AppBar(title: Text('${meta.transliteration} ($surah)')),
      body: GridView.builder(
        padding: const EdgeInsets.all(NoorSpacing.md),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 64,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: meta.ayahs,
        itemBuilder: (context, i) => OutlinedButton(
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => context.push(
            '/quran/tafseer/$surah/${i + 1}?pack=${Uri.encodeQueryComponent(packId)}',
          ),
          child: Text('${i + 1}'),
        ),
      ),
    );
  }
}
