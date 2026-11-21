import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/prefs.dart';

/// null = follow the system language.
class LocaleController extends Notifier<Locale?> {
  static const _key = 'locale';
  static const supported = ['en', 'ur', 'ar'];

  @override
  Locale? build() {
    final code = ref.read(sharedPrefsProvider).getString(_key);
    return supported.contains(code) ? Locale(code!) : null;
  }

  void setLocale(Locale? locale) {
    state = locale;
    final prefs = ref.read(sharedPrefsProvider);
    if (locale == null) {
      prefs.remove(_key);
    } else {
      prefs.setString(_key, locale.languageCode);
    }
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);
