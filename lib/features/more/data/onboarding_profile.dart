import 'package:flutter/material.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/locale_controller.dart';
import '../../../core/storage/prefs.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../prayer/presentation/manual_location_dialog.dart';
import '../../quran/data/translation_settings.dart';

const kWelcomeCompletedKey = 'noor_welcome_completed_v1';
const kProfileNameKey = 'profile.display_name';
const kProfileCountryKey = 'profile.country';
const kProfileCityKey = 'profile.city';
const kProfileTranslationKey = 'profile.translation_lang';

/// What the person has chosen so far. Nullable fields mean "not touched", and
/// untouched fields are never written, so existing settings are preserved.
class OnboardingDraft {
  const OnboardingDraft({
    this.name = '',
    this.country = '',
    this.cityIndex,
    this.cityTouched = false,
    this.appLang,
    this.translationLang,
    this.method,
  });

  final String name;
  final String country;
  final int? cityIndex;
  final bool cityTouched;

  /// 'system', 'en', 'ur' or 'ar'.
  final String? appLang;

  /// 'ur' (Urdu) or 'both' (Urdu and English).
  final String? translationLang;
  final PrayerMethod? method;

  OnboardingDraft copyWith({
    String? name,
    String? country,
    int? cityIndex,
    bool clearCity = false,
    String? appLang,
    String? translationLang,
    PrayerMethod? method,
  }) => OnboardingDraft(
    name: name ?? this.name,
    country: country ?? this.country,
    cityIndex: clearCity ? null : (cityIndex ?? this.cityIndex),
    cityTouched: cityTouched || clearCity || cityIndex != null,
    appLang: appLang ?? this.appLang,
    translationLang: translationLang ?? this.translationLang,
    method: method ?? this.method,
  );
}

class OnboardingDraftNotifier extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() {
    final p = ref.read(sharedPrefsProvider);
    final city = p.getString(kProfileCityKey);
    final idx = city == null
        ? -1
        : manualLocationCities.indexWhere((c) => c.$1 == city);
    return OnboardingDraft(
      name: p.getString(kProfileNameKey) ?? '',
      country: p.getString(kProfileCountryKey) ?? '',
      cityIndex: idx < 0 ? null : idx,
    );
  }

  void setName(String v) => state = state.copyWith(name: v);
  void setCountry(String v) => state = state.copyWith(country: v);
  void setCity(int? i) =>
      state = state.copyWith(cityIndex: i, clearCity: i == null);
  void setAppLang(String v) => state = state.copyWith(appLang: v);
  void setTranslationLang(String v) =>
      state = state.copyWith(translationLang: v);
  void setMethod(PrayerMethod m) => state = state.copyWith(method: m);

  /// Saves the draft on this device. Only fields the person touched change
  /// prayer, language or translation settings. Nothing leaves the device.
  Future<void> commit({required bool markWelcomeDone}) async {
    final d = state;
    final prefs = ref.read(sharedPrefsProvider);
    Future<void> put(String key, String v) =>
        v.isEmpty ? prefs.remove(key) : prefs.setString(key, v);

    await put(kProfileNameKey, d.name.trim());
    await put(kProfileCountryKey, d.country.trim());
    if (d.cityTouched) {
      final i = d.cityIndex;
      await put(kProfileCityKey, i == null ? '' : manualLocationCities[i].$1);
      if (i != null) {
        final c = manualLocationCities[i];
        await ref.read(prayerSettingsProvider.notifier).setLocation(c.$2, c.$3);
      }
    }
    if (d.method != null) {
      await ref.read(prayerSettingsProvider.notifier).setMethod(d.method!);
    }
    if (d.appLang != null) {
      ref
          .read(localeProvider.notifier)
          .setLocale(d.appLang == 'system' ? null : Locale(d.appLang!));
    }
    if (d.translationLang != null) {
      await prefs.setString(kProfileTranslationKey, d.translationLang!);
      await ref
          .read(showEnglishProvider.notifier)
          .set(d.translationLang == 'both');
    }
    if (markWelcomeDone) await prefs.setBool(kWelcomeCompletedKey, true);
  }
}

final onboardingDraftProvider =
    NotifierProvider<OnboardingDraftNotifier, OnboardingDraft>(
      OnboardingDraftNotifier.new,
    );
