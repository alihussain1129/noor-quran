import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'onboarding_widgets.dart';

/// Dedicated creator introduction in the first-run welcome flow.
class CreatorScreen extends StatelessWidget {
  const CreatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);

    return OnboardingFrame(
      step: 1,
      actions: [
        OnbPrimaryButton(
          key: const Key('creator-next'),
          label: 'Continue to My Info',
          onPressed: () => context.push('/welcome/info'),
        ),
        TextButton(
          key: const Key('creator-back'),
          onPressed: () => context.pop(),
          child: const Text('Back'),
        ),
      ],
      children: [
        Text(
          'About the Creator',
          textAlign: TextAlign.center,
          style: onbHeading(context),
        ),
        const SizedBox(height: 8),
        Text(
          'A personal effort, built with care and a hope for lasting benefit.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 20),
        const Center(child: NoorLogoMark(size: 104)),
        const SizedBox(height: 18),
        OnbCard(
          child: Column(
            children: [
              Text(
                'ALI HUSSAIN',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.text,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Independent Software Developer',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'I build custom software, applications, coding solutions, '
                'and practical business software to make everyday work '
                'more efficient.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.text, height: 1.6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OnbCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.code_rounded, color: c.accent),
                  const SizedBox(width: 9),
                  Text(
                    'Professional work',
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final entry in const [
                (
                  '💻',
                  'Exalted Coding',
                  'Software development, custom applications, and business solutions.',
                ),
                (
                  '🏭',
                  'Packaging Alkiswa Impex',
                  'Manufacturing company for branded food and flour products.',
                ),
                (
                  '👖',
                  'FICELLE ATELIER',
                  "Men's clothing brand specializing in denim jeans, trousers, shirts, and everyday menswear.",
                ),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          entry.$1,
                          style: const TextStyle(fontSize: 23),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.$2,
                              style: TextStyle(
                                color: c.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              entry.$3,
                              style: TextStyle(
                                color: c.muted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 5),
              Text(
                'Professional service credits. These do not imply '
                'ownership, sponsorship, or endorsement of Noor.',
                style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OnbCard(
          child: Column(
            children: [
              const Icon(
                Icons.volunteer_activism_rounded,
                color: OnbColors.gold,
                size: 30,
              ),
              const SizedBox(height: 9),
              Text(
                'Noor is an independent personal project.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.text, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 9),
              Text(
                'If you find Noor beneficial, please remember me in your duas.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.accent,
                  fontStyle: FontStyle.italic,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
