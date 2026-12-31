import 'dart:async';

import 'package:flutter/foundation.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import '../../../core/storage/prefs.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../quran/data/quran_models.dart';
import '../../quran/data/quran_providers.dart';
import '../../quran/data/surah_meta_data.dart';
import 'hadith_layer.dart';
import 'hadith_library.dart';
import 'hadith_source.dart';
import 'hadith_wallpaper_snapshot.dart';
import 'wallpaper_auto_plan.dart';
import 'wallpaper_occasion.dart';
import 'builtin_wallpaper_catalog.dart';
import 'wallpaper_generation_store.dart';
import 'wallpaper_library.dart';
import 'live_wallpaper_channel.dart';
import 'wallpaper_image_renderer.dart';
import 'wallpaper_planner.dart';
import 'wallpaper_settings.dart';
import 'wallpaper_settings_store.dart';
import 'wallpaper_snapshot.dart';
import 'wallpaper_ayah_bundle.dart';
import 'wallpaper_text.dart';

const kAutoEnabledKey = 'wallpaper.auto.enabled';
const kAutoPrayerScenesKey = 'wallpaper.auto.prayerScenes';
const kAutoWidthKey = 'wallpaper.auto.width';
const kAutoHeightKey = 'wallpaper.auto.height';
const kAutoRootKey = 'wallpaper.auto.root';
const kAutoStatusKey = 'wallpaper.auto.status';

const autoHorizonDays = 3;

void _log(String m) => debugPrint('NoorAuto: $m');
const _refreshWhenBelow = Duration(hours: 36);

/// Changes to the device timezone must invalidate precomputed prayer-time
/// wallpaper slots so the next offline refresh replans them in local time.
String wallpaperTimeZoneKey(String name, int offsetMinutes) =>
    '${name.trim()}:$offsetMinutes';

class AutoRunResult {
  const AutoRunResult(
    this.ok,
    this.message, {
    this.created = false,
    this.activated = false,
  });

  final bool ok;
  final String message;

  /// A new generation was built and written to disk.
  final bool created;

  /// active.json was read back and points at the new generation.
  final bool activated;
}

/// A small, per-run cache of fully prepared background pixels and their
/// contrast colour. The cache is deliberately bounded to two entries so a
/// large personal photo collection cannot turn schedule generation into a
/// long-lived memory spike.
class _PreparedWallpaperBackground {
  const _PreparedWallpaperBackground(this.bytes, this.textColor);

  final Uint8List bytes;
  final Color textColor;
}

/// The folder the Android wallpaper reads. The app asks Android once and
/// remembers it; the background job then uses the saved path.
Future<Directory> resolveGenerationRoot(SharedPreferences prefs) async {
  final saved = prefs.getString(kAutoRootKey);
  if (saved != null && saved.isNotEmpty) {
    return Directory(saved);
  }
  final dbDir = await getDatabasesPath();
  return Directory(p.join(p.dirname(dbDir), 'files', 'noor_wallpaper'));
}

/// Refreshes date, Hijri and prayer data for a manually selected wallpaper.
/// The Ayah/Hadith and its already-rendered text layer are preserved.
Future<AutoRunResult> refreshWallpaperDateData(
  ProviderContainer container,
) async {
  try {
    final prefs = container.read(sharedPrefsProvider);
    final currentSettings = container.read(wallpaperSettingsProvider);
    final prayer = container.read(prayerSettingsProvider);
    final root = await resolveGenerationRoot(prefs);
    final store = WallpaperGenerationStore(root);
    final active = await store.resolveActive();

    Map<String, Object?>? previous;
    Uint8List? layer;
    Uint8List? background;
    if (active != null) {
      final decoded = jsonDecode(await active.file('snapshot.json').readAsString());
      if (decoded is! Map) {
        return const AutoRunResult(false, 'The active wallpaper snapshot is invalid.');
      }
      previous = Map<String, Object?>.from(decoded);
      if (active.hasLayer) layer = await active.file('layer.png').readAsBytes();
      if (active.hasBackground) {
        background = await active.file('background.png').readAsBytes();
      }
    } else {
      final raw = prefs.getString(liveWallpaperSnapshotPreferenceKey);
      if (raw == null) {
        return const AutoRunResult(true, 'No manually selected live wallpaper needs a date refresh.');
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const AutoRunResult(false, 'The saved live wallpaper snapshot is invalid.');
      }
      previous = Map<String, Object?>.from(decoded);
    }

    final previousSnapshot = previous;
    if (previousSnapshot == null) {
      return const AutoRunResult(false, 'No wallpaper snapshot is available to refresh.');
    }
    final savedSettings = previousSnapshot['settings'];
    final settings = savedSettings is Map
        ? WallpaperSettings.fromJson(Map<String, Object?>.from(savedSettings))
        : currentSettings;
    final ayahRaw = previousSnapshot['ayah'];
    AyahContent? ayah;
    if (ayahRaw is Map) {
      final surah = ayahRaw['surah'];
      final number = ayahRaw['ayah'];
      final arabic = ayahRaw['arabic'];
      if (surah is int && number is int && arabic is String) {
        ayah = AyahContent(
          surah: surah,
          ayah: number,
          arabic: arabic,
          translation: ayahRaw['translation'] is String
              ? ayahRaw['translation'] as String
              : null,
        );
      }
    }

    final base = buildWallpaperSnapshot(
      settings: settings,
      prayer: prayer,
      now: DateTime.now(),
      ayah: ayah,
    );
    const liveDataKeys = [
      'dateKey',
      'gregorian',
      'hijri',
      'prayers',
      'tomorrowFajr',
    ];
    final liveDataIsCurrent = liveDataKeys.every(
      (key) => jsonEncode(previousSnapshot[key]) == jsonEncode(base[key]),
    );
    if (liveDataIsCurrent) {
      return const AutoRunResult(true, 'Wallpaper date and prayer data are current.');
    }

    final oldContent = previousSnapshot['content'];
    final updated = oldContent is Map && oldContent['kind'] == 'hadith'
        ? withHadithContent(base, Map<String, Object?>.from(oldContent))
        : base;
    final json = jsonEncode(updated);

    if (active != null) {
      final id = await store.publish(
        snapshotJson: json,
        layer: layer,
        background: background,
      );
      if (id == null) {
        return const AutoRunResult(false, 'The updated wallpaper date data could not be saved.');
      }
    }
    final saved = await prefs.setString(liveWallpaperSnapshotPreferenceKey, json);
    if (!saved) {
      return const AutoRunResult(false, 'The updated wallpaper date data could not be saved.');
    }
    return AutoRunResult(
      true,
      'Wallpaper date, Hijri date and prayer countdown data refreshed.',
      created: active != null,
      activated: active != null,
    );
  } catch (error, stack) {
    _log('wallpaper date refresh failed: $error\\n$stack');
    return const AutoRunResult(false, 'Wallpaper date and prayer data could not be refreshed.');
  }
}

