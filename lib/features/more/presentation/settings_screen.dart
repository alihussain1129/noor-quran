import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/locale_controller.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final palette = NoorReaderPalette.of(context);
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final language = switch (locale?.languageCode ?? 'system') {
      'en' => l.moreLanguageEnglish,
      'ur' => 'اردو',
      'ar' => l.moreLanguageArabic,
      _ => l.languageSystem,
    };
    final appearance = switch (mode) {
      ThemeMode.system => l.themeSystem,
      ThemeMode.light => l.themeLight,
      ThemeMode.dark => l.themeDark,
    };

    return NoorBackdrop(
      palette: palette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text('Settings', style: TextStyle(
            color: palette.text, fontWeight: FontWeight.w800, fontSize: 24,
          )),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md, NoorSpacing.xs, NoorSpacing.md, NoorSpacing.xl,
          ),
          children: [
            const SizedBox(height: NoorSpacing.xs),
            Center(child: Text(
              'Make Noor feel right for you',
              style: TextStyle(color: palette.muted, fontSize: 14),
            )),
            const SizedBox(height: NoorSpacing.md),
            _SettingsRow(
              icon: Icons.person_outline_rounded,
              title: l.moreMyInfo,
              subtitle: l.morePersonalDetails,
              palette: palette,
              onTap: () => context.push('/my-info'),
              prominent: true,
            ),
            const SizedBox(height: NoorSpacing.md),
            _SettingsSection(title: 'PREFERENCES', palette: palette),
            _SettingsRow(
              icon: Icons.palette_outlined,
              title: l.appearance,
              subtitle: appearance,
              palette: palette,
              onTap: () => _showAppearance(context, ref, mode),
            ),
            _SettingsRow(
              icon: Icons.language_rounded,
              title: l.language,
              subtitle: language,
              palette: palette,
              onTap: () => _showLanguage(context, ref, locale?.languageCode ?? 'system'),
            ),
            const SizedBox(height: NoorSpacing.md),
            _SettingsSection(title: 'READING & WORSHIP', palette: palette),
            _SettingsRow(
              icon: Icons.menu_book_rounded,
              title: 'Quran settings',
              subtitle: 'Script, translations and reading layout',
              palette: palette,
              onTap: () => context.push('/quran/settings'),
            ),
            _SettingsRow(
              icon: Icons.mosque_rounded,
              title: l.prayerSettings,
              subtitle: 'Calculation, Asr method and notifications',
              palette: palette,
              onTap: () => context.push('/more/prayer-settings'),
            ),
            _SettingsRow(
              icon: Icons.wallpaper_rounded,
              title: 'Wallpaper settings',
              subtitle: 'Live wallpaper and text appearance',
              palette: palette,
              onTap: () => context.push('/wallpaper/auto'),
            ),
            const SizedBox(height: NoorSpacing.md),
            _SettingsSection(title: 'APP & DATA', palette: palette),
            _SettingsRow(
              icon: Icons.storage_outlined,
              title: l.moreStorageDownloads,
              palette: palette,
              onTap: () => context.push('/more/storage'),
              compact: true,
            ),
            _SettingsRow(
              icon: Icons.backup_outlined,
              title: l.moreBackupRestore,
              palette: palette,
              onTap: () => context.push('/more/backup'),
              compact: true,
            ),
            _SettingsRow(
              icon: Icons.verified_outlined,
              title: l.itemSources,
              palette: palette,
              onTap: () => context.push('/more/sources'),
              compact: true,
            ),
            _SettingsRow(
              icon: Icons.info_outline_rounded,
              title: l.aboutTitle,
              palette: palette,
              onTap: () => context.push('/more/about'),
              compact: true,
              showDivider: false,
            ),
            const SizedBox(height: NoorSpacing.lg),
            Center(child: Column(children: [
              Text('Noor Quran', style: TextStyle(
                color: palette.text, fontSize: 17, fontWeight: FontWeight.w800,
              )),
              const SizedBox(height: 3),
              Text('A quieter daily connection with the Quran',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ])),
          ],
        ),
      ),
    );
  }

  Future<void> _showAppearance(
    BuildContext context, WidgetRef ref, ThemeMode current,
  ) async {
    final l = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.appearance, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 14),
            for (final item in [
              (ThemeMode.system, l.themeSystem, Icons.brightness_auto_rounded),
              (ThemeMode.light, l.themeLight, Icons.light_mode_outlined),
              (ThemeMode.dark, l.themeDark, Icons.dark_mode_outlined),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(item.$3),
                title: Text(item.$2),
                trailing: current == item.$1 ? const Icon(Icons.check_rounded) : null,
                onTap: () {
                  ref.read(themeModeProvider.notifier).setMode(item.$1);
                  Navigator.pop(sheetContext);
                },
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _showLanguage(
    BuildContext context, WidgetRef ref, String current,
  ) async {
    final l = AppLocalizations.of(context);
    final options = <(String, String)>[
      ('system', l.languageSystem),
      ('en', l.moreLanguageEnglish),
      ('ur', 'اردو'),
      ('ar', l.moreLanguageArabic),
    ];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.language, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 14),
            for (final item in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.$2),
                trailing: current == item.$1 ? const Icon(Icons.check_rounded) : null,
                onTap: () {
                  ref.read(localeProvider.notifier).setLocale(
                    item.$1 == 'system' ? null : Locale(item.$1),
                  );
                  Navigator.pop(sheetContext);
                },
              ),
          ]),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.palette});
  final String title;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: NoorSpacing.xs, top: NoorSpacing.xs),
    child: Text(title, style: TextStyle(
      color: palette.accentText, fontSize: 12, fontWeight: FontWeight.w800,
      letterSpacing: 1.15,
    )),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.palette,
    required this.onTap,
    this.subtitle,
    this.prominent = false,
    this.compact = false,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final NoorReaderPalette palette;
  final VoidCallback onTap;
  final bool prominent;
  final bool compact;
  final bool showDivider;

  @override
  Widget build(BuildContext context) => Column(children: [
    ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: compact ? 8 : 4, vertical: compact ? 0 : 2),
      minLeadingWidth: 42,
      leading: Container(
        width: compact ? 38 : 44,
        height: compact ? 38 : 44,
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.13),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: palette.accentText, size: compact ? 20 : 23),
      ),
      title: Text(title, style: TextStyle(
        color: palette.text, fontWeight: prominent ? FontWeight.w800 : FontWeight.w600,
        fontSize: compact ? 14 : 15,
      )),
      subtitle: subtitle == null ? null : Text(subtitle!,
        style: TextStyle(color: palette.muted, fontSize: 12),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: palette.accentText, size: 24),
      onTap: onTap,
    ),
    if (showDivider) Divider(height: 1, indent: compact ? 54 : 58, color: palette.line),
  ]);
}
