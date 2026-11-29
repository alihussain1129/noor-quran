import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'onboarding_widgets.dart';

/// First-run introduction, shown once per installation.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _features = <_Feature>[
    _Feature(Icons.menu_book_rounded, 'The Holy Quran',
        'Read the Quran with beautiful Arabic typography.'),
    _Feature(Icons.translate_rounded, 'Tarjuma',
        'Understand the Quran through available translations.'),
    _Feature(Icons.auto_stories_rounded, 'Tafseer',
        'Explore Quranic explanations and reflections.'),
    _Feature(Icons.library_books_rounded, 'Hadith',
        'Read available offline Hadith content.'),
    _Feature(Icons.access_time_rounded, 'Prayer',
        'Prayer times, Qibla and prayer reminders.'),
    _Feature(Icons.wallpaper_rounded, 'Noor Wallpaper',
        'Create Islamic wallpapers with ayat and hadith.'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    return OnboardingFrame(
      step: 0,
      actions: [
        OnbPrimaryButton(
          key: const Key('onb-next'),
          label: 'Discover Noor',
          onPressed: () => context.push('/welcome/creator'),
        ),
        TextButton(
          onPressed: () => context.push('/backup'),
          child: const Text('Already have a Noor backup? Restore it'),
        ),
      ],
      children: [
        Text(
          'Welcome to Noor',
          textAlign: TextAlign.center,
          style: onbHeading(context),
        ),
        const SizedBox(height: 10),
        Text(
          'Your companion for the Quran, reflection and daily worship.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 16, height: 1.5),
        ),
        const SizedBox(height: 18),
        OnbCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(Icons.mosque_rounded, color: c.accent, size: 36),
              const SizedBox(height: 8),
              Text(
                'A little light for your daily journey',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Read, learn, remember and build a peaceful routine.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'WHAT YOU CAN EXPLORE',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.accent,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final f in _features) SizedBox(width: w, child: f),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Designed for calm, personal and offline use.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    return OnbCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: c.accent, size: 26),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: c.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(fontSize: 12, height: 1.4, color: c.muted),
          ),
        ],
      ),
    );
  }
}
