import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../wallpaper_studio/data/hijri.dart';
import '../data/islamic_calendar.dart';
import 'hijri_widgets.dart';

const _weekdays = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

String _greg(DateTime d, [String f = 'EEEE, d MMMM y']) =>
    DateFormat(f, 'en').format(d);

DateTime _shift(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

IslamicEvent? _eventOn(HijriDate h) {
  for (final e in islamicEvents) {
    if (e.month == h.month && e.day == h.day) return e;
  }
  return null;
}

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, this.today});

  /// For tests; the real date is used when null.
  final DateTime? today;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// Any day inside the month on show. Null means the current month.
  DateTime? _anchor;

  /// A day the user tapped in the grid. Null means none.
  DateTime? _picked;

  String _away(int n) => n == 0
      ? 'Today'
      : n == 1
      ? 'Tomorrow'
      : 'In $n days';

  void _show(DateTime? anchor) => setState(() {
    _anchor = anchor;
    _picked = null;
  });

  Widget _hero(HijriDate h, DateTime day, int offset) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${h.day} ${h.monthName} ${h.year} AH',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 26,
            height: 1.25,
          ),
        ),
        const SizedBox(height: NoorSpacing.xs),
        Text(
          h.monthNameAr,
          textDirection: TextDirection.rtl,
          style: const TextStyle(
            color: HijriPalette.gold,
            fontSize: 34,
            height: 1.5,
          ),
        ),
        Text(
          _greg(day),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 15,
          ),
        ),
        if (offset != 0) ...[
          const SizedBox(height: NoorSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NoorRadius.chip),
              border: Border.all(color: HijriPalette.gold),
            ),
            child: Text(
              'Adjusted by ${offset > 0 ? '+1' : '-1'} day',
              style: const TextStyle(
                color: HijriPalette.gold,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _adjustCard(int offset, ColorScheme cs) {
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? HijriPalette.emerald
                    : Colors.transparent,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? Colors.white
                    : cs.onSurface,
              ),
              side: WidgetStatePropertyAll(
                BorderSide(color: HijriPalette.gold.withValues(alpha: 0.7)),
              ),
            ),
            segments: const [
              ButtonSegment(value: -1, label: Text('-1 day')),
              ButtonSegment(value: 0, label: Text('As calculated')),
              ButtonSegment(value: 1, label: Text('+1 day')),
            ],
            selected: {offset},
            onSelectionChanged: (s) {
              _show(null);
              unawaited(ref.read(hijriOffsetProvider.notifier).set(s.first));
            },
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            'These dates come from the tabular Islamic calendar, which is '
            'arithmetic. The real start of a month depends on local moon '
            'sighting and can be a day earlier or later where you live.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _cell(HijriDay d, DateTime today, ColorScheme cs) {
    final isToday = d.date == today;
    final isPicked = _picked != null && d.date == _picked;
    final hasEvent = _eventOn(d.hijri) != null;
    final isFriday = d.date.weekday == DateTime.friday;
    final numberColor = isToday
        ? Colors.white
        : isFriday
        ? hijriGoldText(context)
        : cs.onSurface;
    return GestureDetector(
      key: ValueKey('hijri-day-${d.hijri.day}'),
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          setState(() => _picked = (isToday || isPicked) ? null : d.date),
      child: AnimatedContainer(
        duration: NoorMotion.fast,
        curve: NoorMotion.curve,
        decoration: BoxDecoration(
          color: isToday
              ? HijriPalette.emerald
              : isPicked
              ? HijriPalette.gold.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isToday || isPicked ? HijriPalette.gold : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${d.hijri.day}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: numberColor,
              ),
            ),
            Text(
              '${d.date.day}',
              style: TextStyle(
                fontSize: 10,
                color: isToday ? Colors.white70 : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasEvent ? HijriPalette.gold : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickedPanel(
    DateTime picked,
    HijriDate ph,
    IslamicEvent? pe,
    ColorScheme cs,
  ) {
    return Container(
      key: ValueKey('pick-${picked.toIso8601String()}'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: NoorSpacing.md),
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: HijriPalette.gold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HijriPalette.gold.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _greg(picked),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(
            '${ph.day} ${ph.monthName} ${ph.year} AH',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          if (pe != null) ...[
            const SizedBox(height: NoorSpacing.sm),
            HijriChip(pe.name),
          ],
        ],
      ),
    );
  }

  Widget _monthCard(
    List<HijriDay> month,
    DateTime day,
    int offset,
    ColorScheme cs,
  ) {
    if (month.isEmpty) return const SizedBox.shrink();
    final first = month.first;
    final last = month.last;
    final shown = first.hijri;
    final viewingToday = month.any((d) => d.date == day);
    final lead = first.date.weekday % 7;
    final picked = _picked;
    final ph = picked == null
        ? null
        : hijriFromGregorian(picked, offsetDays: offset);
    final pe = ph == null ? null : _eventOn(ph);

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(
        NoorSpacing.sm,
        NoorSpacing.sm,
        NoorSpacing.sm,
        NoorSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => _show(_shift(first.date, -1)),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      shown.monthName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      '${shown.year} AH',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => _show(_shift(last.date, 1)),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          AnimatedSize(
            duration: NoorMotion.fast,
            curve: NoorMotion.curve,
            alignment: Alignment.topCenter,
            child: viewingToday
                ? const SizedBox(width: double.infinity)
                : Align(
                    child: TextButton.icon(
                      onPressed: () => _show(null),
                      icon: const Icon(Icons.today_rounded, size: 18),
                      label: const Text('Back to today'),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(
              top: NoorSpacing.sm,
              bottom: NoorSpacing.xs,
            ),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        _weekdays[i],
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: i == 5
                              ? hijriGoldText(context)
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: NoorMotion.normal,
            curve: NoorMotion.curve,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: NoorMotion.normal,
              switchInCurve: NoorMotion.curve,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.05, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: GridView.count(
                key: ValueKey('${shown.year}-${shown.month}'),
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 0.78,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                  for (final d in month) _cell(d, day, cs),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: NoorMotion.fast,
            curve: NoorMotion.curve,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: NoorMotion.fast,
              child: picked == null || ph == null
                  ? Padding(
                      key: const ValueKey('no-pick'),
                      padding: const EdgeInsets.only(top: NoorSpacing.md),
                      child: Center(
                        child: Text(
                          'Tap a day to see its date',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : _pickedPanel(picked, ph, pe, cs),
            ),
          ),
        ],
      ),
    );
  }

  Widget _upcomingCard(List<UpcomingEvent> upcoming) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: NoorSpacing.xs),
      child: Column(
        children: [
          for (var i = 0; i < upcoming.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 72, endIndent: NoorSpacing.md),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: NoorSpacing.md,
                vertical: 4,
              ),
              leading: _DateBadge(upcoming[i].date, highlight: i == 0),
              title: Text(
                upcoming[i].event.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${upcoming[i].hijri.day} ${upcoming[i].hijri.monthName} '
                '${upcoming[i].hijri.year} · '
                '${_greg(upcoming[i].date, 'EEE d MMM y')}',
              ),
              trailing: HijriChip(_away(upcoming[i].daysAway)),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final offset = ref.watch(hijriOffsetProvider);
    final now = widget.today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final h = hijriFromGregorian(day, offsetDays: offset);
    final month = hijriMonthOf(_anchor ?? day, offsetDays: offset);
    final upcoming = upcomingEvents(day, offsetDays: offset);

    return Scaffold(
      appBar: hijriAppBar(l.itemCalendar),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          HijriHeader(child: _hero(h, day, offset)),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              0,
              NoorSpacing.md,
              NoorSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const HijriSection('Adjust by local moon sighting'),
                Reveal(child: _adjustCard(offset, cs)),
                const SizedBox(height: NoorSpacing.lg),
                Reveal(index: 1, child: _monthCard(month, day, offset, cs)),
                const HijriSection('Upcoming dates'),
                Reveal(index: 2, child: _upcomingCard(upcoming)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge(this.date, {required this.highlight});

  final DateTime date;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 48,
      height: 54,
      decoration: BoxDecoration(
        color: highlight ? HijriPalette.emerald : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: highlight ? Border.all(color: HijriPalette.gold) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat('d', 'en').format(date),
            style: TextStyle(
              color: highlight ? Colors.white : cs.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 18,
              height: 1.1,
            ),
          ),
          Text(
            DateFormat('MMM', 'en').format(date).toUpperCase(),
            style: TextStyle(
              color: highlight ? HijriPalette.gold : cs.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              fontSize: 10,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
