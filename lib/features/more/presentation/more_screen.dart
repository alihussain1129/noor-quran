import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/locale_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../wallpaper_studio/data/hijri.dart';
import '../data/islamic_calendar.dart';
import '../data/ramadan.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    final items = <(IconData, String, String?)>[
      (Icons.auto_stories_rounded, l.itemHadith, 'M10'),
      (Icons.blur_circular_rounded, l.itemDhikr, null),
      (Icons.favorite_border_rounded, l.itemDuas, null),
      (Icons.calendar_month_rounded, l.itemCalendar, 'M11'),
      (Icons.nightlight_round, l.itemRamadan, 'M11'),
      (Icons.headphones_rounded, l.itemAudio, 'M3'),
      (Icons.bookmark_border_rounded, l.itemBookmarks, null),
      (Icons.track_changes_rounded, 'Quran reading plan', null),
      (Icons.menu_book_rounded, 'Tafseer', null),
      (Icons.menu_book_outlined, 'Tafseer packs', 'M6'),
      (Icons.family_restroom_rounded, l.itemFamily, 'M12'),
    ];

    VoidCallback? tapFor(String title) {
      if (title == l.itemHadith) return () => context.push('/more/hadith');
      if (title == l.itemCalendar) return () => context.push('/more/calendar');
      if (title == l.itemRamadan) return () => context.push('/more/ramadan');
      if (title == 'Quran reading plan') {
        return () => context.push('/more/quran-plan');
      }
      if (title == l.itemBookmarks) {
        return () => context.push('/more/bookmarks');
      }
      if (title == l.itemDhikr) {
        return () => context.push('/more/dhikr');
      }
      if (title == l.itemDuas) {
        return () => context.push('/more/duas');
      }
      if (title == 'Tafseer') return () => context.push('/more/tafseer');
      if (title == 'Tafseer packs') {
        return () => context.push('/more/tafseer-packs');
      }
      return null;
    }

    final offset = ref.watch(hijriOffsetProvider);
    final clock = DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final hijri = hijriFromGregorian(today, offsetDays: offset);
    final ramadan = ramadanInfo(clock, offsetDays: offset);

    Widget? subtitleFor(String title) {
      if (title == l.itemCalendar) {
        return Text('${hijri.day} ${hijri.monthName} ${hijri.year} AH');
      }
      if (title == l.itemRamadan) {
        if (ramadan.isRamadan) {
          return Text('Day ${ramadan.dayNumber} of Ramadan');
        }
        final n = ramadan.daysUntilStart;
        return Text(
          n == 1 ? 'Ramadan starts tomorrow' : 'Ramadan starts in $n days',
        );
      }
      return null;
    }

    Widget label(String t) => Text(
      t,
      style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.tabMore,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            'Personalize Noor and access your Islamic tools.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('My Info'),
              subtitle: const Text(
                'Name, city, language and prayer method. Stored on this device only.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/my-info'),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          label(l.appearance),
          const SizedBox(height: NoorSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_rounded),
                label: Text(l.themeSystem),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode_rounded),
                label: Text(l.themeLight),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode_rounded),
                label: Text(l.themeDark),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setMode(s.first),
          ),
          const SizedBox(height: NoorSpacing.lg),
          label(l.language),
          const SizedBox(height: NoorSpacing.sm),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'system', label: Text(l.languageSystem)),
              const ButtonSegment(value: 'en', label: Text('English')),
              const ButtonSegment(value: 'ur', label: Text('اردو')),
              const ButtonSegment(value: 'ar', label: Text('الْعَرَبِيَّة')),
            ],
            selected: {locale?.languageCode ?? 'system'},
            onSelectionChanged: (s) => ref
                .read(localeProvider.notifier)
                .setLocale(s.first == 'system' ? null : Locale(s.first)),
          ),
          const SizedBox(height: NoorSpacing.lg),
          label(l.sections),
          const SizedBox(height: NoorSpacing.sm),
          Card(
            child: ListTile(
              leading: Icon(Icons.search_rounded, color: cs.primary),
              title: const Text('Search all content'),
              subtitle: const Text(
                'Quran, translations, Tafseer, Hadith and Duas',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/more/search'),
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Card(
            child: Column(
              children: [
                for (final item in items)
                  ListTile(
                    leading: Icon(item.$1, color: cs.primary),
                    title: Text(item.$2),
                    subtitle: subtitleFor(item.$2),
                    onTap: tapFor(item.$2),
                    trailing: tapFor(item.$2) != null
                        ? const Icon(Icons.chevron_right_rounded)
                        : Text(
                            item.$3 ?? '',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                  ),
                ListTile(
                  leading: Icon(Icons.explore_rounded, color: cs.primary),
                  title: Text(l.itemQibla),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/more/qibla'),
                ),
                ListTile(
                  leading: Icon(Icons.verified_outlined, color: cs.primary),
                  title: Text(l.itemSources),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/more/sources'),
                ),
                ListTile(
                  leading: Icon(Icons.storage_rounded, color: cs.primary),
                  title: const Text('Storage & downloads'),
                  subtitle: const Text(
                    'Review and remove offline Quran audio saved on this device',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/more/storage'),
                ),
                ListTile(
                  leading: Icon(Icons.backup_rounded, color: cs.primary),
                  title: const Text('Backup & restore'),
                  subtitle: const Text(
                    'Protect Noor data before changing or reinstalling your phone',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/more/backup'),
                ),
                ListTile(
                  leading: Icon(Icons.info_outline_rounded, color: cs.primary),
                  title: Text(l.aboutTitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/more/about'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
