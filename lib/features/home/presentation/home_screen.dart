import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_colors.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/fade_slide_in.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md,
            NoorSpacing.md,
            NoorSpacing.md,
            NoorSpacing.xl,
          ),
          children: [
            FadeSlideIn(index: 0, child: _Header(title: l.appName)),
            const SizedBox(height: NoorSpacing.md),
            const FadeSlideIn(index: 1, child: _HeroCard()),
            const SizedBox(height: NoorSpacing.md),
            FadeSlideIn(
              index: 2,
              child: _InfoCard(
                icon: Icons.access_time_rounded,
                title: l.nextPrayerTitle,
                note: l.nextPrayerNote,
              ),
            ),
            const SizedBox(height: NoorSpacing.md),
            FadeSlideIn(
              index: 3,
              child: _InfoCard(
                icon: Icons.menu_book_rounded,
                title: l.dailyVerseTitle,
                note: l.dailyVerseNote,
              ),
            ),
            const SizedBox(height: NoorSpacing.lg),
            FadeSlideIn(
              index: 4,
              child: Text(
                l.quickAccess,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: NoorSpacing.sm),
            FadeSlideIn(
              index: 5,
              child: Row(
                children: [
                  _ActionTile(
                    icon: Icons.menu_book_rounded,
                    label: l.tabQuran,
                    route: '/quran',
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  _ActionTile(
                    icon: Icons.access_time_rounded,
                    label: l.tabPrayer,
                    route: '/prayer',
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  _ActionTile(
                    icon: Icons.wallpaper_rounded,
                    label: l.tabWallpaper,
                    route: '/wallpaper',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: NoorColors.heroGradient,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: const Text(
            'ن',
            style: TextStyle(
              color: NoorColors.gold,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: NoorSpacing.sm + 4),
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatefulWidget {
  const _HeroCard();

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  late DateTime _now = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final greeting = _now.hour < 12
        ? l.greetingMorning
        : _now.hour < 17
        ? l.greetingAfternoon
        : l.greetingEvening;
    final date = DateFormat.yMMMMEEEEd(locale).format(_now);
    final time = DateFormat.jm(locale).format(_now);

    return Container(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      decoration: BoxDecoration(
        gradient: NoorColors.heroGradient,
        borderRadius: BorderRadius.circular(NoorRadius.card),
        boxShadow: NoorShadows.glow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.salam,
            style: const TextStyle(
              color: NoorColors.gold,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            greeting,
            style: const TextStyle(
              color: NoorColors.ivory,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            time,
            style: const TextStyle(
              color: NoorColors.aqua,
              fontSize: 40,
              fontWeight: FontWeight.w300,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            date,
            style: TextStyle(
              color: NoorColors.ivory.withValues(alpha: 0.85),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            l.tagline,
            style: TextStyle(
              color: NoorColors.gold.withValues(alpha: 0.95),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.note,
  });
  final IconData icon;
  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(NoorRadius.card),
        boxShadow: NoorShadows.soft(Theme.of(context).brightness),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(NoorRadius.chip),
            ),
            child: Icon(icon, color: cs.primary),
          ),
          const SizedBox(width: NoorSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  note,
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.route,
  });
  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(NoorRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(NoorRadius.card),
          onTap: () => context.go(route),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: NoorSpacing.md),
            child: Column(
              children: [
                Icon(icon, color: cs.primary, size: 28),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
