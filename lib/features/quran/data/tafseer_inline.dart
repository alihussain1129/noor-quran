import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tafseer_blocks_providers.dart';

class TafseerInlineState {
  const TafseerInlineState(this.enabled, this.packId);
  final bool enabled;
  final String? packId;
}

/// Whether tafseer shows under each ayah, and from which edition.
class TafseerInlineNotifier extends Notifier<TafseerInlineState> {
  static const _kOn = 'quran.tafseerInline.on';
  static const _kPack = 'quran.tafseerInline.pack';

  @override
  TafseerInlineState build() {
    _load();
    return const TafseerInlineState(false, null);
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      state = TafseerInlineState(p.getBool(_kOn) ?? false, p.getString(_kPack));
    } catch (_) {
      // Stays off; reading still works.
    }
  }

  Future<void> setEnabled(bool v) async {
    state = TafseerInlineState(v, state.packId);
    try {
      await (await SharedPreferences.getInstance()).setBool(_kOn, v);
    } catch (_) {}
  }

  Future<void> setPack(String id) async {
    state = TafseerInlineState(state.enabled, id);
    try {
      await (await SharedPreferences.getInstance()).setString(_kPack, id);
    } catch (_) {}
  }
}

final tafseerInlineProvider =
    NotifierProvider<TafseerInlineNotifier, TafseerInlineState>(
      TafseerInlineNotifier.new,
    );

/// All blocks with text for one surah, grouped under the first ayah of their
/// range, so one query serves the whole surah screen.
final tafseerSurahBlocksProvider =
    FutureProvider.family<
      Map<int, List<TafseerBlock>>,
      ({String pack, int surah})
    >(
      (ref, k) => ref
          .watch(tafseerBlocksRepositoryProvider)
          .byAyahStart(k.pack, k.surah),
    );