/// Recalculates date, Hijri and prayer data for every existing rotation
/// slot without changing its Ayah/Hadith, text layer or background.
Future<AutoRunResult> refreshScheduledWallpaperDateData(
  ProviderContainer container,
  SharedPreferences prefs,
) async {
  final root = await resolveGenerationRoot(prefs);
  final scheduleFile = File(p.join(root.path, 'schedule.json'));
  if (!await scheduleFile.exists()) {
    return const AutoRunResult(true, 'No automatic wallpaper schedule needs a date refresh.');
  }
  final lock = await _takeEngineLock(root);
  if (lock == null) {
    return const AutoRunResult(false, 'Another wallpaper update is running. Please try again shortly.');
  }
  try {
    final decoded = jsonDecode(await scheduleFile.readAsString());
    if (decoded is! Map<String, dynamic> || decoded['v'] != 1) {
      return const AutoRunResult(false, 'The wallpaper rotation schedule is invalid.');
    }
    final rawSlots = decoded['slots'];
    if (rawSlots is! List || rawSlots.isEmpty) {
      return const AutoRunResult(true, 'The wallpaper rotation schedule has no slots.');
    }
    final prayer = container.read(prayerSettingsProvider);
    final store = WallpaperGenerationStore(root);
    final updatedSlots = <Map<String, Object?>>[];
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final todayStart = DateTime(now.year, now.month, now.day);
    final activeScheduleStart = rawSlots
        .whereType<Map>()
        .map((slot) => slot['s'])
        .whereType<int>()
        .where((start) => start <= nowMs)
        .fold<int?>(null, (latest, start) =>
            latest == null || start > latest ? start : latest);
    var currentSlotId = '';
    var currentSlotStart = -1;
    var created = 0;

    const liveDataKeys = [
      'dateKey',
      'gregorian',
      'hijri',
      'prayers',
      'tomorrowFajr',
    ];

    for (final rawSlot in rawSlots) {
      if (rawSlot is! Map ||
          rawSlot['id'] is! String ||
          rawSlot['s'] is! int) {
        return const AutoRunResult(false, 'A wallpaper rotation slot is invalid.');
      }
      final slot = Map<String, Object?>.from(rawSlot);
      final generation = await store.loadGeneration(slot['id'] as String);
      if (generation == null) {
        return const AutoRunResult(
          false,
          'A scheduled wallpaper generation could not be verified. The existing schedule was kept.',
        );
      }
      final rawSnapshot = jsonDecode(
        await generation.file('snapshot.json').readAsString(),
      );
      if (rawSnapshot is! Map) {
        return const AutoRunResult(false, 'A scheduled wallpaper snapshot is invalid.');
      }
      final previous = Map<String, Object?>.from(rawSnapshot);
      final rawSettings = previous['settings'];
      if (rawSettings is! Map) {
        return const AutoRunResult(false, 'A scheduled wallpaper settings snapshot is missing.');
      }
      final settings = WallpaperSettings.fromJson(
        Map<String, Object?>.from(rawSettings),
      );
      final slotStart = DateTime.fromMillisecondsSinceEpoch(slot['s'] as int);
      // A slot that began yesterday can remain active after midnight until
      // the first slot of today starts. Its live date/prayer data must still
      // roll forward to today, without changing the wallpaper content.
      final dataDate = slot['s'] == activeScheduleStart &&
              slotStart.isBefore(todayStart)
          ? todayStart
          : slotStart;
      AyahContent? ayah;
      final ayahRaw = previous['ayah'];
      if (ayahRaw is Map) {
        final surah = ayahRaw['surah'];
        final number = ayahRaw['ayah'];
        final arabic = ayahRaw['arabic'];
        if (surah is! int || number is! int || arabic is! String) {
          return const AutoRunResult(false, 'A scheduled Quran Ayah snapshot is invalid.');
        }
        ayah = AyahContent(
          surah: surah,
          ayah: number,
          arabic: arabic,
          translation: ayahRaw['translation'] is String
              ? ayahRaw['translation'] as String
              : null,
        );
      }
      final base = buildWallpaperSnapshot(
        settings: settings,
        prayer: prayer,
        now: dataDate,
        ayah: ayah,
      );
      final oldContent = previous['content'];
      final updated = oldContent is Map && oldContent['kind'] == 'hadith'
          ? withHadithContent(base, Map<String, Object?>.from(oldContent))
          : base;
      final isCurrent = liveDataKeys.every(
        (key) => jsonEncode(previous[key]) == jsonEncode(updated[key]),
      );
      if (isCurrent) {
        updatedSlots.add(slot);
      } else {
        final layer = generation.hasLayer
            ? await generation.file('layer.png').readAsBytes()
            : null;
        final background = generation.hasBackground
            ? await generation.file('background.png').readAsBytes()
            : null;
        final newId = await store.publish(
          snapshotJson: jsonEncode(updated),
          layer: layer,
          background: background,
          activate: false,
        );
        if (newId == null) {
          return const AutoRunResult(
            false,
            'A wallpaper date update could not be saved. The existing schedule was kept.',
          );
        }
        created++;
        slot['id'] = newId;
        updatedSlots.add(slot);
      }
      final start = slot['s'] as int;
      if (start <= nowMs && start >= currentSlotStart) {
        currentSlotStart = start;
        currentSlotId = slot['id']! as String;
      }
    }

    if (currentSlotId.isEmpty) {
      currentSlotId = updatedSlots.first['id']! as String;
    }
    if (created > 0) {
      decoded['slots'] = updatedSlots;
      decoded['createdAt'] = nowMs;
      final temp = File('${root.path}/schedule.json.tmp');
      await temp.writeAsString(jsonEncode(decoded), flush: true);
      await temp.rename(scheduleFile.path);
    }
    // Repair the active fallback pointer even when the snapshots were already
    // current; a previous interrupted pointer switch must not remain stale.
    if (!await store.activateExisting(currentSlotId)) {
      return const AutoRunResult(
        false,
        'The updated schedule was saved, but its current wallpaper could not be activated.',
        created: true,
      );
    }
    try {
      await store.pruneUnreferenced(
        keepIds: updatedSlots
            .map((slot) => slot['id'])
            .whereType<String>()
            .toSet(),
      );
    } catch (_) {
      // Cleanup is best effort; the committed schedule remains valid.
    }
    return AutoRunResult(
      true,
      created == 0
          ? 'Scheduled wallpaper dates and prayer times are current.'
          : 'Scheduled wallpaper dates, Hijri dates and prayer countdowns were refreshed.',
      created: created,
      activated: true,
    );
  } catch (error, stack) {
    _log('scheduled wallpaper date refresh failed: $error\\n$stack');
    return const AutoRunResult(
      false,
      'Scheduled wallpaper dates and prayer times could not be refreshed.',
    );
  } finally {
    _releaseEngineLock(lock);
  }
}

