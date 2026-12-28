import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';

/// A device-local, manual Quran completion plan. It never guesses reading
/// progress from bookmarks or scroll position.
class QuranPlanScreen extends ConsumerStatefulWidget {
  const QuranPlanScreen({super.key, this.today});

  /// Injectable date keeps date and streak tests deterministic.
  final DateTime? today;

  @override
  ConsumerState<QuranPlanScreen> createState() => _QuranPlanScreenState();
}

class _QuranPlanScreenState extends ConsumerState<QuranPlanScreen> {
  static const _pagesKey = 'quran.plan.completedPages';
  static const _targetKey = 'quran.plan.targetDate';
  static const _historyKey = 'quran.plan.dailyPages';

  late final DateTime _today;
  late int _completed;
  late DateTime _targetDate;
  late Map<String, int> _history;

  String _key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  @override
  void initState() {
    super.initState();
    _today = _day(widget.today ?? DateTime.now());
    final prefs = ref.read(sharedPrefsProvider);
    _completed = (prefs.getInt(_pagesKey) ?? 0).clamp(0, 604);
    final savedTarget = prefs.getInt(_targetKey);
    _targetDate = savedTarget == null
        ? _today.add(const Duration(days: 30))
        : _day(DateTime.fromMillisecondsSinceEpoch(savedTarget));
    if (!_targetDate.isAfter(_today)) {
      _targetDate = _today.add(const Duration(days: 1));
    }
    _history = <String, int>{};
    final raw = prefs.getString(_historyKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final key = entry.key;
            final value = entry.value;
            if (key is String && value is int && value >= 0) {
              _history[key] = value;
            }
          }
        }
      } on FormatException {
        // A damaged progress history must not prevent opening the reader.
      }
    }
  }

  int get _todayPages => _history[_key(_today)] ?? 0;
  int get _remaining => 604 - _completed;
  int get _daysLeft => _targetDate.difference(_today).inDays + 1;
  int get _dailyGoal => _remaining == 0 ? 0 : (_remaining + _daysLeft - 1) ~/ _daysLeft;

  int get _streak {
    var streak = 0;
    var day = _today;
    while ((_history[_key(day)] ?? 0) > 0) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> _save() async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setInt(_pagesKey, _completed);
    await prefs.setInt(_targetKey, _targetDate.millisecondsSinceEpoch);
    await prefs.setString(_historyKey, jsonEncode(_history));
  }

  Future<void> _recordPages(int amount) async {
    final next = (_completed + amount).clamp(0, 604);
    final actual = next - _completed;
    if (actual == 0) return;
    setState(() {
      _completed = next;
      _history[_key(_today)] = ((_history[_key(_today)] ?? 0) + actual);
    });
    await _save();
  }

  Future<void> _chooseTargetDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: _today.add(const Duration(days: 1)),
      lastDate: _today.add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() => _targetDate = _day(picked));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = _completed / 604;
    final todayDate = DateFormat('EEEE, d MMMM y').format(_today);
    final targetLabel = DateFormat('d MMM y').format(_targetDate);
    final recentDays = List<DateTime>.generate(
      7,
      (index) => _today.subtract(Duration(days: 6 - index)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Quran reading plan')),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Container(
            padding: const EdgeInsets.all(NoorSpacing.lg),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF145B45), Color(0xFF0B342B)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFD8B66A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your Quran journey',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_completed / 604 pages',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFD8B66A)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(progress * 100).round()}% complete · $_remaining pages left',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Target completion date'),
              subtitle: Text('$targetLabel · $_daysLeft days including today'),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _chooseTargetDate,
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Row(
            children: [
              Expanded(child: _StatCard(label: 'Daily goal', value: '$_dailyGoal pages')),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(child: _StatCard(label: 'Today read', value: '$_todayPages pages')),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(child: _StatCard(label: 'Reading streak', value: '$_streak days')),
            ],
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text('Record your reading', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            todayDate,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: NoorSpacing.md),
          Wrap(
            spacing: NoorSpacing.sm,
            runSpacing: NoorSpacing.sm,
            children: [
              for (final amount in [1, 5, 10])
                FilledButton.tonal(
                  onPressed: _remaining == 0 ? null : () => _recordPages(amount),
                  child: Text('+$amount pages'),
                ),
            ],
          ),
          const SizedBox(height: NoorSpacing.sm),
          OutlinedButton.icon(
            onPressed: _todayPages == 0 ? null : () => _recordPages(-1),
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Undo 1 page'),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text('Last 7 days', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: NoorSpacing.xs),
          Card(
            child: Column(
              children: [
                for (final day in recentDays)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(DateFormat('EEE, d MMM').format(day)),
                    trailing: Text(
                      '${_history[_key(day)] ?? 0} pages',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            'Progress is recorded manually and stored on this device. '
            'Noor does not assume that opening or scrolling through a page '
            'means you have completed its reading.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    ),
  );
}
