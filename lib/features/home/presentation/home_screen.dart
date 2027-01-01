import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../../prayer/data/prayer_calc.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../prayer/presentation/next_prayer_line.dart';
import '../../prayer/presentation/prayer_labels.dart';
import '../../quran/data/quran_models.dart';
import '../../quran/data/quran_providers.dart';
import '../../quran/data/reading_position.dart';
import '../../quran/data/surah_meta_data.dart';
import '../../quran/presentation/quran_text_style.dart';
import '../../wallpaper_studio/data/builtin_wallpaper_catalog.dart';
import '../data/daily_ayah.dart';

final Future<BuiltinWallpaperCatalog> _homeWallpaperCatalog =
    BuiltinWallpaperCatalog.load();

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.today});

  /// Overridable for tests.
  final DateTime? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = NoorReaderPalette.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final now = today ?? DateTime.now();
    final prayerSettings = ref.watch(prayerSettingsProvider);
    final prayerTimes = prayerSettings.hasLocation
        ? prayerTimesFor(prayerSettings, now)
              .where((time) => time.isPrayer)
              .toList(growable: false)
        : const <PrayerTime>[];
    final last = ref.watch(lastReadProvider);
    final lastValid =
        last != null &&
        last.surah >= 1 &&
        last.surah <= surahMetaData.length &&
        last.ayah >= 1 &&
        last.ayah <= surahMetaData[last.surah - 1].ayahs;

    final greeting = now.hour < 12
        ? l.greetingMorning
        : now.hour < 17
        ? l.greetingAfternoon
        : l.greetingEvening;

    final tiles = <(IconData, String, String)>[
      (Icons.menu_book_rounded, l.tabQuran, '/quran'),
      (Icons.access_time_rounded, l.tabPrayer, '/prayer'),
      (Icons.explore_rounded, l.itemQibla, '/more/qibla'),
      (Icons.blur_circular_rounded, l.itemDhikr, '/more/dhikr'),
      (Icons.volunteer_activism_rounded, l.itemDuas, '/more/duas'),
      (Icons.auto_stories_rounded, l.itemHadith, '/more/hadith'),
      (Icons.calendar_month_rounded, l.itemCalendar, '/more/calendar'),
      (Icons.wallpaper_rounded, l.tabWallpaper, '/wallpaper'),
    ];

    return Scaffold(
      backgroundColor: p.bgBottom,
      body: NoorBackdrop(
        palette: p,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _HomeHero(
                palette: p,
                title: l.appName,
                subtitle: l.tagline,
                caption: DateFormat.yMMMMEEEEd(locale).format(now),
                clock: _LiveClock(fixed: today, palette: p),
                onSearch: () => context.push('/more/search'),
                onSettings: () => context.go('/more/settings'),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md, NoorSpacing.md, NoorSpacing.md, NoorSpacing.lg,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _GreetingBanner(greeting: greeting, salam: l.salam, palette: p),
                  const SizedBox(height: NoorSpacing.md),
                  NoorPanel(
                    palette: p,
                    onTap: () => context.go('/prayer'),
                    padding: const EdgeInsets.all(NoorSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: p.accent.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(Icons.mosque_rounded, color: p.accentText, size: 31),
                        ),
                        const SizedBox(width: NoorSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.nextPrayerTitle, style: TextStyle(
                                color: p.muted, fontSize: 13, fontWeight: FontWeight.w600,
                              )),
                              const SizedBox(height: 3),
                              NextPrayerLine(palette: p, now: today),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: p.muted),
                      ],
                    ),
                  ),
                  if (prayerTimes.isNotEmpty) ...[
                    const SizedBox(height: NoorSpacing.sm),
                    _PrayerTimesStrip(times: prayerTimes, palette: p, locale: locale, now: now),
                  ],
                  if (lastValid) ...[
                    const SizedBox(height: NoorSpacing.md),
                    _ContinueReading(position: last, palette: p),
                  ],
                  const SizedBox(height: NoorSpacing.md),
                  _DailyAyah(date: now, palette: p),
                  const SizedBox(height: NoorSpacing.lg),
                  _SectionHeading(title: l.quickAccess, palette: p),
                  const SizedBox(height: NoorSpacing.sm),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 68,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final t in tiles)
                        _Tile(
                          palette: p,
                          icon: t.$1,
                          label: t.$2,
                          onTap: () => context.go(t.$3),
                        ),
                    ],
                  ),
                  const SizedBox(height: NoorSpacing.lg),
                  _WallpaperDiscovery(palette: p),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.caption,
    required this.clock,
    required this.onSearch,
    required this.onSettings,
  });

  final NoorReaderPalette palette;
  final String title;
  final String subtitle;
  final String caption;
  final Widget clock;
  final VoidCallback onSearch;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FutureBuilder<BuiltinWallpaperCatalog>(
      future: _homeWallpaperCatalog,
      builder: (context, snapshot) {
        final images = snapshot.data?.images;
        final asset = images != null && images.isNotEmpty ? images.first.asset : null;
        return SizedBox(
          height: 326 + MediaQuery.paddingOf(context).top,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (asset != null)
                  Image.asset(asset, fit: BoxFit.cover, cacheWidth: 1100,
                    errorBuilder: (context, error, stackTrace) => _heroFallback(p))
                else
                  _heroFallback(p),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.30),
                        Colors.black.withValues(alpha: 0.10),
                        const Color(0xFF071F1F).withValues(alpha: 0.78),
                      ],
                      stops: const [0, 0.42, 1],
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 14, 18),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.mosque_rounded, color: Color(0xFFF4E7C2), size: 30),
                            const SizedBox(width: 9),
                            Expanded(
                              child: const Text('Noor Quran', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                            ),
                            _HeroAction(icon: Icons.search_rounded, tooltip: AppLocalizations.of(context).searchHint, onTap: onSearch),
                            const SizedBox(width: 7),
                            _HeroAction(icon: Icons.settings_rounded, tooltip: AppLocalizations.of(context).tabMore, onTap: onSettings),
                          ],
                        ),
                        const Spacer(),
                        Text('نور', textDirection: TextDirection.rtl,
                          style: const TextStyle(fontFamily: 'NotoNaskhArabic', color: Color(0xFFF1D99D), fontSize: 46, height: 1.2)),
                        Text(title, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.7)),
                        Text(subtitle, style: const TextStyle(color: Color(0xFFF4E7C2), fontSize: 14, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 10),
                        clock,
                        Text(caption, textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _heroFallback(NoorReaderPalette p) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF9DBBB0), Color(0xFF174D46), Color(0xFF092D2D)]),
    ),
    child: CustomPaint(painter: NoorPatternPainter(color: Colors.white24)),
  );
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    style: IconButton.styleFrom(
      backgroundColor: const Color(0xFFF7F2E5).withValues(alpha: 0.94),
      foregroundColor: const Color(0xFF125352),
      fixedSize: const Size(42, 42),
    ),
    icon: Icon(icon, size: 22),
  );
}

