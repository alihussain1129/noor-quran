import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/search_providers.dart';
import '../data/surah_names.dart';
import '../data/surah_meta_data.dart';
import '../data/surah_meta_model.dart';
import '../data/surah_search.dart';
import 'quran_text_style.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).searchHint,
            border: InputBorder.none,
          ),
          onChanged: _onChanged,
          onSubmitted: (v) {
            _debounce?.cancel();
            setState(() => _query = v);
          },
        ),
      ),
      body: _query.trim().isEmpty
          ? _Message(AppLocalizations.of(context).searchPrompt)
          : _CombinedResults(
              surahs: surahMetaData
                  .where((surah) => surahMatches(surah, _query))
                  .toList(growable: false),
              state: ref.watch(searchResultsProvider(_query)),
              onRetry: () => ref.invalidate(searchResultsProvider(_query)),
            ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.lg),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
        ),
      ),
    );
  }
}

class _CombinedResults extends StatelessWidget {
  const _CombinedResults({
    required this.surahs,
    required this.state,
    required this.onRetry,
  });

  final List<SurahMeta> surahs;
  final AsyncValue<SearchResults> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final results = state.asData?.value;
    final loading = state.isLoading;
    final failed = state.hasError;
    if (surahs.isEmpty &&
        (results?.hits.isEmpty ?? true) &&
        !loading &&
        !failed) {
      return _Message(l.searchNoResults);
    }

    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        if (surahs.isNotEmpty) ...[
          _SectionHeading(l.searchSurahs),
          for (final surah in surahs)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Text(
                  surah.number.toString(),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                title: Text(surah.transliteration),
                subtitle: Text(surah.english),
                trailing: Text(
                  surah.arabic,
                  textDirection: TextDirection.rtl,
                  style: uthmaniQuranStyle(size: 22, height: 1.8),
                ),
                onTap: () => context.push('/quran/surah/${surah.number}'),
              ),
            ),
        ],
        if (loading || failed || (results?.hits.isNotEmpty ?? false)) ...[
          _SectionHeading(l.searchAyahs),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(NoorSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (failed)
            Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: Column(
                children: [
                  Text(
                    l.searchCouldNotLoad,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.quranTryAgain),
                  ),
                ],
              ),
            )
          else
            for (final hit in results!.hits)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    hit.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: uthmaniQuranStyle(size: 20, height: 1.8),
                  ),
                  subtitle: Text(
                    '${surahNames[hit.surah - 1]} · ${hit.surah}:${hit.ayah}',
                  ),
                  onTap: () => context.push(
                    '/quran/surah/${hit.surah}?ayah=${hit.ayah}',
                  ),
                ),
              ),
          if (results?.hasMore == true)
            Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: Text(
                l.searchShowingFirst(results!.hits.length),
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: NoorSpacing.sm, bottom: NoorSpacing.xs),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall,
    ),
  );
}
