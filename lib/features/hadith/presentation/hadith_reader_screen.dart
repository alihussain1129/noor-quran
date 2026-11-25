import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../wallpaper_studio/data/hadith_layer.dart' show hadithArabicFont;
import '../data/hadith_store.dart';
import '../data/hadith_user_state.dart';

class HadithReaderScreen extends StatefulWidget {
  const HadithReaderScreen({
    super.key,
    required this.row,
    required this.collection,
    required this.store,
  });

  final HadithRow row;
  final String collection;
  final HadithStore store;

  @override
  State<HadithReaderScreen> createState() => _HadithReaderScreenState();
}

class _HadithReaderScreenState extends State<HadithReaderScreen> {
  late HadithRow _row = widget.row;
  HadithUserState? _user;
  bool _bookmarked = false;
  bool _busy = false;
  String? _prevId;
  String? _nextId;
  String? _message;
  bool _showUrdu = false;
  String? _urText;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final u = await HadithUserState.open(widget.collection);
      await u.setLastRead(_row.id);
      if (!mounted) return;
      setState(() {
        _user = u;
        _bookmarked = u.isBookmarked(_row.id);
      });
    } catch (_) {
      // Bookmarks and reading position are optional; reading still works.
    }
    await _neighbours();
  }

  Future<void> _neighbours() async {
    await _loadUrdu();
    try {
      final p = await widget.store.adjacentId(_row.id, next: false);
      final n = await widget.store.adjacentId(_row.id, next: true);
      if (!mounted) return;
      setState(() {
        _prevId = p;
        _nextId = n;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not check the neighbouring hadith.');
    }
  }

  Future<void> _go(String? id) async {
    if (id == null || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await widget.store.byId(id);
      if (r == null) throw StateError('missing');
      await _user?.setLastRead(r.id);
      if (!mounted) return;
      setState(() {
        _row = r;
        _bookmarked = _user?.isBookmarked(r.id) ?? false;
        _busy = false;
      });
      await _neighbours();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Could not open that hadith.';
      });
    }
  }

  Future<void> _loadUrdu() async {
    if (!widget.store.hasUrdu) return;
    final t = await widget.store.urduFor(_row.id);
    if (!mounted) return;
    setState(() => _urText = t);
  }

  Widget _urduCard(ColorScheme cs) {
    if (!_showUrdu) return const SizedBox.shrink();
    final t = _urText;
    return Padding(
      padding: const EdgeInsets.only(bottom: NoorSpacing.md),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (t == null)
                const Text('No Urdu translation for this hadith.')
              else
                SelectableText(
                  t,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 20, height: 2.0),
                ),
              const SizedBox(height: 8),
              Text(
                widget.store.meta['ur_note'] ?? '',
                style: TextStyle(fontSize: 12, color: cs.error),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggle() async {
    final u = _user;
    if (u == null) return;
    final now = await u.toggleBookmark(_row.id);
    if (!mounted) return;
    setState(() => _bookmarked = now);
  }

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(
        text: '${_row.ar}\n\n— ${widget.collection}, Hadith ${_row.id}',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Hadith copied')));
  }

  /// Book names come from the source file's own section list, stored in the
  /// database meta. Missing names simply are not shown.
  String? get _bookName {
    final b = _row.book;
    if (b == null) return null;
    try {
      final raw = widget.store.meta['books_json'];
      if (raw == null || raw.isEmpty) return null;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final v = m['$b'];
      return v == null || '$v'.trim().isEmpty ? null : '$v'.trim();
    } catch (_) {
      return null;
    }
  }

  Widget _tabs(ColorScheme cs) {
    Widget tab(
      String label, {
      required bool on,
      required bool enabled,
      VoidCallback? onTap,
    }) => Expanded(
      child: Tooltip(
        message: enabled ? '' : 'Translation not yet available',
        child: InkWell(
          borderRadius: BorderRadius.circular(NoorRadius.chip),
          onTap: enabled ? onTap : null,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: on ? cs.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(NoorRadius.chip),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: on
                    ? cs.onPrimary
                    : enabled
                    ? cs.onSurface
                    : cs.onSurfaceVariant.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NoorRadius.chip),
      ),
      child: Row(
        children: [
          tab(
            'Arabic',
            on: !_showUrdu,
            enabled: true,
            onTap: () => setState(() => _showUrdu = false),
          ),
          tab(
            'اردو',
            on: _showUrdu,
            enabled: widget.store.hasUrdu,
            onTap: () => setState(() => _showUrdu = true),
          ),
          tab('English', on: false, enabled: false),
        ],
      ),
    );
  }

  Widget _numberPill(ColorScheme cs) => Row(
    children: [
      Expanded(child: Divider(color: cs.secondary.withValues(alpha: 0.6))),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: cs.primary,
          borderRadius: BorderRadius.circular(NoorRadius.chip),
          border: Border.all(color: cs.secondary),
        ),
        child: Text(
          'Hadith No. ${_row.id}',
          style: TextStyle(
            color: cs.onPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
      Expanded(child: Divider(color: cs.secondary.withValues(alpha: 0.6))),
    ],
  );

  Widget _arabicCard(ColorScheme cs) => CustomPaint(
    foregroundPainter: _Ornament(color: cs.secondary),
    child: Container(
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 30),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: SelectableText(
        _row.ar,
        textDirection: TextDirection.rtl,
        style: const TextStyle(
          fontFamily: hadithArabicFont,
          fontSize: 24,
          height: 2.0,
        ),
      ),
    ),
  );

  Widget _referencesCard(ColorScheme cs) {
    final name = _bookName;
    final b = _row.book;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Text(
                  'Hadith References (حوالہ جات)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Text(
              widget.collection,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            if (name != null) Text('Book: $name'),
            if (b != null)
              Text(
                _row.hno != null
                    ? 'Book No.: $b | Number in book: ${_row.hno}'
                    : 'Book No.: $b',
              ),
            Text('Hadith No.: ${_row.id}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = _row.book;
    final name = _bookName;
    final sub = b == null
        ? null
        : (name == null ? 'Book $b' : 'Book $b · $name');
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.collection),
            if (sub != null)
              Text(
                sub,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy',
            onPressed: _copy,
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: _bookmarked ? 'Remove bookmark' : 'Bookmark',
            onPressed: _user == null ? null : _toggle,
            icon: Icon(
              _bookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_outline_rounded,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tabs(cs),
            const SizedBox(height: NoorSpacing.md),
            _numberPill(cs),
            const SizedBox(height: NoorSpacing.sm),
            _arabicCard(cs),
            const SizedBox(height: NoorSpacing.md),
            _urduCard(cs),
            _referencesCard(cs),
            if (_message != null) ...[
              const SizedBox(height: NoorSpacing.md),
              Text(_message!, style: TextStyle(color: cs.error)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md,
            NoorSpacing.sm,
            NoorSpacing.md,
            NoorSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: (_prevId == null || _busy)
                      ? null
                      : () => _go(_prevId),
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: const Text('Previous'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _user == null ? null : _toggle,
                  icon: Icon(
                    _bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_outline_rounded,
                  ),
                  label: Text(_bookmarked ? 'Saved' : 'Bookmark'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: (_nextId == null || _busy)
                      ? null
                      : () => _go(_nextId),
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: const Text('Next'),
                  iconAlignment: IconAlignment.end,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin gold border and corner curls, painted in code (no assets).
class _Ornament extends CustomPainter {
  const _Ornament({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 5.0;
    final rect = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.85);
    final dot = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      line,
    );
    void corner(Offset o, double sx, double sy) {
      canvas
        ..save()
        ..translate(o.dx, o.dy)
        ..scale(sx, sy)
        ..drawArc(
          const Rect.fromLTWH(5, 5, 22, 22),
          3.14159,
          1.5708,
          false,
          line,
        )
        ..drawArc(
          const Rect.fromLTWH(5, 5, 34, 34),
          3.14159,
          1.5708,
          false,
          line,
        )
        ..drawCircle(const Offset(16, 16), 1.6, dot)
        ..restore();
    }

    corner(rect.topLeft, 1, 1);
    corner(rect.topRight, -1, 1);
    corner(rect.bottomLeft, 1, -1);
    corner(rect.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(_Ornament old) => old.color != color;
}
