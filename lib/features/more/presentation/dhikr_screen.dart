import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/dhikr_store.dart';

/// Screen labels only. No dhikr, dua or Quran text lives here: counter names
/// are typed by the user.
const dhikrStrings = <String, Map<String, String>>{
  'en': {
    'title': 'Dhikr',
    'add': 'New counter',
    'newCounter': 'New counter',
    'editCounter': 'Edit counter',
    'name': 'Name',
    'target': 'Target (optional)',
    'save': 'Save',
    'cancel': 'Cancel',
    'delete': 'Delete',
    'reset': 'Reset',
    'edit': 'Edit',
    'corrupt': 'Saved counters could not be read. They were kept aside and not deleted.',
    'resetQ': 'Reset this counter to zero? Your history is kept.',
    'deleteQ': 'Delete this counter and its history?',
    'empty': 'No counters yet. Create one and type its name yourself.',
    'today': 'Today',
    'total': 'Total',
    'history': 'Last 7 days',
    'tap': 'Tap to count',
    'decrease': 'Decrease by one',
    'nameRequired': 'A name is required.',
    'targetInvalid':
        'Target must be a whole number from 0 to 100000 (0 means no target).',
    'targetReached': 'Target reached',
    'saveFailed': 'Could not save. Try again.',
  },
  'ur': {
    'title': 'ذکر',
    'add': 'نیا کاؤنٹر',
    'newCounter': 'نیا کاؤنٹر',
    'editCounter': 'کاؤنٹر میں ترمیم',
    'name': 'نام',
    'target': 'ہدف (اختیاری)',
    'save': 'محفوظ کریں',
    'cancel': 'منسوخ',
    'delete': 'حذف کریں',
    'reset': 'ری سیٹ',
    'edit': 'ترمیم',
    'corrupt': 'محفوظ شدہ کاؤنٹرز پڑھے نہیں جا سکے۔ انہیں الگ محفوظ رکھا گیا ہے، حذف نہیں کیا گیا۔',
    'resetQ': 'یہ کاؤنٹر صفر کریں؟ آپ کی تاریخ محفوظ رہے گی۔',
    'deleteQ': 'یہ کاؤنٹر اور اس کی تاریخ حذف کریں؟',
    'empty': 'ابھی کوئی کاؤنٹر نہیں۔ نیا بنائیں اور نام خود لکھیں۔',
    'today': 'آج',
    'total': 'کل',
    'history': 'پچھلے 7 دن',
    'tap': 'گننے کے لیے ٹیپ کریں',
    'decrease': 'ایک کم کریں',
    'nameRequired': 'نام ضروری ہے۔',
    'targetInvalid':
        'ہدف 0 سے 100000 تک پورا عدد ہونا چاہیے (0 کا مطلب کوئی ہدف نہیں)۔',
    'targetReached': 'ہدف پورا ہوا',
    'saveFailed': 'محفوظ نہیں ہو سکا۔ دوبارہ کوشش کریں۔',
  },
  'ar': {
    'title': 'الذكر',
    'add': 'عدّاد جديد',
    'newCounter': 'عدّاد جديد',
    'editCounter': 'تعديل العدّاد',
    'name': 'الاسم',
    'target': 'الهدف (اختياري)',
    'save': 'حفظ',
    'cancel': 'إلغاء',
    'delete': 'حذف',
    'reset': 'إعادة تعيين',
    'edit': 'تعديل',
    'corrupt': 'تعذّرت قراءة العدّادات المحفوظة. حُفظت جانبًا ولم تُحذف.',
    'resetQ': 'إعادة هذا العدّاد إلى الصفر؟ يبقى السجل محفوظًا.',
    'deleteQ': 'حذف هذا العدّاد وسجلّه؟',
    'empty': 'لا توجد عدّادات بعد. أنشئ واحدًا واكتب اسمه بنفسك.',
    'today': 'اليوم',
    'total': 'المجموع',
    'history': 'آخر 7 أيام',
    'tap': 'اضغط للعدّ',
    'decrease': 'إنقاص واحد',
    'nameRequired': 'الاسم مطلوب.',
    'targetInvalid':
        'يجب أن يكون الهدف عددًا صحيحًا من 0 إلى 100000 (0 يعني بلا هدف).',
    'targetReached': 'تم بلوغ الهدف',
    'saveFailed': 'تعذّر الحفظ. حاول مرة أخرى.',
  },
};

