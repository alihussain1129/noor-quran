import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/locale_controller.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../prayer/presentation/manual_location_dialog.dart';
import '../../quran/data/translation_settings.dart';
import '../data/onboarding_profile.dart';
import 'onboarding_widgets.dart';

/// Step 3 of 4 (or, with [editing], a Save screen reachable from Settings).
/// Every field is optional and stored on this device only.
class MyInfoScreen extends ConsumerStatefulWidget {
  const MyInfoScreen({super.key, this.editing = false});
  final bool editing;

  @override
  ConsumerState<MyInfoScreen> createState() => _MyInfoScreenState();
}

class _MyInfoScreenState extends ConsumerState<MyInfoScreen> {
  late final TextEditingController _name;
  late final TextEditingController _country;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = ref.read(onboardingDraftProvider);
    _name = TextEditingController(text: d.name);
    _country = TextEditingController(text: d.country);
  }

  @override
  void dispose() {
    _name.dispose();
    _country.dispose();
    super.dispose();
  }

  Widget _dropdown<T>({
    required String label,
    required IconData icon,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T> onChanged,
    String? helper,
  }) {
    return InputDecorator(
      isEmpty: false,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          items: items,
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(onboardingDraftProvider.notifier)
          .commit(markWelcomeDone: false);
      ref.invalidate(onboardingDraftProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = OnbColors.of(context);
    final draft = ref.watch(onboardingDraftProvider);
    final notifier = ref.read(onboardingDraftProvider.notifier);
    final prayer = ref.watch(prayerSettingsProvider);
    final locale = ref.watch(localeProvider)?.languageCode ?? 'system';
    final appLang = draft.appLang ?? locale;
    final translation =
        draft.translationLang ??
        (ref.watch(showEnglishProvider) ? 'both' : 'ur');

    return OnboardingFrame(
      step: 2,
      actions: [
        widget.editing
            ? OnbPrimaryButton(
                key: const Key('onb-next'),
                label: 'Save',
                busy: _saving,
                onPressed: _save,
              )
            : OnbPrimaryButton(
                key: const Key('onb-next'),
                label: 'Next',
                onPressed: () => context.push('/welcome/begin'),
              ),
        if (!widget.editing)
          TextButton(
            key: const Key('onb-back'),
            onPressed: () => context.pop(),
            child: const Text('Back'),
          ),
      ],
      children: [
        Text(
          'My Info',
          textAlign: TextAlign.center,
          style: onbHeading(context),
        ),
        const SizedBox(height: 8),
        Text(
          'Let us prepare Noor according to your preferences.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 16, height: 1.5),
        ),
        const SizedBox(height: 6),
        Text(
          'Every field is optional. Nothing here needs an account, email or phone number, and it stays on this device.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.45),
        ),
        const SizedBox(height: 18),
        OnbCard(
          child: Column(
            children: [
              TextField(
                key: const Key('onb-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: notifier.setName,
                decoration: InputDecoration(
                  labelText: 'Preferred name (optional)',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('onb-country'),
                controller: _country,
                textCapitalization: TextCapitalization.words,
                onChanged: notifier.setCountry,
                decoration: InputDecoration(
                  labelText: 'Country (optional)',
                  prefixIcon: const Icon(Icons.public_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _dropdown<int>(
                label: 'City (optional)',
                icon: Icons.location_city_rounded,
                value: draft.cityIndex ?? -1,
                helper: 'Used only to calculate prayer times on this device. Noor does not ask for location permission here. Other places can be set in the Prayer tab.',
                items: [
                  const DropdownMenuItem(value: -1, child: Text('Not now')),
                  for (var i = 0; i < manualLocationCities.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(manualLocationCities[i].$1),
                    ),
                ],
                onChanged: (i) => notifier.setCity(i < 0 ? null : i),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OnbCard(
          child: Column(
            children: [
              _dropdown<String>(
                label: 'App language',
                icon: Icons.language_rounded,
                value: const ['system', 'en', 'ur', 'ar'].contains(appLang)
                    ? appLang
                    : 'system',
                items: const [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text('Device default'),
                  ),
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'ur', child: Text('اردو (Urdu)')),
                  DropdownMenuItem(
                    value: 'ar',
                    child: Text('العربية (Arabic)'),
                  ),
                ],
                onChanged: notifier.setAppLang,
              ),
              const SizedBox(height: 14),
              _dropdown<String>(
                label: 'Quran translation language',
                icon: Icons.translate_rounded,
                value: translation,
                helper: 'Urdu is the main translation. English can be shown below it.',
                items: const [
                  DropdownMenuItem(value: 'ur', child: Text('Urdu')),
                  DropdownMenuItem(
                    value: 'both',
                    child: Text('Urdu and English'),
                  ),
                ],
                onChanged: notifier.setTranslationLang,
              ),
              const SizedBox(height: 14),
              _dropdown<PrayerMethod>(
                label: 'Prayer calculation method',
                icon: Icons.access_time_rounded,
                value: draft.method ?? prayer.method,
                helper: 'You can change this later in Settings.',
                items: [
                  for (final m in PrayerMethod.values)
                    DropdownMenuItem(
                      value: m,
                      child: Text(m.label, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: notifier.setMethod,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
