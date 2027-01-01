import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/locale_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/localization/generated/app_localizations.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.tabMore,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          NoorSpacing.md,
          NoorSpacing.sm,
          NoorSpacing.md,
          NoorSpacing.xl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(NoorSpacing.md),
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cs.secondary.withValues(alpha: 0.75)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: cs.onPrimary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.spa_outlined, color: cs.secondary, size: 26),
                ),
                const SizedBox(width: NoorSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your spiritual space',
                        style: TextStyle(
                          color: cs.onPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        )),
                      const SizedBox(height: 3),
                      Text('Duas, Hadith, Dhikr and daily tools',
                        style: TextStyle(
                          color: cs.onPrimary.withValues(alpha: 0.78),
                          fontSize: 12.5,
                        )),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          _DestinationTile(
            icon: Icons.person_outline_rounded,
            title: l.moreMyInfo,
            subtitle: l.morePersonalDetails,
            onTap: () => context.push('/my-info'),
            prominent: true,
          ),
          const SizedBox(height: NoorSpacing.sm),
          _SectionTitle(title: l.morePreferences),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.palette_outlined),
                    title: Text(l.appearance),
                    subtitle: Text(switch (mode) {
                      ThemeMode.system => l.themeSystem,
                      ThemeMode.light => l.themeLight,
                      ThemeMode.dark => l.themeDark,
                    }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text(l.themeSystem),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text(l.themeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text(l.themeDark),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: (selection) => ref
                          .read(themeModeProvider.notifier)
                          .setMode(selection.first),
                    ),
                  ),
                  const Divider(height: NoorSpacing.lg),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.language_rounded),
                    title: Text(l.language),
                    subtitle: Text(
                      switch (locale?.languageCode ?? 'system') {
                        'en' => l.moreLanguageEnglish,
                        'ur' => l.moreLanguageUrdu,
                        'ar' => l.moreLanguageArabic,
                        _ => l.languageSystem,
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: 'system',
                          label: Text(l.languageSystem),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text(l.moreLanguageEnglish),
                        ),
                        ButtonSegment(
                          value: 'ur',
                          label: const Text('اردو'),
                        ),
                        ButtonSegment(
                          value: 'ar',
                          label: Text(l.moreLanguageArabic),
                        ),
                      ],
                      selected: {locale?.languageCode ?? 'system'},
                      onSelectionChanged: (selection) => ref
                          .read(localeProvider.notifier)
                          .setLocale(
                            selection.first == 'system'
                                ? null
                                : Locale(selection.first),
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          _SectionTitle(title: 'Worship & learning'),
          _DestinationGroup(
            children: [
              _DestinationTile(
                icon: Icons.blur_circular_rounded,
                title: l.itemDhikr,
                onTap: () => context.push('/more/dhikr'),
              ),
              _DestinationTile(
                icon: Icons.favorite_border_rounded,
                title: l.itemDuas,
                onTap: () => context.push('/more/duas'),
              ),
              _DestinationTile(
                icon: Icons.auto_stories_rounded,
                title: l.itemHadith,
                onTap: () => context.push('/more/hadith'),
              ),
              _DestinationTile(
                icon: Icons.calendar_month_rounded,
                title: l.itemCalendar,
                onTap: () => context.push('/more/calendar'),
              ),
              _DestinationTile(
                icon: Icons.nightlight_round,
                title: l.itemRamadan,
                onTap: () => context.push('/more/ramadan'),
              ),
              _DestinationTile(
                icon: Icons.explore_outlined,
                title: l.itemQibla,
                onTap: () => context.push('/more/qibla'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.lg),
          _SectionTitle(title: l.moreQuranTools),
          _DestinationGroup(
            children: [
              _DestinationTile(
                icon: Icons.track_changes_rounded,
                title: l.moreReadingPlan,
                onTap: () => context.push('/more/quran-plan'),
              ),

            ],
          ),
          const SizedBox(height: NoorSpacing.lg),
          _SectionTitle(title: 'App & content'),
          _DestinationGroup(
            children: [
              _DestinationTile(
                icon: Icons.storage_outlined,
                title: l.moreStorageDownloads,
                onTap: () => context.push('/more/storage'),
              ),
              _DestinationTile(
                icon: Icons.backup_outlined,
                title: l.moreBackupRestore,
                onTap: () => context.push('/more/backup'),
              ),
              _DestinationTile(
                icon: Icons.verified_outlined,
                title: l.itemSources,
                onTap: () => context.push('/more/sources'),
              ),
              _DestinationTile(
                icon: Icons.info_outline_rounded,
                title: l.aboutTitle,
                onTap: () => context.push('/more/about'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.sm),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: NoorSpacing.sm),
            leading: Icon(Icons.search_rounded, color: cs.primary),
            title: Text(l.moreSearchContent),
            subtitle: Text(l.moreSearchSubtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/more/search'),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _DestinationGroup extends StatelessWidget {
  const _DestinationGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
}

class _DestinationTile extends StatelessWidget {
  const _DestinationTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.prominent = false,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool prominent;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          dense: !prominent,
          contentPadding: EdgeInsets.symmetric(
            horizontal: NoorSpacing.md,
            vertical: prominent ? NoorSpacing.xs : 0,
          ),
          leading: Icon(icon, color: cs.primary),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: prominent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          subtitle: subtitle == null ? null : Text(subtitle!),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
        if (showDivider && !prominent)
          const Divider(height: 1, indent: 56, endIndent: NoorSpacing.md),
      ],
    );
  }
}
