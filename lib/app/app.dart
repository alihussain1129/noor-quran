import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/noor_theme.dart';
import 'theme/theme_controller.dart';

class NoorApp extends ConsumerStatefulWidget {
  const NoorApp({super.key});

  @override
  ConsumerState<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends ConsumerState<NoorApp> {
  late final _router = buildRouter();

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Noor',
      debugShowCheckedModeBanner: false,
      theme: NoorTheme.light(),
      darkTheme: NoorTheme.dark(),
      themeMode: mode,
      routerConfig: _router,
    );
  }
}
