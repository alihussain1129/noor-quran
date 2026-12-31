import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import 'hijri_widgets.dart';

/// A simple, local-only Quran completion tracker for Ramadan.
/// It does not infer reading progress from bookmarks or reader history.
class RamadanQuranPlanCard extends ConsumerStatefulWidget {
  const RamadanQuranPlanCard({
    super.key,
    required this.dayNumber,
    required this.ramadanLength,
  });

  final int dayNumber;
  final int ramadanLength;

  @override
  ConsumerState<RamadanQuranPlanCard> createState() =>
      _RamadanQuranPlanCardState();
}

class _RamadanQuranPlanCardState extends ConsumerState<RamadanQuranPlanCard> {
  static const _targetKey = 'ramadan.quran.targetKhatams';
  static const _completedKey = 'ramadan.quran.completedJuz';

  late int _target;
  late int _completed;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPrefsProvider);
    _target = (prefs.getInt(_targetKey) ?? 1).clamp(1, 3).toInt();
    _completed = (prefs.getInt(_completedKey) ?? 0).clamp(0, _target * 30).toInt();
  }

  Future<void> _save({int? target, int? completed}) async {
    final nextTarget = (target ?? _target).clamp(1, 3).toInt();
    final nextCompleted = (completed ?? _completed).clamp(0, nextTarget * 30).toInt();
    setState(() {
      _target = nextTarget;
      _completed = nextCompleted;
    });
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setInt(_targetKey, nextTarget);
    await prefs.setInt(_completedKey, nextCompleted);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = _target * 30;
    final daily = (total + widget.ramadanLength - 1) ~/ widget.ramadanLength;
    final suggestedByToday =
        (widget.dayNumber * total + widget.ramadanLength - 1) ~/
        widget.ramadanLength;
    final remaining = total - _completed;
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(Icons.menu_book_rounded),
              const SizedBox(width: NoorSpacing.sm),
              const Expanded(
                child: Text(
                  'Quran reading plan',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              DropdownButton<int>(
                value: _target,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1 khatam')),
                  DropdownMenuItem(value: 2, child: Text('2 khatams')),
                  DropdownMenuItem(value: 3, child: Text('3 khatams')),
                ],
                onChanged: (v) {
                  if (v != null) _save(target: v);
                },
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            'Aim for about $daily juz per day. By today, the suggested '
            'cumulative target is $suggestedByToday of $total juz.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: NoorSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _completed / total,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$_completed of $total juz completed',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Remove one juz',
                onPressed: _completed == 0
                    ? null
                    : () => _save(completed: _completed - 1),
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              IconButton(
                tooltip: 'Add one juz',
                onPressed: _completed >= total
                    ? null
                    : () => _save(completed: _completed + 1),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
          Text(
            remaining == 0
                ? 'Your selected reading target is complete.'
                : '$remaining juz remaining. Adjust the target whenever you need.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            'Progress is entered manually and stays on this device.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
