import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/bookmark_providers.dart';
import '../data/quran_models.dart';
import '../data/quran_providers.dart';
import '../data/reader_settings.dart';
import '../data/reading_position.dart';
import '../data/surah_names.dart';
import 'quran_text_style.dart';

/// Used to open the previous surah at its last ayah (clamped on arrival).
const _lastAyahSentinel = 9999;

class SurahScreen extends ConsumerStatefulWidget {
  const SurahScreen({super.key, required this.number, this.initialAyah});
  final int number;
  final int? initialAyah;

  @override
  ConsumerState<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends ConsumerState<SurahScreen> {
  late int _ayah;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    final last = ref.read(lastReadProvider);
    _ayah =
        widget.initialAyah ??
        (last != null && last.surah == widget.number ? last.ayah : 1);
    if (_ayah < 1) _ayah = 1;
  }

  void _persist(int a) =>
      unawaited(ref.read(lastReadProvider.notifier).save(widget.number, a));

  void _setAyah(int a) {
    if (a == _ayah) return;
    setState(() => _ayah = a);
    _persist(a);
  }

  Future<void> _toggleBookmark(bool marked) async {
    final repo = ref.read(bookmarkRepositoryProvider);
    if (marked) {
      await repo.remove(widget.number, _ayah);
    } else {
      await repo.add(widget.number, _ayah);
    }
    ref.invalidate(bookmarksProvider);
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => const _SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final n = widget.number;
    final valid = n >= 1 && n <= surahNames.length;
    final name = valid ? surahNames[n - 1] : '';
    final settings = ref.watch(readerSettingsProvider);
    final ayahs = ref.watch(surahAyahsProvider(n));
    final bismillah = ref
        .watch(bismillahProvider)
        .maybeWhen(data: (v) => v, orElse: () => null);
    final showBismillah = n != 1 && n != 9 ? bismillah : null;
    final continuous = settings.mode == ReadingMode.continuous;
    final bookmarks = ref
        .watch(bookmarksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <Bookmark>[]);
    final marked = bookmarks.any((b) => b.surah == n && b.ayah == _ayah);

    return Scaffold(
      appBar: AppBar(
        title: Text('${l.surahWord} $n · $name'),
        actions: [
          IconButton(
            tooltip: marked ? 'Remove bookmark' : 'Bookmark ayah $_ayah',
            icon: Icon(
              marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            ),
            onPressed: () => unawaited(_toggleBookmark(marked)),
          ),
          IconButton(
            tooltip: continuous ? 'Ayah by ayah' : 'Continuous',
            icon: Icon(
              continuous
                  ? Icons.view_carousel_outlined
                  : Icons.view_agenda_outlined,
            ),
            onPressed: () => ref
                .read(readerSettingsProvider.notifier)
                .setMode(
                  continuous ? ReadingMode.ayahByAyah : ReadingMode.continuous,
                ),
          ),
          IconButton(
            tooltip: 'Reading settings',
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: ayahs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(child: Text(l.quranNotInstalled));
          }
          if (!_opened) {
            _opened = true;
            if (_ayah > list.length) _ayah = list.length;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _persist(_ayah);
            });
          }
          if (continuous) {
            return _ContinuousView(
              ayahs: list,
              current: _ayah,
              size: settings.arabicSize,
              height: settings.lineHeight,
              bismillah: showBismillah,
              credit: l.quranCredit,
              onVisibleAyah: _setAyah,
            );
          }
          return _AyahView(
            ayahs: list,
            surah: n,
            current: _ayah,
            size: settings.arabicSize,
            height: settings.lineHeight,
            bismillah: showBismillah,
            onSelect: _setAyah,
            onPrevSurah: n > 1
                ? () => context.pushReplacement(
                    '/quran/surah/${n - 1}?ayah=$_lastAyahSentinel',
                  )
                : null,
            onNextSurah: n < 114
                ? () => context.pushReplacement('/quran/surah/${n + 1}?ayah=1')
                : null,
          );
        },
      ),
    );
  }
}

class _ContinuousView extends StatefulWidget {
  const _ContinuousView({
    required this.ayahs,
    required this.current,
    required this.size,
    required this.height,
    required this.bismillah,
    required this.credit,
    required this.onVisibleAyah,
  });
  final List<Ayah> ayahs;
  final int current;
  final double size;
  final double height;
  final String? bismillah;
  final String credit;
  final ValueChanged<int> onVisibleAyah;

  @override
  State<_ContinuousView> createState() => _ContinuousViewState();
}

class _ContinuousViewState extends State<_ContinuousView> {
  final _viewKey = GlobalKey();
  late final List<GlobalKey> _keys = List.generate(
    widget.ayahs.length,
    (_) => GlobalKey(),
  );

  @override
  void initState() {
    super.initState();
    _scheduleReveal();
  }