/// Re-renders every generation already referenced by schedule.json while
/// preserving each slot's Ayah/Hadith and background. A text-colour change must
/// not silently replace the user's upcoming wallpaper choices.
Future<AutoRunResult?> _refreshScheduledWallpaperText(
  ProviderContainer container,
  SharedPreferences prefs,
) async {
  final root = await resolveGenerationRoot(prefs);
  final scheduleFile = File(p.join(root.path, 'schedule.json'));
  if (!await scheduleFile.exists()) return null;

  final lock = await _takeEngineLock(root);
  if (lock == null) {
    return const AutoRunResult(
      false,
      'Another wallpaper update is running. Please try again shortly.',
    );
  }
  try {
    final decoded = jsonDecode(await scheduleFile.readAsString());
    if (decoded is! Map<String, dynamic> || decoded['v'] != 1) {
      return const AutoRunResult(false, 'The wallpaper rotation schedule is invalid.');
    }
    final rawSlots = decoded['slots'];
    if (rawSlots is! List || rawSlots.isEmpty) {
      return const AutoRunResult(false, 'The wallpaper rotation schedule has no slots.');
    }

    final savedSettings = container.read(wallpaperSettingsProvider);
    final settings = savedSettings.backgroundMode == BackgroundMode.fixed
        ? savedSettings.copyWith(backgroundMode: BackgroundMode.sequential)
        : savedSettings;
    final prayer = container.read(prayerSettingsProvider);
    final hadith = await loadHadithLibrary();
    final hadithPool =
        hadith?.poolFor(settings.translationLang) ?? <ContentRef>[];
    const prayerScenes = false;
    final width = prefs.getInt(kAutoWidthKey) ?? 1080;
    final height = prefs.getInt(kAutoHeightKey) ?? 2340;
    final prayerFingerprint = [
      prayer.method.name,
      prayer.hanafi,
      prayer.latitude,
      prayer.longitude,
    ];
    final timezoneFingerprint = wallpaperTimeZoneKey(
      DateTime.now().timeZoneName,
      DateTime.now().timeZoneOffset.inMinutes,
    );
    final hadithFingerprint = sha256
        .convert(utf8.encode(hadithPool.map((item) => item.key).join('|')))
        .toString();
    final renderFingerprint = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              's': settings.toJson(),
              'p': prayerFingerprint,
              'timezone': timezoneFingerprint,
              'ps': prayerScenes,
              'w': width,
              'h': height,
              'occasionPolicy': wallpaperOccasionPolicyVersion,
              'hadithPool': hadithFingerprint,
            }),
          ),
        )
        .toString();

    final store = WallpaperGenerationStore(root);
    final updatedSlots = <Map<String, Object?>>[];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var currentSlotId = '';
    var currentSlotStart = -1;
    var created = 0;

    for (final rawSlot in rawSlots) {
      if (rawSlot is! Map ||
          rawSlot['id'] is! String ||
          rawSlot['s'] is! int) {
        return const AutoRunResult(false, 'A wallpaper rotation slot is invalid.');
      }
      final slot = Map<String, Object?>.from(rawSlot);
      final oldId = slot['id'] as String;
      final generation = await store.loadGeneration(oldId);
      if (generation == null) {
        return const AutoRunResult(
          false,
          'A scheduled wallpaper generation could not be verified. The existing schedule was kept.',
        );
      }
      final rawSnapshot = jsonDecode(
        await generation.file('snapshot.json').readAsString(),
      );
      if (rawSnapshot is! Map) {
        return const AutoRunResult(false, 'A scheduled wallpaper snapshot is invalid.');
      }
      final snapshot = Map<String, Object?>.from(rawSnapshot);
      final oldSettings = snapshot['settings'];
      final backgroundId = oldSettings is Map && oldSettings['backgroundId'] is String
          ? oldSettings['backgroundId'] as String
          : settings.backgroundId;
      final effective = settings.copyWith(backgroundId: backgroundId);
      final background = generation.hasBackground
          ? await generation.file('background.png').readAsBytes()
          : null;
      Uint8List? layer;
      var removeLayer = false;

      final ayah = snapshot['ayah'];
      if (ayah is Map) {
        final surah = ayah['surah'];
        final number = ayah['ayah'];
        final arabic = ayah['arabic'];
        if (surah is! int || number is! int || arabic is! String) {
          return const AutoRunResult(false, 'A scheduled Quran wallpaper has invalid Ayah data.');
        }
        if (effective.showAyah) {
          final bundle = await loadAyahBundle(
            container: container,
            settings: effective,
            surah: surah,
            ayah: number,
            arabic: arabic,
          );
          layer = await renderAyahLayer(
            bundle: bundle,
            settings: effective,
            width: width,
            height: height,
            backgroundPng: background,
            backgroundOverlayOpacity: effective.overlayOpacity,
          );
          if (layer == null && generation.hasLayer) {
            return const AutoRunResult(
              false,
              'A scheduled Quran text layer could not be rebuilt. The existing schedule was kept.',
            );
          }
        } else {
          snapshot['ayah'] = null;
          removeLayer = true;
        }
      } else {
        final content = snapshot['content'];
        if (content is Map && content['kind'] == 'hadith') {
          final reference = content['reference'];
          if (reference is! String || reference.trim().isEmpty) {
            return const AutoRunResult(false, 'A scheduled Hadith reference is missing.');
          }
          final arabic = effective.showArabic && content['arabic'] is String
              ? content['arabic'] as String?
              : null;
          final translation = effective.showTranslation &&
                  content['translation'] is String
              ? content['translation'] as String?
              : null;
          if ((arabic == null || arabic.trim().isEmpty) &&
              (translation == null || translation.trim().isEmpty)) {
            return const AutoRunResult(false, 'The current settings hide all scheduled Hadith text.');
          }
          layer = await renderHadithLayerPng(
            width: width,
            height: height,
            arabic: arabic,
            translation: translation,
            urdu: content['translationLang'] == TranslationLang.urdu.name,
            reference: reference,
            referenceStyle: effective.typography.reference,
            grade: content['grade'] is String ? content['grade'] as String : '',
            attribution: content['attribution'] is String
                ? content['attribution'] as String
                : '',
            color: Color(effective.textColor),
            shadow: effective.shadow,
            shadowStrength: effective.shadowStrength,
            backgroundPng: background,
            backgroundOverlayOpacity: effective.overlayOpacity,
            adaptTextColor:
                effective.textColorMode != WallpaperTextColorMode.custom,
          );
          if (layer == null && generation.hasLayer) {
            return const AutoRunResult(
              false,
              'A scheduled Hadith text layer could not be rebuilt. The existing schedule was kept.',
            );
          }
        } else if (generation.hasLayer) {
          layer = await generation.file('layer.png').readAsBytes();
        }
      }

      snapshot['settings'] = effective.toJson();
      final newId = await store.publish(
        snapshotJson: jsonEncode(snapshot),
        activate: false,
        layer: removeLayer
            ? null
            : (layer ??
                  (generation.hasLayer
                      ? await generation.file('layer.png').readAsBytes()
                      : null)),
        background: background,
      );
      if (newId == null) {
        return const AutoRunResult(
          false,
          'A scheduled wallpaper could not be published. The existing schedule was kept.',
        );
      }
      created++;
      slot['id'] = newId;
      updatedSlots.add(slot);
      final start = slot['s'] as int;
      if (start <= nowMs && start >= currentSlotStart) {
        currentSlotStart = start;
        currentSlotId = newId;
      }
    }

    if (currentSlotId.isEmpty) {
      currentSlotId = updatedSlots.first['id']! as String;
    }
    decoded['slots'] = updatedSlots;
    decoded['renderFp'] = renderFingerprint;
    decoded['createdAt'] = nowMs;
    final temp = File('${root.path}/schedule.json.tmp');
    await temp.writeAsString(jsonEncode(decoded), flush: true);
    await temp.rename(scheduleFile.path);
    if (!await store.activateExisting(currentSlotId)) {
      return const AutoRunResult(
        false,
        'The updated schedule was saved, but its current wallpaper could not be activated.',
        created: true,
      );
    }
    try {
      await store.pruneUnreferenced(
        keepIds: updatedSlots
            .map((slot) => slot['id'])
            .whereType<String>()
            .toSet(),
      );
    } catch (_) {
      // Cleanup is best effort; the newly committed schedule remains valid.
    }
    return AutoRunResult(
      true,
      'Wallpaper text appearance updated across the current and upcoming rotation slots.',
      created: created,
      activated: true,
    );
  } catch (error, stack) {
    _log('scheduled wallpaper text refresh failed: $error\\n$stack');
    return const AutoRunResult(
      false,
      'Wallpaper text appearance could not be updated across the rotation schedule.',
    );
  } finally {
    _releaseEngineLock(lock);
  }
}

