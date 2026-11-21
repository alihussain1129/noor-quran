import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/content/content_providers.dart';
import 'quran_models.dart';
import 'quran_repository.dart';

final quranRepositoryProvider = Provider<QuranRepository>(
  (ref) => QuranRepository(ref.watch(databaseProvider)),
);

final surahListProvider = FutureProvider<List<SurahInfo>>(
  (ref) => ref.watch(quranRepositoryProvider).surahs(),
);

final surahAyahsProvider = FutureProvider.family<List<Ayah>, int>(
  (ref, surah) => ref.watch(quranRepositoryProvider).ayahs(surah),
);

final bismillahProvider = FutureProvider<String?>(
  (ref) => ref.watch(quranRepositoryProvider).bismillah(),
);