String dhikrText(String lang, String key) =>
    dhikrStrings[lang]?[key] ?? dhikrStrings['en']![key] ?? key;

String _t(BuildContext context, String key) =>
    dhikrText(Localizations.localeOf(context).languageCode, key);

class _Edit {
  const _Edit(this.name, this.target);
  final String name;
  final int target;
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.title, this.name = '', this.target = 0});

  final String title;
  final String name;
  final int target;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _target = TextEditingController(
    text: widget.target > 0 ? '${widget.target}' : '',
  );
  String? _nameErr;
  String? _targetErr;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _submit() {
    final n = _name.text.trim();
    final raw = _target.text.trim();
    final tg = raw.isEmpty ? 0 : int.tryParse(raw);
    final nameErr = n.isEmpty ? _t(context, 'nameRequired') : null;
    final targetErr = (tg == null || tg < 0 || tg > dhikrMaxTarget)
        ? _t(context, 'targetInvalid')
        : null;
    setState(() {
      _nameErr = nameErr;
      _targetErr = targetErr;
    });
    if (nameErr != null || targetErr != null) return;
    Navigator.of(context).pop(_Edit(n, tg!));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              maxLength: dhikrMaxNameLength,
              autofocus: true,
              decoration: InputDecoration(
                labelText: _t(context, 'name'),
                errorText: _nameErr,
                counterText: '',
              ),
            ),
            const SizedBox(height: NoorSpacing.sm),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _t(context, 'target'),
                errorText: _targetErr,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_t(context, 'cancel')),
        ),
        TextButton(onPressed: _submit, child: Text(_t(context, 'save'))),
      ],
    );
  }
}

Future<bool> _confirm(
  BuildContext context,
  String message,
  String action,
) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text(_t(c, 'cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.of(c).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r == true;
}

/// Rebuilds a screen when the local date changes: one timer for the next
/// midnight (re-armed each time) and a refresh when the app resumes.
class _MidnightWatcher with WidgetsBindingObserver {
  _MidnightWatcher(this._clock, this._onChange) {
    WidgetsBinding.instance.addObserver(this);
    _arm();
  }

  final DateTime Function() _clock;
  final VoidCallback _onChange;
  Timer? _timer;

  void _arm() {
    _timer?.cancel();
    final now = _clock();
    final next = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(next.difference(now), () {
      _onChange();
      _arm();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _onChange();
      _arm();
    }
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}

class DhikrScreen extends ConsumerStatefulWidget {
  const DhikrScreen({super.key});

  @override
  ConsumerState<DhikrScreen> createState() => _DhikrScreenState();
}

class _DhikrScreenState extends ConsumerState<DhikrScreen> {
  late final _MidnightWatcher _midnight;

  @override
  void initState() {
    super.initState();
    _midnight = _MidnightWatcher(ref.read(dhikrClockProvider), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _midnight.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add() async {
    final r = await showDialog<_Edit>(
      context: context,
      builder: (_) => _EditDialog(title: _t(context, 'newCounter')),
    );
    if (r == null || !mounted) return;
    try {
      await ref.read(dhikrStoreProvider).create(r.name, target: r.target);
    } on InvalidDhikr {
      if (mounted) _snack(_t(context, 'saveFailed'));
    }
    if (mounted) setState(() {});
  }

  Future<void> _open(String id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => DhikrCounterScreen(id: id)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = ref.watch(dhikrStoreProvider);
    final list = store.counters;
    final today = store.todayKey;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _t(context, 'title'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      bottomNavigationBar: store.corruptDataKept
          ? SafeArea(
              child: Material(
                key: const Key('dhikr-corrupt-note'),
                color: cs.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  child: Text(
                    _t(context, 'corrupt'),
                    style: TextStyle(color: cs.onErrorContainer, height: 1.4),
                  ),
                ),
              ),
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('dhikr-add'),
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: Text(_t(context, 'add')),
      ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(NoorSpacing.lg),
                child: Text(
                  _t(context, 'empty'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                NoorSpacing.md,
                NoorSpacing.md,
                96,
              ),
              itemCount: list.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: NoorSpacing.md),
                    padding: const EdgeInsets.all(NoorSpacing.md),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: cs.secondary.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t(context, 'today'),
                                style: TextStyle(
                                  color: cs.onPrimary.withValues(alpha: 0.8),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${store.todayTotal()}',
                                style: TextStyle(
                                  color: cs.onPrimary,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${list.length} counters',
                                style: TextStyle(
                                  color: cs.onPrimary.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.spa_outlined,
                          color: cs.secondary,
                          size: 42,
                        ),
                      ],
                    ),
                  );
                }
                final c = list[i - 1];
                final target = c.hasTarget ? ' / ${c.target}' : '';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_t(context, 'today')}: ${c.todayCount(today)}'
                          ' · ${_t(context, 'total')}: ${c.count}$target',
                        ),
                        if (c.hasTarget)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: LinearProgressIndicator(value: c.progress),
                          ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => unawaited(_open(c.id)),
                  ),
                );
              },
            ),
    );
  }
}