/// Refreshes the older direct-live-wallpaper path, which stores its
/// snapshot in Android preferences rather than a generation directory.
Future<AutoRunResult> _refreshLegacyLiveWallpaperText(
  ProviderContainer container,
  SharedPreferences prefs,
  WallpaperSettings current,
) async {
  try {
    final raw = prefs.getString(liveWallpaperSnapshotPreferenceKey);
    if (raw == null) {
      return const AutoRunResult(
        false,
        'No active wallpaper generation was found.',
      );
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const AutoRunResult(false, 'The saved live wallpaper data is invalid.');
    }
    final snapshot = Map<String, Object?>.from(decoded);
    final oldSettings = snapshot['settings'];
    if (oldSettings is! Map) {
      return const AutoRunResult(false, 'The saved live wallpaper settings are missing.');
    }

    final rootPath = await liveWallpaperGenerationRoot();
    if (rootPath == null || rootPath.isEmpty) {
      return const AutoRunResult(false, 'Android wallpaper storage is unavailable.');
    }
    final backgroundFile = File(p.join(p.dirname(rootPath), 'noor_background.png'));
    final background = await backgroundFile.exists()
        ? await backgroundFile.readAsBytes()
        : null;
    final savedColor = oldSettings['textColor'];
    final fallbackColor = current.textColorMode == WallpaperTextColorMode.custom
        ? current.textColor
        : background == null
            ? adaptiveWallpaperTextColorForColor(
                const Color(0xFF0E4040),
                blackOverlayOpacity: current.overlayOpacity,
              ).toARGB32()
            : (savedColor is int ? savedColor : current.textColor);
    final effective = current.copyWith(
      backgroundId: oldSettings['backgroundId'] is String
          ? oldSettings['backgroundId'] as String
          : current.backgroundId,
      textColor: fallbackColor,
    );
    final width = prefs.getInt(liveWallpaperWidthPreferenceKey) ??
        prefs.getInt(kAutoWidthKey) ??
        1080;
    final height = prefs.getInt(liveWallpaperHeightPreferenceKey) ??
        prefs.getInt(kAutoHeightKey) ??
        1920;

    Uint8List? layer;
    final ayah = snapshot['ayah'];
    if (ayah is Map) {
      final surah = ayah['surah'];
      final number = ayah['ayah'];
      final arabic = ayah['arabic'];
      if (surah is! int || number is! int || arabic is! String) {
        return const AutoRunResult(false, 'The saved Quran wallpaper content is invalid.');
      }
      if (effective.showAyah) {
        final bundle = await loadAyahBundle(
          container: container,
          settings: effective,
          surah: surah,
          ayah: number,
          arabic: arabic,
        );
        layer = await renderAyahLayer(
          bundle: bundle,
          settings: effective,
          width: width,
          height: height,
          backgroundPng: background,
          backgroundOverlayOpacity: effective.overlayOpacity,
        );
      } else {
        snapshot['ayah'] = null;
      }
    } else {
      final content = snapshot['content'];
      if (content is Map && content['kind'] == 'hadith') {
        final reference = content['reference'];
        if (reference is! String || reference.trim().isEmpty) {
          return const AutoRunResult(false, 'The saved Hadith reference is missing.');
        }
        final arabic = effective.showArabic && content['arabic'] is String
            ? content['arabic'] as String
            : null;
        final translation = effective.showTranslation &&
                content['translation'] is String
            ? content['translation'] as String
            : null;
        if ((arabic == null || arabic.trim().isEmpty) &&
            (translation == null || translation.trim().isEmpty)) {
          return const AutoRunResult(false, 'The current settings hide all Hadith text.');
        }
        layer = await renderHadithLayerPng(
          width: width,
          height: height,
          arabic: arabic,
          translation: translation,
          urdu: content['translationLang'] == TranslationLang.urdu.name,
          reference: reference,
          referenceStyle: effective.typography.reference,
          grade: content['grade'] is String ? content['grade'] as String : '',
          attribution: content['attribution'] is String
              ? content['attribution'] as String
              : '',
          color: Color(effective.textColor),
          shadow: effective.shadow,
          shadowStrength: effective.shadowStrength,
          backgroundPng: background,
          backgroundOverlayOpacity: effective.overlayOpacity,
          adaptTextColor: effective.textColorMode != WallpaperTextColorMode.custom,
        );
      }
    }

    snapshot['settings'] = effective.toJson();
    final saved = await saveLiveContent(jsonEncode(snapshot), layer);
    if (!saved) {
      return const AutoRunResult(false, 'The updated wallpaper text could not be saved.');
    }
    await prefs.setString(liveWallpaperSnapshotPreferenceKey, jsonEncode(snapshot));
    if (!await refreshLiveWallpaper()) {
      return const AutoRunResult(
        false,
        'Wallpaper settings were saved, but Android could not refresh the live wallpaper immediately.',
        created: true,
        activated: true,
      );
    }
    return const AutoRunResult(
      true,
      'Wallpaper text appearance updated.',
      created: true,
      activated: true,
    );
  } catch (error, stack) {
    _log('legacy wallpaper text refresh failed: $error\\n$stack');
    return const AutoRunResult(false, 'The wallpaper text appearance could not be updated.');
  }
}

/// Rebuilds the visible wallpaper after a text presentation change. When
/// rotation is active, the complete deterministic schedule is regenerated so
/// future slots cannot restore stale colours or typography. Manual live
/// wallpapers use their persisted legacy snapshot as a fallback.
Future<AutoRunResult> refreshActiveWallpaperText(
  ProviderContainer container,
) async {
  final prefs = container.read(sharedPrefsProvider);
  final current = container.read(wallpaperSettingsProvider);

  try {
    if (prefs.getBool(kAutoEnabledKey) ?? false) {
      if (current.rotation != RotationInterval.manual ||
          current.customIntervalEnabled) {
        final scheduled = await _refreshScheduledWallpaperText(
          container,
          prefs,
        );
        if (scheduled != null) {
          if (!scheduled.ok) return scheduled;
          if (!await refreshLiveWallpaper()) {
            return AutoRunResult(
              false,
              'Wallpaper text was updated for all rotation slots, but Android could not refresh immediately.',
              created: scheduled.created,
              activated: scheduled.activated,
            );
          }
          return scheduled;
        }
      } else {
        await clearAutoWallpaperSchedule(prefs);
      }
    }

    final root = await resolveGenerationRoot(prefs);
    final store = WallpaperGenerationStore(root);
    final active = await store.resolveActive();
    if (active == null) {
      return _refreshLegacyLiveWallpaperText(container, prefs, current);
    }

    final snapshotFile = active.file('snapshot.json');
    final snapshot = jsonDecode(await snapshotFile.readAsString());
    if (snapshot is! Map<String, dynamic>) {
      return const AutoRunResult(false, 'The active wallpaper data is invalid.');
    }
    final oldSettings = snapshot['settings'];
    if (oldSettings is! Map) {
      return const AutoRunResult(false, 'The active wallpaper settings are missing.');
    }

    final savedColor = oldSettings['textColor'];
    final effective = current.copyWith(
      backgroundId: oldSettings['backgroundId'] is String
          ? oldSettings['backgroundId'] as String
          : current.backgroundId,
      textColor: current.textColorMode == WallpaperTextColorMode.custom
          ? current.textColor
          : (savedColor is int ? savedColor : current.textColor),
    );

    Uint8List? background;
    if (active.hasBackground) {
      background = await active.file('background.png').readAsBytes();
    }
    Uint8List? layer;
    var removeExistingLayer = false;
    final width = prefs.getInt(kAutoWidthKey) ?? 1080;
    final height = prefs.getInt(kAutoHeightKey) ?? 1920;
    final ayah = snapshot['ayah'];
    if (ayah is Map) {
      final surah = ayah['surah'];
      final number = ayah['ayah'];
      final arabic = ayah['arabic'];
      if (surah is int && number is int && arabic is String) {
        final bundle = await loadAyahBundle(
          container: container,
          settings: effective,
          surah: surah,
          ayah: number,
          arabic: arabic,
        );
        if (effective.showAyah) {
          layer = await renderAyahLayer(
            bundle: bundle,
            settings: effective,
            width: width,
            height: height,
            backgroundPng: background,
            backgroundOverlayOpacity: effective.overlayOpacity,
          );
        } else {
          snapshot['ayah'] = null;
          removeExistingLayer = true;
        }
      }
    } else {
      // Hadith generations store their complete display text in the snapshot.
      // Rebuild the transparent layer as well; otherwise a colour change would
      // update the clock/prayer rows but leave the old hadith pixels untouched.
      final content = snapshot['content'];
      if (content is Map && content['kind'] == 'hadith') {
        final reference = content['reference'];
        if (reference is! String || reference.trim().isEmpty) {
          return const AutoRunResult(false, 'The active hadith reference is missing.');
        }
        final arabic = effective.showArabic && content['arabic'] is String
            ? content['arabic'] as String?
            : null;
        final translation = effective.showTranslation &&
                content['translation'] is String
            ? content['translation'] as String?
            : null;
        if ((arabic == null || arabic.trim().isEmpty) &&
            (translation == null || translation.trim().isEmpty)) {
          return const AutoRunResult(false, 'The current settings hide all Hadith text.');
        }
        layer = await renderHadithLayerPng(
          width: width,
          height: height,
          arabic: arabic,
          translation: translation,
          urdu: content['translationLang'] == TranslationLang.urdu.name,
          reference: reference,
          referenceStyle: effective.typography.reference,
          grade: content['grade'] is String ? content['grade'] as String : '',
          attribution: content['attribution'] is String
              ? content['attribution'] as String
              : '',
          color: Color(effective.textColor),
          shadow: effective.shadow,
          shadowStrength: effective.shadowStrength,
          backgroundPng: background,
          backgroundOverlayOpacity: effective.overlayOpacity,
          adaptTextColor: effective.textColorMode != WallpaperTextColorMode.custom,
        );
      }
    }

    snapshot['settings'] = effective.toJson();
    final published = await store.publish(
      snapshotJson: jsonEncode(snapshot),
      layer: removeExistingLayer
          ? null
          : (layer ?? (active.hasLayer ? await active.file('layer.png').readAsBytes() : null)),
      background: background,
    );
    if (published == null) {
      return const AutoRunResult(false, 'The updated wallpaper text settings could not be activated.');
    }
    // Publishing the generation changes the on-disk pointer, but Android's
    // wallpaper engine otherwise notices it only on its next minute tick.
    // Request an immediate draw so colour changes are visible as soon as the
    // user selects them. A missing/inactive platform service must not discard
    // the safely published settings; it will use them on its next activation.
    final refreshed = await refreshLiveWallpaper();
    if (!refreshed) {
      return const AutoRunResult(
        false,
        'Settings were saved, but Android could not refresh the wallpaper immediately. Reopen or reapply the live wallpaper.',
        created: true,
        activated: true,
      );
    }
    return const AutoRunResult(
      true,
      'Wallpaper text appearance updated.',
      created: true,
      activated: true,
    );
  } catch (error, stack) {
    _log('active text refresh failed: $error\\n$stack');
    return const AutoRunResult(false, 'The wallpaper text colour could not be updated.');
  }
}

