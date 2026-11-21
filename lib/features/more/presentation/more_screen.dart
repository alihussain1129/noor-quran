import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/theme_controller.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  static const _items = <(IconData, String, String)>[
    (Icons.auto_stories_rounded, 'Hadith', 'M10'),
    (Icons.favorite_border_rounded, 'Duas & Adhkar', 'M10'),
    (Icons.explore_rounded, 'Qibla', 'M11'),
    (Icons.calendar_month_rounded, 'Islamic calendar', 'M11'),
    (Icons.nightlight_round, 'Ramadan', 'M11'),
    (Icons.headphones_rounded, 'Audio library', 'M3'),
    (Icons.bookmark_border_rounded, 'Bookmarks', 'M3'),
    (Icons.family_restroom_rounded, 'Family preferences', 'M12'),
    (Icons.verified_outlined, 'Content sources & licences', 'M2'),
    (Icons.info_outline_rounded, 'About Noor', 'M1'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final mode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'More',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Text(
            'Appearance',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_rounded),
                label: Text('System'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_rounded),
                label: Text('Light'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_rounded),
                label: Text('Dark'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setMode(s.first),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text(
            'Sections',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Card(
            child: Column(
              children: [
                for (final item in _items)
                  ListTile(
                    leading: Icon(item.$1, color: cs.primary),
                    title: Text(item.$2),
                    trailing: Text(
                      item.$3,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
