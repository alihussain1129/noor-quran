import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/generated/app_localizations.dart';
import 'locale_controller.dart';
import 'router.dart';
import 'theme/noor_theme.dart';
import 'theme/noor_typography.dart';
import 'theme/theme_controller.dart';

class NoorApp extends ConsumerStatefulWidget {
  const NoorApp({super.key, this.showWelcome = false});

  final bool showWelcome;

  @override
  ConsumerState<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends ConsumerState<NoorApp> {
  late final _router = buildRouter(showWelcome: widget.showWelcome);

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    final effective =
        locale ?? WidgetsBinding.instance.platformDispatcher.locale;

    return MaterialApp.router(
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: withNoorFonts(NoorTheme.light(), effective),
      darkTheme: withNoorFonts(NoorTheme.dark(), effective),
      themeMode: mode,
      routerConfig: _router,
    );
  }
}