/// Removes future rotation slots while preserving the currently active
/// generation and all wallpaper files. Android then keeps showing that image.
Future<void> clearAutoWallpaperSchedule(SharedPreferences prefs) async {
  final root = await resolveGenerationRoot(prefs);
  final schedule = File(p.join(root.path, 'schedule.json'));
  if (await schedule.exists()) {
    await schedule.delete();
  }
  final pending = File(p.join(root.path, 'schedule.json.tmp'));
  if (await pending.exists()) {
    await pending.delete();
  }
}

// The Quran's Ayah index is immutable. Build it once and reuse it for
// every schedule refresh instead of allocating thousands of ContentRefs.
final List<ContentRef> _cachedAyahPool = List<ContentRef>.unmodifiable([
  for (final s in surahMetaData)
    for (var a = 1; a <= s.ayahs; a++)
      ContentRef(ContentKind.ayah, '${s.number}:$a'),
]);

List<ContentRef> _ayahPool() => _cachedAyahPool;

/// Plans and prepares the next days of wallpapers and writes schedule.json.
/// Safe to call often: it does nothing when the schedule is still fresh.
/// It never touches the wallpaper that is showing if anything goes wrong.
Future<AutoRunResult> runAutoWallpaper(
  ProviderContainer container, {
  DateTime? now,
  bool force = false,
  bool advance = false,
}) async {
  final prefs = container.read(sharedPrefsProvider);
  AutoRunResult result;
  try {
    _log('run start force=$force advance=$advance');
    result = await _run(
      container,
      prefs,
      now ?? DateTime.now(),
      force,
      advance,
    ).timeout(const Duration(minutes: 5));
    _log('run end ok=${result.ok} msg=${result.message}');
  } catch (e) {
    _log('run failed: $e');
    result = AutoRunResult(false, 'Auto change failed: $e');
  }
  try {
    await prefs.setString(
      kAutoStatusKey,
      jsonEncode({
        'at': DateTime.now().millisecondsSinceEpoch,
        'ok': result.ok,
        'message': result.message,
      }),
    );
  } catch (_) {
    // The status line is only informational.
  }
  return result;
}

Future<AutoRunResult> _run(
  ProviderContainer container,
  SharedPreferences prefs,
  DateTime now,
  bool force,
  bool advance,
) async {
  if (!(prefs.getBool(kAutoEnabledKey) ?? false)) {
    return const AutoRunResult(true, 'Auto change is off.');
  }
  final savedSettings = container.read(wallpaperSettingsProvider);
  final settings = savedSettings.backgroundMode == BackgroundMode.fixed
      ? savedSettings.copyWith(backgroundMode: BackgroundMode.sequential)
      : savedSettings;
  final prayer = container.read(prayerSettingsProvider);
  if (settings.rotation == RotationInterval.manual &&
      !settings.customIntervalEnabled &&
      !advance) {
    await clearAutoWallpaperSchedule(prefs);
    return const AutoRunResult(
      true,
      'Rotation is set to manual. The current wallpaper will stay in place.',
    );
  }
  // Update Now is an explicit one-off action, even when automatic rotation
  // is set to Manual. Build a temporary occasion-aware plan only to identify
  // the current content kind and scene; do not change the saved setting.
  final planningSettings = settings.rotation == RotationInterval.manual
      ? settings.copyWith(
          rotation: prayer.hasLocation
              ? RotationInterval.byPrayer
              : RotationInterval.daily,
        )
      : settings;
  // Classic prayer-specific gradient scenes are no longer part of the library.
  const prayerScenes = false;
  final width = prefs.getInt(kAutoWidthKey) ?? 1080;
  final height = prefs.getInt(kAutoHeightKey) ?? 2340;

  // A special Hijri occasion may temporarily override a Quran-only
  // preference with mixed content. Load the eligible library so the planner
  // can make that decision without changing the saved preference.
  final HadithLibrary? hadith = await loadHadithLibrary();
  final hadithPool =
      hadith?.poolFor(settings.translationLang) ?? <ContentRef>[];
  final wallpaperEntries = await WallpaperLibraryStore(prefs).load();
  // Apply the user's saved selection before planning. An empty selection keeps
  // the backwards-compatible "all" behaviour; __none__ explicitly excludes
  // every personal-photo folder.
  final selectedFolders = settings.selectedPhotoCategories.toSet();
  final includeAllFolders = selectedFolders.isEmpty;
  final excludeAllFolders = selectedFolders.contains('__none__');
  final photoEntries = {
    for (final entry in wallpaperEntries)
      if (entry.enabled &&
          (includeAllFolders ||
              (!excludeAllFolders &&
                  selectedFolders.contains(entry.collection))))
        entry.id: entry,
  };
  final builtinCatalog = await BuiltinWallpaperCatalog.load();
  final selectedBuiltinIds = settings.selectedBuiltinWallpaperIds.toSet();
  final validBuiltinIds = builtinCatalog.images
      .map((image) => image.id)
      .toSet();
  final builtInCandidates = selectedBuiltinIds
      .where(validBuiltinIds.contains)
      .toList(growable: false);
  final candidates = [
    for (final entry in photoEntries.values) 'photo:${entry.id}',
    ...builtInCandidates,
  ];
  if (candidates.isEmpty) {
    return const AutoRunResult(
      false,
      'Select at least one built-in photograph or an enabled Gallery photo in Wallpaper Studio before starting automatic changes.',
    );
  }

  final plan = planAutoGenerations(
    now: now,
    settings: planningSettings,
    prayer: prayer,
    ayahPool: _ayahPool(),
    hadithPool: hadithPool,
    backgroundCandidates: candidates,
    prayerScenes: prayerScenes,
    days: autoHorizonDays,
  );
  if (plan.generations.isEmpty) {
    return AutoRunResult(
      false,
      plan.note ?? 'There is nothing to schedule for these settings.',
    );
  }

  final prayerFingerprint = [
    prayer.method.name,
    prayer.hanafi,
    prayer.latitude,
    prayer.longitude,
  ];
  final timezoneFingerprint = wallpaperTimeZoneKey(
    now.timeZoneName,
    now.timeZoneOffset.inMinutes,
  );
  final hadithFingerprint = sha256
      .convert(utf8.encode(hadithPool.map((item) => item.key).join('|')))
      .toString();
  // This fingerprint describes rendered pixels and content, not the set of
  // available photos. Adding/removing a gallery item can then reuse unaffected
  // generations instead of re-rendering the entire three-day schedule.
  final renderFingerprint = sha256
      .convert(
        utf8.encode(
          jsonEncode({
            's': settings.toJson(),
            'p': prayerFingerprint,
            'timezone': timezoneFingerprint,
            'ps': prayerScenes,
            'w': width,
            'h': height,
            'occasionPolicy': wallpaperOccasionPolicyVersion,
            'hadithPool': hadithFingerprint,
          }),
        ),
      )
      .toString();
  final fingerprint = sha256
      .convert(
        utf8.encode(
          jsonEncode({
            'render': renderFingerprint,
            'personalWallpapers': photoEntries.values
                .map((e) => [e.id, e.size, e.createdAt])
                .toList(),
            'bc': candidates.length,
          }),
        ),
      )
      .toString();

  final root = await resolveGenerationRoot(prefs);
  await root.create(recursive: true);
  final lock = await _takeEngineLock(root);
  if (lock == null) {
    _log('lock held by another run, skipping');
    return AutoRunResult(
      !advance,
      advance
          ? 'An update is already running. Wait a moment, then try again.'
          : 'Another schedule refresh is already running.',
    );
  }
  try {
    return await _publishPlan(
      container: container,
      root: root,
      plan: plan,
      settings: settings,
      prayer: prayer,
      hadith: hadith,
      photoEntries: photoEntries,
      width: width,
      height: height,
      fingerprint: fingerprint,
      renderFingerprint: renderFingerprint,
      now: now,
      force: force,
      advance: advance,
      hadithPool: hadithPool,
      ayahPool: _ayahPool(),
      candidates: candidates,
      prayerScenes: prayerScenes,
      builtinCatalog: builtinCatalog,
    );
  } finally {
    try {
      _releaseEngineLock(lock);
    } catch (_) {
      // Already gone.
    }
  }
}

