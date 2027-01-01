import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../audio/quran_audio_controller.dart';
import '../audio/quran_audio_player.dart';
import '../audio/quran_audio_sheet.dart';
import '../data/quran_providers.dart';
import '../data/surah_meta_data.dart';

/// A listening-first Surah view. It intentionally renders Arabic only:
/// translation and Tafseer remain part of the separate reading experience.
class QuranAudioSurahScreen extends ConsumerStatefulWidget {
  const QuranAudioSurahScreen({
    super.key,
    required this.number,
  });

  final int number;

  @override
  ConsumerState<QuranAudioSurahScreen> createState() =>
      _QuranAudioSurahScreenState();
}

class _QuranAudioSurahScreenState
    extends ConsumerState<QuranAudioSurahScreen> {
  final _audio = QuranAudioController.instance;
  final _player = QuranAudioPlayer.instance;
  double _speed = 1;
  int? _lastRevealedAyah;
  int? _revealTargetAyah;
  int _revealAttempts = 0;
  final Map<int, GlobalKey> _ayahKeys = {};
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudioChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleAyahReveal(_audio.playingSurah == widget.number
          ? _audio.currentAyah
          : null);
    });
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleAyahReveal(int? ayah) {
    if (ayah == null || ayah == _lastRevealedAyah) return;
    if (_revealTargetAyah != ayah) {
      _revealTargetAyah = ayah;
      _revealAttempts = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _ayahKeys[ayah]?.currentContext;
      if (target != null) {
        _lastRevealedAyah = ayah;
        Scrollable.ensureVisible(
          target,
          alignment: 0.22,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      if (!_scrollController.hasClients || _revealAttempts >= 5) return;
      _revealAttempts++;
      final max = _scrollController.position.maxScrollExtent;
      final count = surahMetaData[widget.number - 1].ayahs;
      final ratio = count <= 1 ? 0.0 : ((ayah - 1) / (count - 1)).clamp(0.0, 1.0);
      _scrollController.jumpTo(max * ratio);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scheduleAyahReveal(ayah);
      });
    });
  }

  void _onAudioChanged() {
    if (!mounted) return;
    final ayah = _audio.playingSurah == widget.number ? _audio.currentAyah : null;
    setState(() {});
    _scheduleAyahReveal(ayah);
  }

  @override
  Widget build(BuildContext context) {
    final meta = surahMetaData[widget.number - 1];
    final ayahs = ref.watch(surahAyahsProvider(widget.number));
    final theme = Theme.of(context);
    final active = _audio.playingSurah == widget.number;
    final currentAyah = active ? _audio.currentAyah : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quran audio'),
        actions: [
          if (_audio.playingSurah == widget.number)
            IconButton(
              tooltip: 'Stop playback to change reciter',
              icon: const Icon(Icons.stop_rounded),
              onPressed: _audio.stop,
            ),
          IconButton(
            tooltip: 'Reciter and audio downloads',
            icon: const Icon(Icons.library_music_outlined),
            onPressed: () => showQuranAudioSheet(
              context,
              surah: widget.number,
              ayah: _audio.playingSurah == widget.number
                  ? (_audio.currentAyah ?? 1)
                  : 1,
              onPlaybackStarted: (surah, ayah) {
                if (context.mounted) {
                  context.go(
                    _audio.isExternalPlayback
                        ? '/quran/surah/$surah?ayah=$ayah'
                        : '/quran/audio/surah/$surah?ayah=$ayah',
                  );
                }
              },
            ),
          ),
          PopupMenuButton<double>(
            tooltip: 'Playback speed',
            initialValue: _speed,
            onSelected: (value) async {
              await _player.player.setSpeed(value);
              if (mounted) setState(() => _speed = value);
            },
            itemBuilder: (_) => [
              for (final value in [0.75, 1.0, 1.25, 1.5, 2.0])
                PopupMenuItem(value: value, child: Text('$value×')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(child: Text('${_speed}×')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(NoorSpacing.lg),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(NoorRadius.card),
            ),
            child: Column(
              children: [
                Text(meta.arabic,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
                const SizedBox(height: 5),
                Text(meta.transliteration,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
                const SizedBox(height: 3),
                Text('${meta.english} · ${meta.ayahs} Ayahs',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    )),
                const SizedBox(height: 14),
                _PlaybackControls(
                  audio: _audio,
                  player: _player,
                  active: active,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => showQuranAudioSheet(
                    context,
                    surah: widget.number,
                    ayah: active ? (_audio.currentAyah ?? 1) : 1,
                    onPlaybackStarted: (surah, ayah) {
                      if (context.mounted) {
                        context.go(
                          _audio.isExternalPlayback
                              ? '/quran/surah/$surah?ayah=$ayah'
                              : '/quran/audio/surah/$surah?ayah=$ayah',
                        );
                      }
                    },
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Reciter & download options'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ayahs.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: Text('Unable to load Arabic Ayahs. Please try again.',
                    style: theme.textTheme.bodyMedium),
              ),
              data: (items) => ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final ayah = items[index];
                  final ayahKey = _ayahKeys.putIfAbsent(ayah.number, () => GlobalKey());
                  final selected = currentAyah == ayah.number;
                  return Material(
                    key: ayahKey,
                    color: selected
                        ? theme.colorScheme.primaryContainer.withValues(alpha: .7)
                        : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        if (_audio.playingSurah == widget.number &&
                            _audio.hasTiming) {
                          await _audio.seekToAyah(ayah.number);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withValues(alpha: .10),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text('${ayah.number}',
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      )),
                                ),
                                const Spacer(),
                                if (selected)
                                  Icon(Icons.volume_up_rounded,
                                      color: theme.colorScheme.primary, size: 19),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              ayah.text,
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: 28,
                                height: 2.0,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackControls extends StatelessWidget {
  const _PlaybackControls({
    required this.audio,
    required this.player,
    required this.active,
  });

  final QuranAudioController audio;
  final QuranAudioPlayer player;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        StreamBuilder<Duration?>(
          stream: player.durationStream,
          builder: (context, durationSnap) {
            final duration = durationSnap.data ?? Duration.zero;
            return StreamBuilder<Duration>(
              stream: player.positionStream,
              builder: (context, positionSnap) {
                final position = positionSnap.data ?? Duration.zero;
                final max = duration.inMilliseconds.toDouble();
                final value = position.inMilliseconds.toDouble().clamp(
                  0.0, max > 0 ? max : 1.0,
                );
                return Slider(
                  value: value,
                  max: max > 0 ? max : 1,
                  onChanged: !active || max <= 0
                      ? null
                      : (next) => player.seek(
                            Duration(milliseconds: next.round()),
                          ),
                );
              },
            );
          },
        ),
        StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          builder: (context, snapshot) {
            final playing = snapshot.data?.playing ?? false;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Previous Ayah',
                  onPressed: active && audio.hasTiming
                      ? audio.previousAyah
                      : null,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                IconButton.filled(
                  tooltip: playing ? 'Pause' : 'Play',
                  iconSize: 34,
                  onPressed: active ? audio.togglePlay : null,
                  icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                ),
                IconButton(
                  tooltip: 'Next Ayah',
                  onPressed: active && audio.hasTiming ? audio.nextAyah : null,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
                IconButton(
                  tooltip: audio.repeatAyah ? 'Disable repeat' : 'Repeat Ayah',
                  onPressed: active && audio.hasTiming
                      ? () => audio.setRepeatAyah(!audio.repeatAyah)
                      : null,
                  color: audio.repeatAyah ? theme.colorScheme.primary : null,
                  icon: const Icon(Icons.repeat_one_rounded),
                ),
              ],
            );
          },
        ),
        if (active && !audio.hasTiming)
          Text(
            audio.timingLoading
                ? 'Preparing verse synchronization…'
                : 'Verse synchronization is unavailable for this recitation.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
