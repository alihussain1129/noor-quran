import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/quran_audio_controller.dart';
import '../data/quran_providers.dart';
import 'quran_ayah_presentation.dart';
import '../data/surah_meta_data.dart';

/// A bounded reader for one Taraweeh recording. Unlike SurahScreen, this
/// deliberately renders only the passage associated with the episode.
class TaraweehPassageScreen extends ConsumerStatefulWidget {
  const TaraweehPassageScreen({
    super.key,
    required this.surah,
    required this.startAyah,
    required this.endAyah,
    required this.episodeId,
  });

  final int surah;
  final int startAyah;
  final int endAyah;
  final String episodeId;

  @override
  ConsumerState<TaraweehPassageScreen> createState() =>
      _TaraweehPassageScreenState();
}

class _TaraweehPassageScreenState
    extends ConsumerState<TaraweehPassageScreen> {
  final QuranAudioController _audio = QuranAudioController.instance;
  final Map<int, GlobalKey> _ayahKeys = {};
  int? _lastScrolledAyah;

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onPlaybackChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onPlaybackChanged());
  }

  @override
  void dispose() {
    _audio.removeListener(_onPlaybackChanged);
    super.dispose();
  }

  void _onPlaybackChanged() {
    if (!mounted ||
        !_audio.isExternalPlayback ||
        _audio.playingExternalId != widget.episodeId) {
      return;
    }
    final ayah = _audio.currentAyah;
    if (ayah == null ||
        ayah < widget.startAyah ||
        ayah > widget.endAyah ||
        ayah == _lastScrolledAyah) {
      return;
    }
    _lastScrolledAyah = ayah;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _ayahKeys[ayah]?.currentContext;
      if (mounted && context != null) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.25,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget _arabicText(String value, int ayah, TextStyle style) {
    final tokens = value.trim().split(RegExp(r'\s+'));
    final timeline = _audio.wordTimeline;
    final count = timeline?.wordCountForAyah(ayah);
    final word = _audio.currentWord;
    final activeIndex = _audio.isExternalPlayback &&
            _audio.playingExternalId == widget.episodeId &&
            count == tokens.length &&
            word != null &&
            word.ayah == ayah
        ? word.position - 1
        : -1;
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < tokens.length; i++)
            TextSpan(
              text: i == tokens.length - 1 ? tokens[i] : '${tokens[i]} ',
              style: i == activeIndex
                  ? style.copyWith(
                      color: const Color(0xFF167A45),
                      backgroundColor:
                          const Color(0xFF2E9D62).withValues(alpha: 0.22),
                    )
                  : style,
            ),
        ],
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.surah < 1 ||
        widget.surah > surahMetaData.length ||
        widget.startAyah < 1 ||
        widget.endAyah < widget.startAyah ||
        widget.endAyah > surahMetaData[widget.surah - 1].ayahs ||
        widget.episodeId.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('This Taraweeh passage reference is invalid.')),
      );
    }
    final meta = surahMetaData[widget.surah - 1];
    final data = ref.watch(surahAyahsProvider(widget.surah));
    final openingBismillah = widget.startAyah == 1 &&
            widget.surah != 1 &&
            widget.surah != 9
        ? ref.watch(bismillahProvider).maybeWhen(
            data: (value) => value,
            orElse: () => null,
          )
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text('${meta.transliteration} · Taraweeh'),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => const Center(
          child: Text('Quran passage could not be loaded.'),
        ),
        data: (allAyahs) {
          final ayahs = allAyahs
              .where((ayah) =>
                  ayah.number >= widget.startAyah &&
                  ayah.number <= widget.endAyah)
              .toList(growable: false);
          if (ayahs.length != widget.endAyah - widget.startAyah + 1) {
            return const Center(child: Text('The selected passage is unavailable.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: ayahs.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(meta.english,
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text('Only Ayahs ${widget.startAyah}–${widget.endAyah}'),
                        if (openingBismillah != null) ...[
                          const SizedBox(height: 14),
                          _arabicText(
                            openingBismillah,
                            0,
                            TextStyle(
                              fontSize: 27,
                              height: 1.8,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }
              final ayah = ayahs[index - 1];
              final key = _ayahKeys.putIfAbsent(ayah.number, GlobalKey.new);
              return KeyedSubtree(
                key: key,
                child: ListenableBuilder(
                  listenable: _audio,
                  builder: (context, _) {
                    final active = _audio.isExternalPlayback &&
                        _audio.playingExternalId == widget.episodeId &&
                        _audio.currentAyah == ayah.number;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF2E9D62).withValues(alpha: 0.13)
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF238451)
                              : Theme.of(context).dividerColor,
                          width: active ? 1.5 : 0.7,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Ayah ${ayah.number}'),
                          ),
                          const SizedBox(height: 12),
                          _arabicText(
                            ayah.number == 1
                                ? tanzilAyahBodyForDisplay(ayah.text, openingBismillah)
                                : ayah.text,
                            ayah.number,
                            TextStyle(
                              fontSize: 29,
                              height: 1.9,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