typedef _EngineLock = ({File file, String token, Timer heartbeat});

Future<_EngineLock?> _takeEngineLock(Directory root) async {
  final f = File('${root.path}/auto.lock');
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      f.createSync(exclusive: true);
      final token = List.generate(
        16,
        (_) => Random.secure().nextInt(16).toRadixString(16),
      ).join();
      f.writeAsStringSync(token, flush: true);
      final heartbeat = Timer.periodic(const Duration(minutes: 1), (_) {
        try {
          if (f.existsSync() && f.readAsStringSync() == token) {
            f.setLastModifiedSync(DateTime.now());
          }
        } catch (_) {
          // Ownership is checked again before release.
        }
      });
      return (file: f, token: token, heartbeat: heartbeat);
    } on FileSystemException {
      try {
        final age = DateTime.now().difference(f.lastModifiedSync());
        if (age > const Duration(minutes: 10)) {
          // Rename atomically so concurrent waiters cannot both take over.
          final stale = File('${root.path}/auto.lock.stale-${Random.secure().nextInt(1 << 32)}');
          try {
            f.renameSync(stale.path);
            stale.deleteSync();
          } catch (_) {
            // Another waiter may already have taken it over.
          }
          continue;
        }
      } catch (_) {
        // Could not inspect the lock: treat it as held.
      }
      return null;
    }
  }
  return null;
}

void _releaseEngineLock(_EngineLock lock) {
  lock.heartbeat.cancel();
  try {
    if (lock.file.existsSync() &&
        lock.file.readAsStringSync() == lock.token) {
      lock.file.deleteSync();
    }
  } catch (_) {
    // The lock was already removed or replaced by another run.
  }
}

Future<AutoRunResult> _publishPlan({
  required ProviderContainer container,
  required Directory root,
  required AutoPlan plan,
  required WallpaperSettings settings,
  required PrayerSettings prayer,
  required HadithLibrary? hadith,
  required Map<String, WallpaperImageEntry> photoEntries,
  required int width,
  required int height,
  required String fingerprint,
  required String renderFingerprint,
  required DateTime now,
  required bool force,
  required bool advance,
  required List<ContentRef> hadithPool,
  required List<ContentRef> ayahPool,
  required List<String> candidates,
  required bool prayerScenes,
  required BuiltinWallpaperCatalog builtinCatalog,
}) async {
  final schedFile = File('${root.path}/schedule.json');
  Map<String, dynamic>? old;
  try {
    final d = jsonDecode(schedFile.readAsStringSync());
    if (d is Map<String, dynamic> && d['v'] == 1) {
      old = d;
    }
  } catch (_) {
    // No usable schedule yet.
  }
  final o = old;
  final reusable = (o != null && o['fp'] == fingerprint) ? o : null;
  final canReuseGenerations = o != null && o['renderFp'] == renderFingerprint;

  // Update Now is deliberately a single-generation operation. Rebuilding
  // every upcoming slot here can render dozens of full-resolution images and
  // make the app feel frozen. Keep a valid existing schedule, publish just
  // the fresh generation, then verify that Android's active pointer changed.
  if (advance) {
    final gens = plan.generations;
    if (gens.isEmpty) {
      return const AutoRunResult(
        false,
        'No eligible Quran or Hadith content is available for this update.',
      );
    }
    var currentIndex = 0;
    for (var i = 0; i < gens.length; i++) {
      if (!gens[i].start.isAfter(now)) currentIndex = i;
    }
    final store = WallpaperGenerationStore(root);
    final scenes = <String, _PreparedWallpaperBackground>{};
    final adv = await _advanceNow(
      container: container,
      store: store,
      scenes: scenes,
      builtinCatalog: builtinCatalog,
      old: o,
      plan: plan,
      fallback: gens[currentIndex],
      settings: settings,
      prayer: prayer,
      hadith: hadith,
      photoEntries: photoEntries,
      hadithPool: hadithPool,
      ayahPool: ayahPool,
      candidates: candidates,
      prayerScenes: prayerScenes,
      width: width,
      height: height,
      now: now,
      allowPreparedReuse: reusable != null,
    );
    if (adv.failure != null || adv.id == null || adv.slot == null) {
      return AutoRunResult(
        false,
        adv.failure ?? 'The new wallpaper could not be prepared.',
      );
    }

    final sameSchedule = o != null && o['fp'] == fingerprint;
    final keptSlots = <Map<String, Object?>>[];
    if (sameSchedule && o['slots'] is List) {
      for (final entry in o['slots'] as List) {
        if (entry is Map<String, dynamic> &&
            entry['m'] != true &&
            entry['id'] is String &&
            entry['id'] != adv.id &&
            entry['s'] is int) {
          keptSlots.add(Map<String, Object?>.from(entry));
        }
      }
    }
    keptSlots.add(adv.slot!);
    final nowMs = now.millisecondsSinceEpoch;
    final tmp = File('${root.path}/schedule.json.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'v': 1,
        'fp': fingerprint,
        'renderFp': renderFingerprint,
        'createdAt': nowMs,
        // If settings changed, force the next normal refresh to rebuild the
        // future schedule instead of treating this one-off slot as complete.
        'coversUntil': sameSchedule
            ? (o['coversUntil'] is int ? o['coversUntil'] : nowMs)
            : nowMs,
        'slots': keptSlots,
      }),
      flush: true,
    );
    await tmp.rename(schedFile.path);

    final pointer = await store.readPointer();
    final activated = pointer?['active'] == adv.id;
    _log(
      'advance: generation=${adv.id} created=${adv.created} activated=$activated '
      'content=${adv.content}',
    );
    if (!activated) {
      return const AutoRunResult(
        false,
        'The new wallpaper was prepared but could not be activated. '
        'The previous one is still showing.',
        created: true,
      );
    }
    final key = adv.content ?? '';
    final label = key.startsWith('ayah:')
        ? 'Ayah ${key.substring(5)}'
        : 'a hadith';
    return AutoRunResult(
      true,
      'New wallpaper ready: $label is now active.',
      created: adv.created,
      activated: true,
    );
  }

  if (!force && reusable != null) {
    final until = reusable['coversUntil'];
    if (until is int &&
        DateTime.fromMillisecondsSinceEpoch(until).difference(now) >=
            _refreshWhenBelow) {
      return const AutoRunResult(true, 'Already up to date.');
    }
  }
  final oldSlots = <int, Map<String, dynamic>>{};
  final rawSlots = canReuseGenerations ? o['slots'] : null;
  if (rawSlots is List) {
    for (final e in rawSlots) {
      if (e is Map<String, dynamic>) {
        final s = e['s'];
        if (s is int) {
          if (e['m'] != true) {
            oldSlots[s] = e;
          }
        }
      }
    }
  }

  final gens = plan.generations;
  var currentIndex = 0;
  for (var i = 0; i < gens.length; i++) {
    if (!gens[i].start.isAfter(now)) {
      currentIndex = i;
    }
  }
  // The wallpaper showing now is prepared last, so the pointer ends on it.
  final order = <int>[
    for (var i = 0; i < gens.length; i++)
      if (i != currentIndex) i,
    currentIndex,
  ];

  final store = WallpaperGenerationStore(root);
  final scenes = <String, _PreparedWallpaperBackground>{};
  final ids = <int, String>{};
  var built = 0;
  var failed = 0;
  for (final i in order) {
    final g = gens[i];
    final prev = oldSlots[g.start.millisecondsSinceEpoch];
    final prevId = prev?['id'];
    if (prev != null &&
        prevId is String &&
        prev['c'] == g.content.key &&
        prev['b'] == g.background &&
        File('${root.path}/$prevId/manifest.json').existsSync()) {
      ids[i] = prevId;
      continue;
    }
    _log('building generation $i');
    final id =
        await _buildGeneration(
          container: container,
          store: store,
          scenes: scenes,
          builtinCatalog: builtinCatalog,
          settings: settings,
          prayer: prayer,
          hadith: hadith,
          photoEntries: photoEntries,
          g: g,
          width: width,
          height: height,
        ).timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            _log('generation $i timed out');
            return null;
          },
        );
    _log('generation $i of ${gens.length} -> ${id ?? "null"}');
    if (id == null) {
      failed++;
    } else {
      ids[i] = id;
      built++;
    }
  }
  if (ids.isEmpty) {
    return const AutoRunResult(
      false,
      'Nothing could be prepared. The wallpaper was not changed.',
    );
  }
  // Never publish a partial prayer schedule. If even one planned generation
  // could not be prepared, omitting its slot would make Android keep showing
  // the previous Ayat until the following successful slot. Preserve the
  // existing schedule and retry the complete plan on the next refresh instead.
  if (failed > 0 || ids.length != gens.length) {
    _log('schedule not published: prepared ${ids.length}/${gens.length} generations');
    return AutoRunResult(
      false,
      'Some scheduled wallpapers could not be prepared. The existing schedule '
      'was kept and will be retried.',
    );
  }

  final slotsJson = <Map<String, Object?>>[
    for (var i = 0; i < gens.length; i++)
      if (ids.containsKey(i))
        {
          's': gens[i].start.millisecondsSinceEpoch,
          'id': ids[i],
          'c': gens[i].content.key,
          'b': gens[i].background,
        },
  ];

  // Keep an earlier manual slot until a planned slot supersedes it.
  final rs = reusable?['slots'];
  if (rs is List) {
    for (final e in rs) {
      if (e is Map<String, dynamic> && e['m'] == true) {
        final ms = e['s'];
        final mid = e['id'];
        if (ms is int &&
            mid is String &&
            ms <= now.millisecondsSinceEpoch &&
            File('${root.path}/$mid/manifest.json').existsSync() &&
            !gens.any(
              (g) =>
                  g.start.millisecondsSinceEpoch > ms && !g.start.isAfter(now),
            )) {
          slotsJson.add(Map<String, Object?>.from(e));
        }
      }
    }
  }
  final tmp = File('${root.path}/schedule.json.tmp');
  await tmp.writeAsString(
    jsonEncode({
      'v': 1,
      'fp': fingerprint,
      'renderFp': renderFingerprint,
      'createdAt': now.millisecondsSinceEpoch,
      'coversUntil': plan.coversUntil.millisecondsSinceEpoch,
      'slots': slotsJson,
    }),
    flush: true,
  );
  await tmp.rename(schedFile.path);

  final scheduledGenerationIds = <String>{
    for (final slot in slotsJson)
      if (slot['id'] is String) slot['id'] as String,
  };
  await _cleanup(root, store, scheduledGenerationIds);

  final kept = ids.length - built;
  final skipped = failed > 0 ? ' $failed skipped.' : '';
  final extra = plan.note == null ? '' : ' ${plan.note}';
  return AutoRunResult(
    true,
    'Ready: ${ids.length} wallpaper changes planned '
    '($built new, $kept kept).$skipped$extra',
  );
}