class _GreetingBanner extends StatelessWidget {
  const _GreetingBanner({required this.greeting, required this.salam, required this.palette});
  final String greeting;
  final String salam;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight,
        colors: [Color(0xFF125352), Color(0xFF092D2D)]),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFC6A66B).withValues(alpha: 0.75)),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 5))],
    ),
    child: Row(
      children: [
        const Icon(Icons.nightlight_round, color: Color(0xFFE2C98F), size: 30),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(greeting, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(salam, style: const TextStyle(color: Color(0xFFE8E0CE), fontSize: 14)),
        ])),
      ],
    ),
  );
}

class _PrayerTimesStrip extends StatelessWidget {
  const _PrayerTimesStrip({
    required this.times,
    required this.palette,
    required this.locale,
    required this.now,
  });

  final List<PrayerTime> times;
  final NoorReaderPalette palette;
  final String locale;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nextIndex = times.indexWhere((time) => time.time.isAfter(now));
    final activeIndex = nextIndex < 0 ? 0 : nextIndex;
    return NoorPanel(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < times.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Container(
                width: 61,
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
                decoration: BoxDecoration(
                  color: i == activeIndex ? palette.accent.withValues(alpha: 0.15) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      prayerLabel(l, times[i].kind),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: i == activeIndex ? palette.accentText : palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat.jm(locale).format(times[i].time),
                      maxLines: 1,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WallpaperDiscovery extends StatelessWidget {
  const _WallpaperDiscovery({required this.palette});

  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return NoorPanel(
      palette: palette,
      padding: EdgeInsets.zero,
      onTap: () => context.go('/wallpaper'),
      child: FutureBuilder<BuiltinWallpaperCatalog>(
        future: BuiltinWallpaperCatalog.load(),
        builder: (context, snapshot) {
          final images = snapshot.data?.images;
          final asset = images != null && images.isNotEmpty
              ? images.first.asset
              : null;
          return SizedBox(
            height: 124,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (asset != null)
                  Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    errorBuilder: (context, error, stackTrace) => _wallpaperFallback(),
                  )
                else
                  _wallpaperFallback(),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.black.withValues(alpha: 0.12),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.wallpaperStudio,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _wallpaperFallback() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [palette.makkiBg, palette.bgBottom],
      ),
    ),
    child: Center(
      child: Icon(
        Icons.wallpaper_rounded,
        color: palette.accent,
        size: 42,
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.palette});
  final String title;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Text(
      title,
      style: TextStyle(
        color: palette.text,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final NoorReaderPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return NoorPanel(
      palette: p,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: p.accent, size: 23),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.text,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.muted, size: 18),
        ],
      ),
    );
  }
}

class _ContinueReading extends StatelessWidget {
  const _ContinueReading({required this.position, required this.palette});
  final ReadingPosition position;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final l = AppLocalizations.of(context);
    final meta = surahMetaData[position.surah - 1];
    final progress = (position.ayah / meta.ayahs).clamp(0.0, 1.0);
    return NoorPanel(
      palette: p,
      onTap: () =>
          context.push('/quran/surah/${position.surah}?ayah=${position.ayah}'),
      child: Row(
        children: [
          Icon(Icons.menu_book_rounded, color: p.accent, size: 36),
          const SizedBox(width: NoorSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.quranContinueReading,
                  style: TextStyle(
                    color: p.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l.quranContinueSubtitle(meta.transliteration, position.ayah),
                  style: TextStyle(color: p.muted),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  color: p.accent,
                  backgroundColor: p.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.accentText),
        ],
      ),
    );
  }
}

class _DailyAyah extends ConsumerWidget {
  const _DailyAyah({required this.date, required this.palette});
  final DateTime date;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final l = AppLocalizations.of(context);
    final pick = dailyAyahFor(date);
    final ayah = ref
        .watch(surahAyahsProvider(pick.surah))
        .maybeWhen<Ayah?>(
          data: (list) {
            for (final a in list) {
              if (a.number == pick.ayah) return a;
            }
            return null;
          },
          orElse: () => null,
        );
    final name = surahMetaData[pick.surah - 1].transliteration;

    return NoorPanel(
      palette: p,
      onTap: ayah == null
          ? null
          : () => context.push('/quran/surah/${pick.surah}?ayah=${pick.ayah}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: p.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                l.dailyVerseTitle,
                style: TextStyle(
                  color: p.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: NoorSpacing.sm),
          if (ayah == null)
            Text(
              l.dailyVerseNote,
              style: TextStyle(color: p.muted, height: 1.45),
            )
          else ...[
            Text(
              ayah.text,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: uthmaniQuranStyle(
                size: 24,
                height: 2.0,
              ).copyWith(color: p.text),
            ),
            const SizedBox(height: 6),
            Text(
              '$name ${pick.surah}:${pick.ayah}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.accentText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveClock extends StatefulWidget {
  const _LiveClock({required this.fixed, required this.palette});

  /// When set (tests), the clock shows this time and does not tick.
  final DateTime? fixed;
  final NoorReaderPalette palette;

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late DateTime _now = widget.fixed ?? DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.fixed == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        DateFormat.jms(locale).format(_now),
        style: TextStyle(
          color: widget.palette.accent,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
