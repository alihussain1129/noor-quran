import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/search_providers.dart';
import '../data/surah_names.dart';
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
          : ref
                .watch(searchResultsProvider(_query))
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('$e')),
                  data: (res) => res.hits.isEmpty
                      ? _Message(AppLocalizations.of(context).searchNoResults)
                      : _Results(res),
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

class _Results extends StatelessWidget {
  const _Results(this.results);
  final SearchResults results;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hits = results.hits;
    return ListView.builder(
      padding: const EdgeInsets.all(NoorSpacing.md),
      itemCount: hits.length + (results.hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == hits.length) {
          return Padding(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Text(
              AppLocalizations.of(context).searchShowingFirst(hits.length),
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          );
        }
        final hit = hits[i];
        return Card(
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
            onTap: () => unawaited(
              context.push('/quran/surah/${hit.surah}?ayah=${hit.ayah}'),
            ),
          ),
        );
      },
    );
  }
}
