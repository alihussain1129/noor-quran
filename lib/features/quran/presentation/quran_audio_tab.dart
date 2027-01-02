import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../audio/luhaidan_jamaat_sheet.dart';
import '../audio/quran_audio_controller.dart';
import '../audio/quran_audio_sheet.dart';
import '../audio/quran_mini_player.dart';
import '../data/surah_meta_data.dart';

class QuranAudioTab extends StatelessWidget {
  const QuranAudioTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: colors.onPrimary,
                unselectedLabelColor: colors.onSurfaceVariant,
                tabs: const [
                  Tab(icon: Icon(Icons.headphones_rounded), text: 'Recitations'),
                  Tab(icon: Icon(Icons.mosque_rounded), text: 'Taraweeh'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Material(
                        color: colors.primaryContainer.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => showQuranAudioSheet(
                            context,
                            surah: 1,
                            ayah: 1,
                            onPlaybackStarted: (number, ayah) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$ayah');
                              }
                            },
                            onTaraweehPlaybackStarted: (number, start, end, episodeId) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                              }
                            },
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Icon(Icons.person_rounded, color: colors.primary, size: 28),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Choose reciter', style: TextStyle(fontWeight: FontWeight.w800)),
                                      SizedBox(height: 3),
                                      Text('Select a reciter and manage playback options.'),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded, color: colors.primary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                      child: Row(
                        children: [
                          Text('SURAH RECITATIONS',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary, letterSpacing: .8, fontWeight: FontWeight.w800)),
                          const Spacer(),
                          Text('114 Surahs',
                            style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                        itemCount: surahMetaData.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final surah = surahMetaData[index];
                          return Card(
                            margin: EdgeInsets.zero,
                            elevation: 0,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.primary,
                                child: Text('${surah.number}'),
                              ),
                              title: Text(surah.transliteration,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${surah.english} · ${surah.ayahs} Ayahs'),
                              trailing: Icon(Icons.play_circle_fill_rounded,
                                color: colors.primary, size: 28),
                              onTap: () => showQuranAudioSheet(
                                context,
                                surah: surah.number,
                                ayah: 1,
                                onPlaybackStarted: (number, ayah) {
                                  if (context.mounted) {
                                    final route = QuranAudioController.instance.isExternalPlayback
                                        ? '/quran/surah/$number?ayah=$ayah'
                                        : '/quran/surah/$number?ayah=$ayah';
                                    context.push(route);
                                  }
                                },
                                onTaraweehPlaybackStarted: (number, start, end, episodeId) {
                                  if (context.mounted) {
                                    context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                                  }
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(Icons.mosque_rounded, color: colors.primary, size: 42),
                      ),
                      const SizedBox(height: 18),
                      Text('Taraweeh recordings',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text(
                        'Browse saved Taraweeh recitations, select a passage and follow the Ayah highlighting in the Quran reader.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant, height: 1.45),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => showLuhaidanJamaatSheet(
                            context,
                            onPlaybackStarted: (number, start, end, episodeId) {
                              if (context.mounted) {
                                context.push('/quran/surah/$number?ayah=$start&passageStart=$start&passageEnd=$end&episode=${Uri.encodeQueryComponent(episodeId)}');
                              }
                            },
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Open Taraweeh recordings'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const QuranMiniPlayer(),
        ],
      ),
    );
  }
}

