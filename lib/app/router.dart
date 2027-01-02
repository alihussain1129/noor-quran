import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/home/presentation/home_screen.dart';
import '../features/more/presentation/about_screen.dart';
import '../features/more/presentation/backup_restore_screen.dart';
import '../features/more/presentation/global_search_screen.dart';
import '../features/more/presentation/welcome_screen.dart';
import '../features/more/presentation/creator_screen.dart';
import '../features/more/presentation/my_info_screen.dart';
import '../features/more/presentation/begin_screen.dart';
import '../features/more/presentation/calendar_screen.dart';
import '../features/more/presentation/ramadan_screen.dart';
import '../features/more/presentation/quran_plan_screen.dart';
import '../features/more/presentation/tafseer_packs_screen.dart';
import '../features/more/presentation/all_bookmarks_screen.dart';
import '../features/more/presentation/dhikr_screen.dart';
import '../features/duas/presentation/duas_screen.dart';
import '../features/quran/presentation/tafseer_search_screen.dart';
import '../features/more/presentation/more_screen.dart';
import '../features/more/presentation/settings_screen.dart';
import '../features/prayer/presentation/prayer_settings_screen.dart';
import '../features/more/presentation/offline_content_screen.dart';
import '../features/more/presentation/storage_management_screen.dart';
import '../features/more/presentation/sources_screen.dart';
import '../features/prayer/presentation/prayer_screen.dart';
import '../features/qibla/presentation/qibla_screen.dart';
import '../features/quran/presentation/bookmarks_screen.dart';
import '../features/quran/presentation/quran_screen.dart';
import '../features/quran/presentation/quran_downloads_screen.dart';
import '../features/quran/presentation/quran_settings_screen.dart';
import '../features/quran/presentation/search_screen.dart';
import '../features/quran/presentation/surah_screen.dart';
import '../features/quran/presentation/taraweeh_passage_screen.dart';
import '../features/quran/presentation/tafseer_screen.dart';
import '../features/quran/presentation/tafseer_home_screen.dart';
import '../features/hadith/presentation/hadith_screen.dart';
import '../features/wallpaper_studio/presentation/wallpaper_auto_screen.dart';
import '../features/wallpaper_studio/presentation/wallpaper_text_customization_screen.dart';
import '../features/wallpaper_studio/presentation/wallpaper_typography_screen.dart';
import 'shell/main_shell.dart';