class DhikrCounterScreen extends ConsumerStatefulWidget {
  const DhikrCounterScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<DhikrCounterScreen> createState() => _DhikrCounterState();
}

class _DhikrCounterState extends ConsumerState<DhikrCounterScreen> {
  late final _MidnightWatcher _midnight;

  @override
  void initState() {
    super.initState();
    _midnight = _MidnightWatcher(ref.read(dhikrClockProvider), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _midnight.dispose();
    super.dispose();
  }

  DhikrStore get _store => ref.read(dhikrStoreProvider);

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> f) async {
    setState(() {});
    try {
      await f;
    } on InvalidDhikr {
      if (mounted) _snack(_t(context, 'saveFailed'));
    }
  }

  Future<void> _tap() async {
    unawaited(HapticFeedback.selectionClick());
    await _run(_store.increment(widget.id));
  }

  Future<void> _edit(DhikrCounter c) async {
    final r = await showDialog<_Edit>(
      context: context,
      builder: (_) => _EditDialog(
        title: _t(context, 'editCounter'),
        name: c.name,
        target: c.target,
      ),
    );
    if (r == null || !mounted) return;
    await _run(_store.update(widget.id, name: r.name, target: r.target));
  }

  Future<void> _reset() async {
    if (!await _confirm(context, _t(context, 'resetQ'), _t(context, 'reset'))) {
      return;
    }
    if (!mounted) return;
    await _run(_store.reset(widget.id));
  }

  Future<void> _delete() async {
    if (!await _confirm(
      context,
      _t(context, 'deleteQ'),
      _t(context, 'delete'),
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await _store.delete(widget.id);
    } on InvalidDhikr {
      if (mounted) _snack(_t(context, 'saveFailed'));
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = _store.byId(widget.id);
    if (c == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final today = _store.todayKey;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: _t(context, 'edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _edit(c),
          ),
          IconButton(
            tooltip: _t(context, 'reset'),
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: _reset,
          ),
          IconButton(
            tooltip: _t(context, 'delete'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _delete,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${c.count}',
                key: const Key('dhikr-count'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (c.hasTarget) ...[
                Text(
                  '/ ${c.target}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: NoorSpacing.sm),
                LinearProgressIndicator(value: c.progress),
              ],
              if (c.targetReached)
                Padding(
                  padding: const EdgeInsets.only(top: NoorSpacing.sm),
                  child: Text(
                    _t(context, 'targetReached'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: NoorSpacing.lg),
              Center(
                child: Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: '${_t(context, 'tap')}: ${c.name}, ${c.count}',
                  child: Material(
                    color: cs.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const Key('dhikr-tap'),
                      customBorder: const CircleBorder(),
                      onTap: _tap,
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: Center(
                          child: Icon(
                            Icons.touch_app_rounded,
                            size: 64,
                            color: cs.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: NoorSpacing.md),
              Center(
                child: IconButton.filledTonal(
                  tooltip: _t(context, 'decrease'),
                  icon: const Icon(Icons.remove_rounded),
                  onPressed: () => _run(_store.decrement(widget.id)),
                ),
              ),
              const SizedBox(height: NoorSpacing.lg),
              Text(
                _t(context, 'history'),
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: NoorSpacing.sm),
              for (final h in _store.lastDays(c, 7))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          h.day == today
                              ? '${_t(context, 'today')} (${h.day})'
                              : h.day,
                        ),
                      ),
                      Text(
                        '${h.count}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
