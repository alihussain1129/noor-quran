import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../hadith/data/hadith_providers.dart';
import '../../hadith/data/hadith_store.dart';
import '../../hadith/data/hadith_user_state.dart';
import '../../hadith/presentation/hadith_list_screen.dart' show placementLabel;
import '../../hadith/presentation/hadith_reader_screen.dart';
import '../../quran/data/bookmark_providers.dart';
import '../../quran/data/surah_names.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;

/// Quran and Hadith bookmarks in one list. The Hadith section appears only
/// when a Hadith file is installed and its terms are confirmed, the same rule
/// the Hadith tab follows.
class AllBookmarksScreen extends ConsumerWidget {
  const AllBookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final quran = ref.watch(bookmarksProvider);
    final store = ref
        .watch(hadithStoreProvider)
        .maybeWhen<HadithStore?>(
          data: (s) => s != null && s.termsConfirmed ? s : null,
          orElse: () => null,
        );

    Widget header(String t) => Padding(
      padding: const EdgeInsets.only(
        top: NoorSpacing.sm,
        bottom: NoorSpacing.sm,
      ),
      child: Text(
        t,
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l.itemBookmarks)),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          header('Quran'),
          quran.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('$e'),
            data: (list) {
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  child: Text(
                    l.bookmarksEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
                  ),
                );
              }
              return Column(
                children: [
                  for (final b in list)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          Icons.bookmark_rounded,
                          color: cs.primary,
                        ),
                        title: Text(
                          surahNames[b.surah - 1],
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(l.bookmarksAyahN(b.ayah)),
                        trailing: IconButton(
                          tooltip: l.readerBookmarkRemove,
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            await ref
                                .read(bookmarkRepositoryProvider)
                                .remove(b.surah, b.ayah);
                            ref.invalidate(bookmarksProvider);
                          },
                        ),
                        onTap: () => unawaited(
                          context.push(
                            '/quran/surah/${b.surah}?ayah=${b.ayah}',
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (store != null) ...[
            const SizedBox(height: NoorSpacing.md),
            header('Hadith'),
            _HadithSection(store: store),
          ],
        ],
      ),
    );
  }
}

class _HadithSection extends StatefulWidget {
  const _HadithSection({required this.store});

  final HadithStore store;

  @override
  State<_HadithSection> createState() => _HadithSectionState();
}

class _HadithSectionState extends State<_HadithSection> {
  late Future<List<HadithRow>> _rows = _load();

  Future<List<HadithRow>> _load() async {
    final user = await HadithUserState.open(widget.store.collection);
    final out = <HadithRow>[];
    for (final id in user.bookmarks) {
      final r = await widget.store.byId(id);
      if (r != null) out.add(r);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<HadithRow>>(
      future: _rows,
      builder: (context, snap) {
        if (snap.hasError) {
          return TextButton.icon(
            onPressed: () => setState(() => _rows = _load()),
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Could not load hadith bookmarks. Retry'),
          );
        }
        final rows = snap.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (rows.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(NoorSpacing.md),
            child: Text('No hadith bookmarks yet.'),
          );
        }
        return Column(
          children: [
            for (final r in rows)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: SizedBox(
                    width: double.infinity,
                    child: Text(
                      r.ar,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: hadithArabicFont,
                        fontSize: 18,
                        height: 1.8,
                      ),
                    ),
                  ),
                  subtitle: Text(
                    'Hadith ${r.id} · ${placementLabel(r)}',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute<void>(
                          builder: (_) => HadithReaderScreen(
                            row: r,
                            collection: widget.store.collection,
                            store: widget.store,
                          ),
                        ),
                      )
                      .then((_) {
                        if (mounted) setState(() => _rows = _load());
                      }),
                ),
              ),
          ],
        );
      },
    );
  }
}