GoRouter buildRouter({bool showWelcome = false}) => GoRouter(
  initialLocation: showWelcome ? '/welcome' : '/home',
  routes: [
    GoRoute(
      path: '/welcome',
      builder: (_, _) => const WelcomeScreen(),
      routes: [
        GoRoute(path: 'creator', builder: (_, _) => const CreatorScreen()),
        GoRoute(path: 'info', builder: (_, _) => const MyInfoScreen()),
        GoRoute(path: 'begin', builder: (_, _) => const BeginScreen()),
      ],
    ),
    GoRoute(
      path: '/my-info',
      builder: (_, _) => const MyInfoScreen(editing: true),
    ),
    GoRoute(path: '/backup', builder: (_, _) => const BackupRestoreScreen()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => MainShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/prayer', builder: (_, _) => const PrayerScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/wallpaper',
              builder: (_, _) => const WallpaperStudioWithAuto(),
              routes: [
                GoRoute(
                  path: 'customize',
                  builder: (_, _) => const WallpaperTextCustomizationScreen(),
                ),
                GoRoute(
                  path: 'text-style',
                  builder: (_, _) => const WallpaperTypographyScreen(),
                ),
                GoRoute(
                  path: 'auto',
                  builder: (_, _) => const WallpaperAutoScreen(),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/quran',
              builder: (_, state) => QuranScreen(
                key: ValueKey(state.uri.queryParameters['tab'] ?? 'read'),
                initialTab: state.uri.queryParameters['tab'] == 'listen' ? 1 : 0,
              ),
              routes: [
                GoRoute(
                  path: 'search',
                  builder: (_, _) => const SearchScreen(),
                ),
                GoRoute(
                  path: 'downloads',
                  builder: (_, _) => Scaffold(
                    appBar: AppBar(title: const Text('Downloads')),
                    body: const QuranDownloadsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'tafseer-home',
                  builder: (_, _) => const TafseerHomeScreen(),
                ),
                GoRoute(
                  path: 'tafseer-search',
                  builder: (_, _) => const TafseerSearchScreen(),
                ),
                GoRoute(
                  path: 'tafseer-packs',
                  builder: (_, _) => const TafseerPacksScreen(),
                ),
                GoRoute(
                  path: 'tafseer/:s/:a',
                  builder: (_, state) => TafseerScreen(
                    surah: int.tryParse(state.pathParameters['s'] ?? '') ?? 1,
                    ayah: int.tryParse(state.pathParameters['a'] ?? '') ?? 1,
                    packId: state.uri.queryParameters['pack'],
                  ),
                ),
                GoRoute(
                  path: 'bookmarks',
                  builder: (_, _) => const BookmarksScreen(),
                ),
                GoRoute(
                  path: 'settings',
                  builder: (_, _) => Scaffold(
                    appBar: AppBar(title: const Text('Quran Settings')),
                    body: const QuranSettingsScreen(),
                  ),
                ),
                GoRoute(
                  path: 'taraweeh/:surah',
                  builder: (_, state) => TaraweehPassageScreen(
                    surah: int.tryParse(state.pathParameters['surah'] ?? '') ?? 1,
                    startAyah: int.tryParse(state.uri.queryParameters['start'] ?? '') ?? 1,
                    endAyah: int.tryParse(state.uri.queryParameters['end'] ?? '') ?? 1,
                    episodeId: state.uri.queryParameters['episode'] ?? '',
                  ),
                ),
                GoRoute(
                  path: 'surah/:n',
                  builder: (_, state) => SurahScreen(
                    number: int.tryParse(state.pathParameters['n'] ?? '') ?? 1,
                    initialAyah: int.tryParse(
                      state.uri.queryParameters['ayah'] ?? '',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (_, _) => const MoreScreen(),
              routes: [
                GoRoute(path: 'about', builder: (_, _) => const AboutScreen()),
                GoRoute(
                  path: 'storage',
                  builder: (_, _) => const StorageManagementScreen(),
                ),
                GoRoute(
                  path: 'backup',
                  builder: (_, _) => const BackupRestoreScreen(),
                ),
                GoRoute(
                  path: 'search',
                  builder: (_, _) => const GlobalSearchScreen(),
                ),
                GoRoute(
                  path: 'settings',
                  builder: (_, _) => const SettingsScreen(),
                ),
                GoRoute(
                  path: 'prayer-settings',
                  builder: (_, _) => const PrayerSettingsScreen(),
                ),
                GoRoute(path: 'qibla', builder: (_, _) => const QiblaScreen()),
                GoRoute(
                  path: 'hadith',
                  builder: (_, _) => const HadithScreen(),
                ),
                GoRoute(
                  path: 'calendar',
                  builder: (_, _) => const CalendarScreen(),
                ),
                GoRoute(
                  path: 'ramadan',
                  builder: (_, _) => const RamadanScreen(),
                ),
                GoRoute(
                  path: 'quran-plan',
                  builder: (_, _) => const QuranPlanScreen(),
                ),
                GoRoute(
                  path: 'tafseer',
                  builder: (_, _) => const TafseerHomeScreen(),
                ),
                GoRoute(
                  path: 'tafseer-packs',
                  builder: (_, _) => const TafseerPacksScreen(),
                ),
                GoRoute(
                  path: 'bookmarks',
                  builder: (_, _) => const AllBookmarksScreen(),
                ),
                GoRoute(path: 'dhikr', builder: (_, _) => const DhikrScreen()),
                GoRoute(path: 'duas', builder: (_, _) => const DuasScreen()),
                GoRoute(
                  path: 'tafseer-search',
                  builder: (_, _) => const TafseerSearchScreen(),
                ),
                GoRoute(
                  path: 'sources',
                  builder: (_, _) => const SourcesScreen(),
                ),
                GoRoute(
                  path: 'offline',
                  builder: (_, _) => const OfflineContentScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