class _Advance {
  const _Advance({
    this.slot,
    this.id,
    this.content,
    this.failure,
    this.created = true,
  });

  final Map<String, Object?>? slot;
  final String? id;
  final String? content;
  final String? failure;
  final bool created;
}

/// Activates a prepared generation when possible; otherwise builds a fresh
/// generation for now. Never changes the future planned slots.
Future<_Advance> _advanceNow({
  required ProviderContainer container,
  required WallpaperGenerationStore store,
  required Map<String, _PreparedWallpaperBackground> scenes,
  required BuiltinWallpaperCatalog builtinCatalog,
  required Map<String, dynamic>? old,
  required AutoPlan plan,
  required AutoGeneration fallback,
  required WallpaperSettings settings,
  required PrayerSettings prayer,
  required HadithLibrary? hadith,
  required Map<String, WallpaperImageEntry> photoEntries,
  required List<ContentRef> hadithPool,
  required List<ContentRef> ayahPool,
  required List<String> candidates,
  required bool prayerScenes,
  required int width,
  required int height,
  required DateTime now,
  required bool allowPreparedReuse,
}) async {
  final nowMs = now.millisecondsSinceEpoch;
  var curKey = fallback.content.key;
  var curBg = fallback.background;
  final raw = old?['slots'];
  if (raw is List) {
    int? bestStart;
    for (final e in raw) {
      if (e is Map<String, dynamic>) {
        final s = e['s'];
        final c = e['c'];
        final b = e['b'];
        if (s is int &&
            c is String &&
            b is String &&
            s <= nowMs &&
            (bestStart == null || s >= bestStart)) {
          bestStart = s;
          curKey = c;
          curBg = b;
        }
      }
    }
  }
  _log('advance: current=$curKey bg=$curBg');

  // Reuse the next already-planned slot for a manual "Update now".
  // The planner has already applied the Hijri occasion override, the
  // Quran/Hadith one-source rule, prayer-time date boundary, and stable slot
  // counter. Rebuilding from settings.contentMode here would silently bypass
  // those rules during Ramadan and other occasions.
  AutoGeneration? nextPlanned;
  if (settings.rotation != RotationInterval.manual) {
    for (final generation in plan.generations) {
      if (generation.start.isAfter(now) &&
          (generation.content.key != curKey ||
              generation.background != curBg)) {
        nextPlanned = generation;
        break;
      }
    }
  }
  nextPlanned ??= fallback;

  // A valid generation for the exact next planned slot is already rendered.
  // Reuse it only when the render fingerprint matches and its date boundary
  // is the same local day; otherwise build a fresh generation below.
  final preparedBackgroundIsNext = canReuseSequentialBackground(
    mode: settings.backgroundMode,
    backgrounds: candidates,
    current: curBg,
    prepared: nextPlanned.background,
  );
  if (allowPreparedReuse &&
      preparedBackgroundIsNext &&
      settings.rotation != RotationInterval.manual &&
      nextPlanned.start.year == now.year &&
      nextPlanned.start.month == now.month &&
      nextPlanned.start.day == now.day &&
      raw is List) {
    for (final entry in raw.whereType<Map<String, dynamic>>()) {
      final start = entry['s'];
      final id = entry['id'];
      if (start == nextPlanned.start.millisecondsSinceEpoch &&
          id is String &&
          entry['c'] == nextPlanned.content.key &&
          entry['b'] == nextPlanned.background) {
        final activated = await store.activateExisting(id);
        if (activated) {
          _log('advance: reused prepared generation=$id');
          return _Advance(
            slot: {
              's': nowMs,
              'id': id,
              'c': nextPlanned.content.key,
              'b': nextPlanned.background,
              'm': true,
            },
            id: id,
            content: nextPlanned.content.key,
            created: false,
          );
        }
        _log('advance: prepared generation $id failed validation; rebuilding');
        break;
      }
    }
  }

  // Manual "Update now" must create a genuinely fresh item, not repeatedly
  // jump between the same two or three precomputed schedule entries. Keep the
  // Quran/Hadith kind selected by the next occasion-aware slot, but choose a
  // new item from that complete eligible pool and avoid recent schedule items.
  final pool = contentPoolForWallpaperSlot(
    slot: settings.rotation == RotationInterval.manual
        ? now
        : nextPlanned.start,
    prayer: prayer,
    hijriOffset: settings.hijriOffset,
    kind: nextPlanned.content.kind,
    ayahPool: ayahPool,
    hadithPool: hadithPool,
  );
  final recentKeys = <String>{curKey};
  if (raw is List) {
    final recentSlots = raw.whereType<Map<String, dynamic>>().toList()
      ..sort(
        (a, b) => ((b['s'] as int?) ?? 0).compareTo((a['s'] as int?) ?? 0),
      );
    for (final slot in recentSlots.take(200)) {
      final key = slot['c'];
      if (key is String) recentKeys.add(key);
    }
  }
  final chosen = chooseContentAvoidingRecent(
    pool: pool,
    avoid: recentKeys,
    random: Random(now.microsecondsSinceEpoch),
  );
  if (chosen == null) {
    return const _Advance(
      failure: 'No eligible Quran or Hadith content is available.',
    );
  }

  final fixedId = candidates.isNotEmpty
      ? candidates.first
      : nextPlanned.background;
  final String bg;
  if (settings.backgroundMode == BackgroundMode.sequential) {
    bg = nextSequentialBackground(candidates, curBg);
  } else if (nextPlanned.background != curBg) {
    bg = nextPlanned.background;
  } else if (settings.backgroundMode == BackgroundMode.fixed) {
    bg = fixedId;
  } else {
    final others = candidates.where((b) => b != curBg).toList();
    bg = others.isEmpty ? curBg : others[Random(nowMs).nextInt(others.length)];
  }
  if (chosen.key == curKey && bg == curBg) {
    return const _Advance(
      failure:
          'No other eligible content is available for these settings, so '
          'the wallpaper was not changed.',
    );
  }
  _log('advance: selected=${chosen.key} bg=$bg');

  final id = await _buildGeneration(
    container: container,
    store: store,
    scenes: scenes,
    builtinCatalog: builtinCatalog,
    settings: settings,
    prayer: prayer,
    hadith: hadith,
    photoEntries: photoEntries,
    g: AutoGeneration(start: now, content: chosen, background: bg),
    width: width,
    height: height,
  ).timeout(const Duration(seconds: 60), onTimeout: () => null);
  if (id == null) {
    return const _Advance(
      failure:
          'Could not prepare a new wallpaper. The current one was not '
          'changed.',
    );
  }
  return _Advance(
    slot: {'s': nowMs, 'id': id, 'c': chosen.key, 'b': bg, 'm': true},
    id: id,
    content: chosen.key,
  );
}

