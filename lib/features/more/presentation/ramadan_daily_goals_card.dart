import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import 'hijri_widgets.dart';

/// A private, optional checklist for personal Ramadan goals. Values are stored
/// locally by Gregorian day and remain available offline.
class RamadanDailyGoalsCard extends ConsumerStatefulWidget {
  const RamadanDailyGoalsCard({super.key, required this.day});

  final DateTime day;

  @override
  ConsumerState<RamadanDailyGoalsCard> createState() =>
      _RamadanDailyGoalsCardState();
}

class _RamadanDailyGoalsCardState
    extends ConsumerState<RamadanDailyGoalsCard> {
  static const _goals = <(String, String, IconData)>[
    ('quran', 'Read or listen to Quran', Icons.menu_book_rounded),
    ('prayer', 'Complete my prayer goals', Icons.account_balance_rounded),
    ('taraweeh', 'Taraweeh or night prayer', Icons.nightlight_round),
    ('dhikr', 'Dhikr and remembrance', Icons.auto_awesome_rounded),
    ('dua', 'Make personal duas', Icons.volunteer_activism_rounded),
    ('charity', 'One act of kindness or charity', Icons.favorite_border_rounded),
  ];

  late final String _dayKey;
  late final Map<String, bool> _checked;

  @override
  void initState() {
    super.initState();
    final d = widget.day;
    _dayKey =
        '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    final prefs = ref.read(sharedPrefsProvider);
    _checked = {
      for (final goal in _goals)
        goal.$1: prefs.getBool('ramadan.goal.$_dayKey.${goal.$1}') ?? false,
    };
  }

  Future<void> _set(String id, bool value) async {
    setState(() => _checked[id] = value);
    await ref
        .read(sharedPrefsProvider)
        .setBool('ramadan.goal.$_dayKey.$id', value);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final done = _checked.values.where((v) => v).length;
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              NoorSpacing.sm,
              NoorSpacing.md,
              0,
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'My goals for today',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '$done of ${_goals.length}',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: done / _goals.length,
                minHeight: 6,
              ),
            ),
          ),
          for (final goal in _goals)
            CheckboxListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: NoorSpacing.sm,
              ),
              controlAffinity: ListTileControlAffinity.leading,
              secondary: Icon(goal.$3, color: cs.primary),
              title: Text(goal.$2),
              value: _checked[goal.$1] ?? false,
              onChanged: (v) {
                if (v != null) _set(goal.$1, v);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              0,
              NoorSpacing.md,
              NoorSpacing.sm,
            ),
            child: Text(
              'These are personal reminders, not a measure of faith. '
              'Choose what is manageable for you.',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
