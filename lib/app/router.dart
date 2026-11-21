import 'package:go_router/go_router.dart';

import '../features/home/presentation/home_screen.dart';
import '../features/more/presentation/more_screen.dart';
import '../features/prayer/presentation/prayer_screen.dart';
import '../features/quran/presentation/quran_screen.dart';
import '../features/wallpaper_studio/presentation/wallpaper_studio_screen.dart';
import 'shell/main_shell.dart';

GoRouter buildRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => MainShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/prayer', builder: (_, __) => const PrayerScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/wallpaper',
              builder: (_, __) => const WallpaperStudioScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/quran', builder: (_, __) => const QuranScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/more', builder: (_, __) => const MoreScreen()),
          ],
        ),
      ],
    ),
  ],
);
