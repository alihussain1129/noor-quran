import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/data/daily_ayah.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../quran/data/quran_models.dart';
import '../../quran/data/quran_providers.dart';
import '../../quran/data/translation_providers.dart';
import 'wallpaper_settings.dart';
import 'wallpaper_settings_store.dart';
import 'wallpaper_snapshot.dart';
import 'wallpaper_text.dart';

/// The wallpaper snapshot for one calendar day. Pass a date at midnight.
/// The Arabic comes only from the installed Quran. If the ayah cannot be
/// loaded for any reason, the Quranic block is left out of the snapshot.
final wallpaperSnapshotProvider =
    FutureProvider.family<Map<String, Object?>, DateTime>((ref, day) async {
      final settings = ref.watch(wallpaperSettingsProvider);
      final prayer = ref.watch(prayerSettingsProvider);
      final pick = dailyAyahFor(day);

      AyahContent? content;
      try {
        final ayahs = await ref.watch(surahAyahsProvider(pick.surah).future);
        final bismillah = await ref.watch(bismillahProvider.future);
        Ayah? found;
        for (final a in ayahs) {
          if (a.number == pick.ayah) {
            found = a;
            break;
          }
        }
        if (found != null) {
          String? translation;
          if (settings.showTranslation) {
            final code = settings.translationLang == TranslationLang.urdu
                ? 'ur'
                : 'en';
            final packs = await ref.watch(translationPacksProvider.future);
            for (final p in packs) {
              if (p.language == code) {
                final texts = await ref.watch(
                  translationSurahProvider((pack: p.id, surah: pick.surah))
                      .future,
                );
                translation = texts[pick.ayah];
                break;
              }
            }
          }
          content = AyahContent(
            surah: found.surah,
            ayah: found.number,
            arabic: wallpaperAyahText(
              surah: found.surah,
              ayah: found.number,
              stored: found.text,
              bismillah: bismillah,
            ),
            translation: translation,
          );
        }
      } catch (_) {
        content = null;
      }

      return buildWallpaperSnapshot(
        settings: settings,
        prayer: prayer,
        now: day,
        ayah: content,
      );
    });