  @override
  void didUpdateWidget(_ContinuousView old) {
    super.didUpdateWidget(old);
    if (old.size != widget.size || old.height != widget.height) {
      _scheduleReveal();
    }
  }

  /// Re-anchors the scroll position to the current ayah after a layout change.
  void _scheduleReveal() {
    if (widget.current <= 1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _keys[widget.current - 1].currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0);
    });
  }

  int? _firstVisible() {
    final view = _viewKey.currentContext?.findRenderObject();
    if (view is! RenderBox) return null;
    for (var i = 0; i < _keys.length; i++) {
      final o = _keys[i].currentContext?.findRenderObject();
      if (o is! RenderBox || !o.attached) continue;
      final top = o.localToGlobal(Offset.zero, ancestor: view).dy;
      if (top + o.size.height > 8) return i + 1;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final style = uthmaniQuranStyle(size: widget.size, height: widget.height);
    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        final a = _firstVisible();
        if (a != null) widget.onVisibleAyah(a);
        return false;
      },
      child: SingleChildScrollView(
        key: _viewKey,
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.bismillah != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  widget.bismillah!,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: style,
                ),
              ),
            for (var i = 0; i < widget.ayahs.length; i++)
              _AyahTile(key: _keys[i], ayah: widget.ayahs[i], style: style),
            _Credit(text: widget.credit),
          ],
        ),
      ),
    );
  }
}

class _AyahTile extends StatelessWidget {
  const _AyahTile({super.key, required this.ayah, required this.style});
  final Ayah ayah;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(ayah.text, style: style)),
            const SizedBox(width: 10),
            CircleAvatar(
              radius: 14,
              backgroundColor: cs.primary.withValues(alpha: 0.12),
              child: Text(
                '${ayah.number}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AyahView extends StatelessWidget {
  const _AyahView({
    required this.ayahs,
    required this.surah,
    required this.current,
    required this.size,
    required this.height,
    required this.bismillah,
    required this.onSelect,
    required this.onPrevSurah,
    required this.onNextSurah,
  });
  final List<Ayah> ayahs;
  final int surah;
  final int current;
  final double size;
  final double height;
  final String? bismillah;
  final ValueChanged<int> onSelect;
  final VoidCallback? onPrevSurah;
  final VoidCallback? onNextSurah;

  Future<void> _jump(BuildContext context) async {
    final target = await showDialog<int>(
      context: context,
      builder: (_) => _JumpDialog(count: ayahs.length),
    );
    if (target != null) onSelect(target);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final count = ayahs.length;
    final ayah = ayahs[(current.clamp(1, count)) - 1];
    final style = uthmaniQuranStyle(size: size, height: height);
    final VoidCallback? prev = current > 1
        ? () => onSelect(current - 1)
        : onPrevSurah;
    final VoidCallback? next = current < count
        ? () => onSelect(current + 1)
        : onNextSurah;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(NoorSpacing.md),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (current == 1 && bismillah != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      bismillah!,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: style,
                    ),
                  ),
                Text(
                  ayah.text,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: style,
                ),
                const SizedBox(height: 12),
                Text(
                  '$surah:${ayah.number}',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: current > 1 ? 'Previous ayah' : 'Previous surah',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: prev,
                ),
                TextButton(
                  onPressed: () => _jump(context),
                  child: Text('${ayah.number} / $count'),
                ),
                IconButton(
                  tooltip: current < count ? 'Next ayah' : 'Next surah',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: next,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _JumpDialog extends StatefulWidget {
  const _JumpDialog({required this.count});
  final int count;

  @override
  State<_JumpDialog> createState() => _JumpDialogState();
}

class _JumpDialogState extends State<_JumpDialog> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = int.tryParse(_c.text.trim());
    if (v == null || v < 1 || v > widget.count) {
      setState(() => _error = 'Enter a number from 1 to ${widget.count}');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Go to ayah'),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          hintText: '1 – ${widget.count}',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Go')),
      ],
    );
  }
}

class _SettingsSheet extends ConsumerWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(readerSettingsProvider);
    final n = ref.read(readerSettingsProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Arabic size: ${s.arabicSize.round()}'),
            Slider(
              value: s.arabicSize,
              min: ReaderSettings.minArabicSize,
              max: ReaderSettings.maxArabicSize,
              onChanged: n.setArabicSize,
            ),
            Text('Line height: ${s.lineHeight.toStringAsFixed(1)}'),
            Slider(
              value: s.lineHeight,
              min: ReaderSettings.minLineHeight,
              max: ReaderSettings.maxLineHeight,
              onChanged: n.setLineHeight,
            ),
          ],
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: TextStyle(color: cs.onSurfaceVariant, height: 1.5)),
          const SizedBox(height: 6),
          SelectableText(
            'https://tanzil.net',
            style: TextStyle(color: cs.primary),
          ),
        ],
      ),
    );
  }
}
