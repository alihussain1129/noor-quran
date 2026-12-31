import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../prayer/data/prayer_calc.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../prayer/presentation/now_ticker.dart';
import '../data/islamic_calendar.dart';
import '../data/ramadan.dart';
import '../data/ramadan_times.dart';
import 'hijri_widgets.dart';
import 'ramadan_alarm_card.dart';
import 'ramadan_daily_goals_card.dart';
import 'ramadan_fasting_log_card.dart';
import 'ramadan_quran_plan_card.dart';
import 'ramadan_last_ten_nights_card.dart';

class RamadanScreen extends ConsumerWidget {
  const RamadanScreen({super.key, this.now});

  /// Fixed time for tests; null means the real clock.
  final DateTime? now;

  String _away(int n) => n == 0
      ? 'today'
      : n == 1
      ? 'tomorrow'
      : 'in $n days';

  Widget _hero(RamadanInfo info, String title, String subtitle) {
    return Row(
      children: [
        if (info.isRamadan)
          _DayRing(day: info.dayNumber!, length: info.length)
        else
          const IconBadge(Icons.nightlight_round, size: 64),
        const SizedBox(width: NoorSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 26,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: NoorSpacing.xs),
              Text(
                subtitle,
                style: TextStyle(
                  color: info.isRamadan
                      ? Colors.white.withValues(alpha: 0.85)
                      : HijriPalette.gold,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _countdown(RamadanMark m, DateTime t) {
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HijriPalette.emerald, HijriPalette.deep],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: HijriPalette.gold.withValues(alpha: 0.7)),
        boxShadow: NoorShadows.glow(),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.isIftar ? 'Iftar in' : 'Suhoor ends in',
                  style: const TextStyle(
                    color: HijriPalette.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: NoorSpacing.xs),
                Text(
                  formatCountdown(m.time.difference(t)),
                  key: const ValueKey('ramadan-countdown'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Icon(
            m.isIftar ? Icons.wb_twilight_rounded : Icons.nights_stay_outlined,
            color: HijriPalette.gold,
            size: 38,
          ),
        ],
      ),
    );
  }

  Widget _timeTile(IconData icon, String label, String time) => ListTile(
    contentPadding: const EdgeInsets.symmetric(
      horizontal: NoorSpacing.md,
      vertical: 6,
    ),
    leading: IconBadge(icon),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    trailing: Text(
      time,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
  );

  Widget _timesCard(String suhoor, String iftar) {
    return SoftCard(
      child: Column(
        children: [
          _timeTile(Icons.nights_stay_outlined, 'Suhoor ends (Fajr)', suhoor),
          const Divider(height: 1, indent: 72, endIndent: NoorSpacing.md),
          _timeTile(Icons.wb_twilight_rounded, 'Iftar (Maghrib)', iftar),
        ],
      ),
    );
  }

  Widget _locationCard(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(Icons.location_on_outlined),
              SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Text(
                  'Set your location on the Prayer tab to see suhoor and '
                  'iftar times.',
                ),
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.md),
          FilledButton.tonalIcon(
            onPressed: () => context.go('/prayer'),
            icon: const Icon(Icons.access_time_rounded),
            label: const Text('Open Prayer tab'),
          ),
        ],
      ),
    );
  }

  Widget _progressCard(RamadanInfo info, ColorScheme cs) {
    final dayNo = info.dayNumber!;
    return SoftCard(
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 1; i <= info.length; i++)
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < dayNo
                        ? HijriPalette.gold
                        : i == dayNo
                        ? HijriPalette.emerald
                        : Colors.transparent,
                    border: Border.all(
                      color: i <= dayNo ? HijriPalette.gold : cs.outlineVariant,
                      width: i == dayNo ? 2 : 1.2,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            '${dayNo - 1} of ${info.length} days completed',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _eidCard(RamadanInfo info, String Function(DateTime) greg) {
    return SoftCard(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: NoorSpacing.md,
          vertical: 6,
        ),
        leading: const IconBadge(Icons.celebration_rounded),
        title: const Text(
          'Eid al-Fitr (calendar)',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(greg(info.eid)),
        trailing: HijriChip(_away(info.daysUntilEid)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final offset = ref.watch(hijriOffsetProvider);
    final s = ref.watch(prayerSettingsProvider);
    final clock = now ?? DateTime.now();
    final info = ramadanInfo(clock, offsetDays: offset);
    String greg(DateTime d) => DateFormat('EEE d MMM y', 'en').format(d);

    // Suhoor and iftar belong to the day this screen is talking about: today
    // while Ramadan runs, otherwise the first day of Ramadan.
    final day = s.hasLocation
        ? prayerTimesFor(s, info.timesDay)
        : const <PrayerTime>[];
    DateTime? at(PrayerKind k) {
      for (final p in day) {
        if (p.kind == k) return p.time;
      }
      return null;
    }

    final fajr = at(PrayerKind.fajr);
    final maghrib = at(PrayerKind.maghrib);
    String hm(DateTime t) => DateFormat.jm(locale).format(t);

    final String title;
    final String subtitle;
    if (info.isRamadan) {
      title = 'Day ${info.dayNumber} of Ramadan';
      subtitle = info.daysLeft == 0
          ? 'Last day of Ramadan in this calendar'
          : '${info.daysLeft} days left · ${info.length} days in this calendar';
    } else {
      title = 'Ramadan starts ${_away(info.daysUntilStart)}';
      subtitle = greg(info.start);
    }

    return Scaffold(
      appBar: hijriAppBar(l.itemRamadan),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          HijriHeader(child: _hero(info, title, subtitle)),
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
                if (s.hasLocation) ...[
                  if (info.isRamadan)
                    Padding(
                      padding: const EdgeInsets.only(top: NoorSpacing.lg),
                      child: NowTicker(
                        fixed: now,
                        builder: (context, t) {
                          final m = nextRamadanMark(
                            (d) => prayerTimesFor(s, d),
                            t,
                          );
                          if (m == null) return const SizedBox.shrink();
                          return _countdown(m, t);
                        },
                      ),
                    ),
                  HijriSection(
                    info.isRamadan
                        ? "Today's suhoor and iftar"
                        : 'First day of Ramadan · ${greg(info.start)}',
                  ),
                  Reveal(
                    child: _timesCard(
                      fajr == null ? '-' : hm(fajr),
                      maghrib == null ? '-' : hm(maghrib),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: NoorSpacing.lg),
                  Reveal(child: _locationCard(context)),
                ],
                if (info.isRamadan) ...[
                  const HijriSection('Quran reading plan'),
                  RamadanQuranPlanCard(
                    dayNumber: info.dayNumber!,
                    ramadanLength: info.length,
                  ),
                  const SizedBox(height: NoorSpacing.md),
                  if (info.dayNumber! >= 21) ...[
                    const HijriSection('Special guidance'),
                    const RamadanLastTenNightsCard(),
                    const SizedBox(height: NoorSpacing.md),
                  ],
                  const HijriSection('Fasting journal'),
                  RamadanFastingLogCard(day: clock),
                  const SizedBox(height: NoorSpacing.md),
                  const HijriSection('Your daily goals'),
                  RamadanDailyGoalsCard(day: clock),
                  const SizedBox(height: NoorSpacing.md),
                  const HijriSection('Progress'),
                  Reveal(index: 1, child: _progressCard(info, cs)),
                ],
                const SizedBox(height: NoorSpacing.lg),
                const Reveal(index: 2, child: RamadanAlarmCard()),
                const SizedBox(height: NoorSpacing.lg),
                Reveal(index: 3, child: _eidCard(info, greg)),
                const SizedBox(height: NoorSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Dates come from the tabular Islamic calendar. The '
                          'real start of Ramadan and Eid depends on local moon '
                          'sighting and can be a day earlier or later where you '
                          'live. The day number changes at midnight here. '
                          'Suhoor and iftar times use your prayer method and '
                          'location.',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: NoorSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/more/calendar'),
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Adjust by moon sighting'),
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

class _DayRing extends StatelessWidget {
  const _DayRing({required this.day, required this.length});

  final int day;
  final int length;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: day / length),
        duration: const Duration(milliseconds: 900),
        curve: NoorMotion.curve,
        builder: (context, v, _) => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
                color: HijriPalette.gold,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$day',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    height: 1.1,
                  ),
                ),
                Text(
                  'of $length',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
