import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import 'hijri_widgets.dart';

/// Optional private fasting check-in. It records no score and makes no
/// assumptions about why a person did or did not fast.
class RamadanFastingLogCard extends ConsumerStatefulWidget {
  const RamadanFastingLogCard({super.key, required this.day});

  final DateTime day;

  @override
  ConsumerState<RamadanFastingLogCard> createState() =>
      _RamadanFastingLogCardState();
}

class _RamadanFastingLogCardState
    extends ConsumerState<RamadanFastingLogCard> {
  late final String _statusKey;
  late final String _noteKey;
  late String _status;
  late final TextEditingController _noteController;

  static const _statuses = <String, String>{
    'unrecorded': 'Not recorded',
    'completed': 'Fast completed',
    'not_fasting': 'Not fasting today',
    'skip': 'Skip this day',
  };

  @override
  void initState() {
    super.initState();
    final d = widget.day;
    final dayKey =
        '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    _statusKey = 'ramadan.fast.status.$dayKey';
    _noteKey = 'ramadan.fast.note.$dayKey';
    final prefs = ref.read(sharedPrefsProvider);
    _status = _statuses.containsKey(prefs.getString(_statusKey))
        ? prefs.getString(_statusKey)!
        : 'unrecorded';
    _noteController = TextEditingController(
      text: prefs.getString(_noteKey) ?? '',
    );
  }

  Future<void> _saveStatus(String? value) async {
    if (value == null || !_statuses.containsKey(value)) return;
    setState(() => _status = value);
    await ref.read(sharedPrefsProvider).setString(_statusKey, value);
  }

  Future<void> _saveNote(String value) async {
    await ref.read(sharedPrefsProvider).setString(_noteKey, value);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              IconBadge(Icons.edit_calendar_outlined),
              SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  'My fasting check-in',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.sm),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(
              labelText: "Today's status",
              border: OutlineInputBorder(),
            ),
            items: [
              for (final entry in _statuses.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
            ],
            onChanged: _saveStatus,
          ),
          const SizedBox(height: NoorSpacing.md),
          TextField(
            controller: _noteController,
            maxLength: 160,
            maxLines: 2,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Private note (optional)',
              hintText: 'A thought or reminder for today',
              border: OutlineInputBorder(),
              counterText: '',
            ),
            onChanged: _saveNote,
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            'Optional and stored on this device. This is a personal journal, '
            'not a judgement or a religious ruling.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