Future<String?> _buildGeneration({
  required ProviderContainer container,
  required WallpaperGenerationStore store,
  required Map<String, _PreparedWallpaperBackground> scenes,
  required BuiltinWallpaperCatalog builtinCatalog,
  required WallpaperSettings settings,
  required PrayerSettings prayer,
  required HadithLibrary? hadith,
  required Map<String, WallpaperImageEntry> photoEntries,
  required AutoGeneration g,
  required int width,
  required int height,
}) async {
  try {
    // Reuse recently prepared backgrounds within this run. Rotation plans
    // often use the same photograph for adjacent content slots; rendering and
    // contrast-sampling it again wastes substantial CPU and temporary memory.
    final cacheKey =
        '${g.background}|${width}x${height}|${settings.overlayOpacity}';
    final cached = scenes.remove(cacheKey);
    Uint8List background;
    Color adaptiveColor;
    if (cached != null) {
      background = cached.bytes;
      adaptiveColor = cached.textColor;
      // Reinsert to make this a tiny least-recently-used cache.
      scenes[cacheKey] = cached;
    } else {
      late final Uint8List sourceBytes;
      if (g.background.startsWith('photo:')) {
        final id = g.background.substring('photo:'.length);
        final entry = photoEntries[id];
        if (entry == null) return null;
        final imageFile = File(entry.path);
        if (!await imageFile.exists()) return null;
        sourceBytes = await imageFile.readAsBytes();
      } else if (g.background.startsWith('builtin:')) {
        final entry = builtinCatalog.images
            .where((item) => item.id == g.background)
            .firstOrNull;
        if (entry == null) return null;
        final data = await rootBundle.load(entry.asset);
        sourceBytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
      } else {
        // Never silently fall back to a legacy gradient or scenery background.
        return null;
      }

      final rendered = await renderWallpaperImageWithTextColor(
        sourceBytes,
        width: width,
        height: height,
        blackOverlayOpacity: settings.overlayOpacity,
      );
      background = rendered.png;
      adaptiveColor = rendered.textColor;
      if (scenes.length >= 2) {
        scenes.remove(scenes.keys.first);
      }
      scenes[cacheKey] = _PreparedWallpaperBackground(
        background,
        adaptiveColor,
      );
    }

    final effectiveTextColor = settings.textColorMode == WallpaperTextColorMode.custom
        ? Color(settings.textColor)
        : adaptiveColor;
    final slotSettings = settings.copyWith(
      backgroundId: g.background,
      textColor: effectiveTextColor.toARGB32(),
    );
    final color = effectiveTextColor;
    final slotDay = DateTime(g.start.year, g.start.month, g.start.day);
    final Map<String, Object?> snapshot;
    Uint8List? layer;

    if (g.content.kind == ContentKind.ayah) {
      final parts = g.content.id.split(':');
      final surah = parts.length == 2 ? int.tryParse(parts[0]) : null;
      final number = parts.length == 2 ? int.tryParse(parts[1]) : null;
      if (surah == null || number == null) return null;

      final ayahs = await container.read(surahAyahsProvider(surah).future);
      final bismillah = await container.read(bismillahProvider.future);
      Ayah? found;
      for (final a in ayahs) {
        if (a.number == number) {
          found = a;
          break;
        }
      }
      if (found == null) return null;

      final bundle = await loadAyahBundle(
        container: container,
        settings: slotSettings,
        surah: found.surah,
        ayah: found.number,
        arabic: wallpaperAyahText(
          surah: found.surah,
          ayah: found.number,
          stored: found.text,
          bismillah: bismillah,
        ),
      );
      final content = bundle.content;
      if (!content.isValid) return null;

      snapshot = buildWallpaperSnapshot(
        settings: slotSettings,
        prayer: prayer,
        now: slotDay,
        ayah: content,
      );
      if (slotSettings.showAyah) {
        layer = await renderAyahLayer(
          bundle: bundle,
          settings: slotSettings,
          width: width,
          height: height,
          backgroundPng: background,
          backgroundOverlayOpacity: settings.overlayOpacity,
        );
      }
    } else {
      final lib = hadith;
      if (lib == null) return null;
      final content = hadithContentFromLibrary(
        library: lib,
        id: g.content.id,
        lang: slotSettings.translationLang,
        showArabic: slotSettings.showArabic,
        showTranslation: slotSettings.showTranslation,
        arabicFallback: lib.arabicOnlyFor(slotSettings.translationLang),
      );
      if (content == null) return null;

      final base = buildWallpaperSnapshot(
        settings: slotSettings,
        prayer: prayer,
        now: slotDay,
      );
      snapshot = withHadithContent(base, content);
      layer = await renderHadithLayerPng(
        width: width,
        height: height,
        arabic: content['arabic'] as String?,
        translation: content['translation'] as String?,
        urdu: content['translationLang'] == 'urdu',
        reference: content['reference']! as String,
        referenceStyle: slotSettings.typography.reference,
        grade: content['grade']! as String,
        attribution: content['attribution']! as String,
        color: color,
        shadow: slotSettings.shadow,
        shadowStrength: slotSettings.shadowStrength,
        backgroundPng: background,
        backgroundOverlayOpacity: settings.overlayOpacity,
        adaptTextColor: settings.textColorMode != WallpaperTextColorMode.custom,
      );
    }

    return await store.publish(
      snapshotJson: jsonEncode(snapshot),
      layer: layer,
      background: background,
    );
  } catch (e, st) {
    _log('generation failed: $e\\n$st');
    return null;
  }
}

/// Removes generations that are no longer planned, but never the active or
/// previous one, and never anything younger than 30 minutes.
Future<void> _cleanup(
  Directory root,
  WallpaperGenerationStore store,
  Set<String> keep,
) async {
  // The schedule has already been atomically persisted by the caller.
  // Keep every generation it references; the store additionally protects its
  // active/previous fallback and applies a 30-minute reader grace period.
  try {
    final removed = await store.pruneUnreferenced(
      keepIds: keep,
      grace: const Duration(minutes: 30),
    );
    if (removed > 0) {
      _log('cleanup: removed $removed obsolete wallpaper generations/temp dirs');
    }
  } catch (error, stack) {
    _log('cleanup skipped: $error\\n$stack');
  }
}
