import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../prayer/presentation/manual_location_dialog.dart';
import '../data/onboarding_profile.dart';
import 'onboarding_widgets.dart';
import '../../prayer/data/prayer_settings.dart';

/// Final step of 4. Saves the choices and the completion flag, then opens Home.
class BeginScreen extends ConsumerStatefulWidget {
  const BeginScreen({super.key});

  @override
  ConsumerState<BeginScreen> createState() => _BeginScreenState();
}

class _BeginScreenState extends ConsumerState<BeginScreen> {
  bool _saving = false;

  static const _langNames = {
    'system': 'Device default',
    'en': 'English',
    'ur': 'اردو (Urdu)',
    'ar': 'العربية (Arabic)',
  };

  Future<void> _begin() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(onboardingDraftProvider.notifier)
          .commit(markWelcomeDone: true);
      ref.invalidate(onboardingDraftProvider);
      if (mounted) context.go('/home');
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your choices. Please try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    final d = ref.watch(onboardingDraftProvider);
    final rows = <(String, String)>[
      if (d.name.trim().isNotEmpty) ('Name', d.name.trim()),
      if (d.country.trim().isNotEmpty) ('Country', d.country.trim()),
      if (d.cityIndex != null) ('City', manualLocationCities[d.cityIndex!].$1),
      if (d.appLang != null) ('App language', _langNames[d.appLang] ?? ''),
      if (d.translationLang != null)
        (
          'Quran translation',
          d.translationLang == 'both' ? 'Urdu and English' : 'Urdu',
        ),
      if (d.method != null) ('Prayer method', d.method!.label),
    ];
    return OnboardingFrame(
      step: 3,
      actions: [
        OnbPrimaryButton(
          key: const Key('onb-begin'),
          label: 'Begin Using Noor',
          busy: _saving,
          onPressed: _begin,
        ),
        TextButton(
          key: const Key('onb-back'),
          onPressed: _saving ? null : () => context.pop(),
          child: const Text('Back'),
        ),
      ],
      children: [
        Text(
          d.name.trim().isEmpty
              ? 'Your journey begins'
              : 'Welcome, ${d.name.trim()}',
          textAlign: TextAlign.center,
          style: onbHeading(context),
        ),
        const SizedBox(height: 10),
        Text(
          'Noor is ready for you. Read, reflect and worship at your own pace.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 16, height: 1.5),
        ),
        const SizedBox(height: 8),
        Text(
          'May Allah make this journey beneficial.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontStyle: FontStyle.italic,
            color: c.accent,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 20),
        OnbCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your preferences',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: c.text,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                Text(
                  'No preferences chosen. Noor will use its defaults, and you can change them any time in Settings.',
                  style: TextStyle(color: c.muted, height: 1.5),
                )
              else
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 118,
                          child: Text(
                            r.$1,
                            style: TextStyle(color: c.muted, fontSize: 13),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            r.$2,
                            style: TextStyle(
                              color: c.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              if (d.method == null && rows.isNotEmpty) const SizedBox.shrink(),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Saved on this device only. You can edit these later in Settings.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12),
        ),
      ],
    );
  }
}
