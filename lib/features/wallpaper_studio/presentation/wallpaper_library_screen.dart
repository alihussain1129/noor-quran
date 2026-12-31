import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_backgrounds.dart';
import '../data/wallpaper_content.dart';
import '../data/wallpaper_renderer.dart';
import '../data/wallpaper_library.dart';
import '../data/wallpaper_online_source.dart';
import 'scenery_painter.dart';

/// Main Wallpaper tab: automatic rotation library and personal image collection.
class WallpaperLibraryScreen extends ConsumerStatefulWidget {
  const WallpaperLibraryScreen({super.key});
  @override
  ConsumerState<WallpaperLibraryScreen> createState() => _WallpaperLibraryScreenState();
}

class _WallpaperLibraryScreenState extends ConsumerState<WallpaperLibraryScreen> {
  bool _busy = false;
  String _selectedCategory = 'All';
  String _selectedPhotoCollection = 'All';
  List<WallpaperImageEntry> _items = const [];

  @override
  void initState() { super.initState(); _reload(); }

  bool _matchesCategory(SceneryKind kind, String category) {
    if (category == 'All') return true;
    return switch (category) {
      'Mosques' => const {
        SceneryKind.mosque, SceneryKind.mosqueArchInterior,
        SceneryKind.goldenCourtyard, SceneryKind.sunsetMosque,
        SceneryKind.moonlitWaterfront, SceneryKind.minaretGarden,
        SceneryKind.pearlMosque, SceneryKind.kaabaNight,
        SceneryKind.nabawiGreenDome, SceneryKind.grandCourtyard,
        SceneryKind.sacredArchway,
      }.contains(kind),
      'Makkah & Madinah' => const {
        SceneryKind.kaabaNight, SceneryKind.nabawiGreenDome,
        SceneryKind.nabawiCanopies,
      }.contains(kind),
      'Quran & Lanterns' => const {
        SceneryKind.quranLantern, SceneryKind.ramadanLantern,
        SceneryKind.ramadanCourtyard,
      }.contains(kind),
      'Islamic Architecture' => const {
        SceneryKind.geometricSanctuary, SceneryKind.geometricTileArch,
        SceneryKind.floralMosque, SceneryKind.mosqueArchInterior,
        SceneryKind.windowAtSunset, SceneryKind.grandCourtyard,
        SceneryKind.sacredArchway,
      }.contains(kind),
      'Ramadan' => const {
        SceneryKind.ramadanLantern, SceneryKind.ramadanCourtyard,
        SceneryKind.quranLantern, SceneryKind.ramadanSkyline,
      }.contains(kind),
      'Eid & Sacred Days' => const {
        SceneryKind.kaabaNight, SceneryKind.nabawiGreenDome,
        SceneryKind.nabawiCanopies, SceneryKind.goldenCourtyard,
        SceneryKind.pearlMosque, SceneryKind.sunsetMosque,
        SceneryKind.minaretGarden,
      }.contains(kind),
      'Hijri Nights' => const {
        SceneryKind.quranLantern, SceneryKind.ramadanLantern,
        SceneryKind.starryDesert, SceneryKind.moonlitWaterfront,
        SceneryKind.moonlitDunes, SceneryKind.indigoNight,
        SceneryKind.ramadanSkyline,
      }.contains(kind),
      'Grand Courtyards' => const {
        SceneryKind.grandCourtyard, SceneryKind.goldenCourtyard,
        SceneryKind.nabawiCanopies, SceneryKind.pearlMosque,
      }.contains(kind),
      'Sacred Arches' => const {
        SceneryKind.sacredArchway, SceneryKind.geometricTileArch,
        SceneryKind.geometricSanctuary, SceneryKind.mosqueArchInterior,
      }.contains(kind),
      'Nature & Sky' => const {
        SceneryKind.emeraldHills, SceneryKind.ivoryDunes,
        SceneryKind.deepTealHills, SceneryKind.desertDunes,
        SceneryKind.forestPines, SceneryKind.oceanWaves,
        SceneryKind.roseDusk, SceneryKind.slateRidge,
        SceneryKind.goldDunes, SceneryKind.emeraldPines,
        SceneryKind.indigoNight, SceneryKind.oliveDunes,
        SceneryKind.copperDunes, SceneryKind.ivoryGreenHills,
        SceneryKind.pearlWaves, SceneryKind.blushHills,
        SceneryKind.mintPines, SceneryKind.lavenderMoon,
        SceneryKind.steelWaves, SceneryKind.pineNight,
        SceneryKind.duskOrange, SceneryKind.cocoaDunes,
        SceneryKind.tealSandDunes, SceneryKind.navyGoldHills,
        SceneryKind.wineNight, SceneryKind.graphiteWaves,
        SceneryKind.jadePines, SceneryKind.sandDunes,
        SceneryKind.skyHills, SceneryKind.mossPines,
        SceneryKind.royalWaves, SceneryKind.starryDesert,
        SceneryKind.turquoiseCoast, SceneryKind.dawnValley,
        SceneryKind.oliveGrove, SceneryKind.moonlitDunes,
      }.contains(kind),
      _ => false,
    };
  }

  Future<void> _previewBackground(
    BuildContext context,
    WallpaperBackground background,
  ) async {
    try {
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day);
      final snapshot = await ref.read(wallpaperSnapshotProvider(day).future);
      final rawAyah = snapshot['ayah'];
      final ayah = rawAyah is Map
          ? Map<String, Object?>.from(rawAyah)
          : const <String, Object?>{};
      final arabic = ayah['arabic'] is String
          ? ayah['arabic']! as String
          : '';
      final reference = ayah['reference'] is String
          ? ayah['reference']! as String
          : '';
      final translation = ayah['translation'] is String
          ? ayah['translation']! as String
          : null;
      final urdu = ayah['translationLang'] == 'urdu';
      final png = await renderWallpaperPng(
        WallpaperSpec(
          width: 720,
          height: 1560,
          top: background.top,
          bottom: background.bottom,
          text: background.text,
          accent: background.accent,
          arabic: arabic,
          reference: reference,
          translation: translation,
          urdu: urdu,
          scenery: background.scenery,
        ),
      );
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => SafeArea(
          child: Container(
            height: MediaQuery.sizeOf(sheetContext).height * 0.86,
            margin: const EdgeInsets.all(12),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(sheetContext).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: SizedBox.expand(
                    child: Image.memory(png, fit: BoxFit.contain),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          background.scenery?.label ?? 'Noor wallpaper',
                          style: Theme.of(sheetContext)
                              .textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reference.isEmpty
                              ? 'Rendered with your saved wallpaper settings'
                              : 'Live renderer preview · Ayah $reference',
                          style: Theme.of(sheetContext).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close preview',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create wallpaper preview: $error')),
        );
      }
    }
  }

  Future<void> _reload() async {
    final items = await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).load();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 2160, maxHeight: 3840, imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      final previewAccepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Preview wallpaper crop'),
          content: SizedBox(
            width: 240,
            child: AspectRatio(
              aspectRatio: 9 / 13,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(File(picked.path), fit: BoxFit.cover),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Choose another')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use wallpaper')),
          ],
        ),
      );
      if (previewAccepted != true || !mounted) return;
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final controller = TextEditingController(text: picked.name.replaceFirst(RegExp(r'\.[^.]+$'), ''));
          return AlertDialog(
            title: const Text('Add wallpaper'),
            content: TextField(controller: controller, autofocus: true,
              decoration: const InputDecoration(labelText: 'Wallpaper name')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Add')),
            ],
          );
        },
      );
      if (name == null || !mounted) return;
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).importImage(File(picked.path), displayName: name);
      await _reload();
      // Make the newly imported image eligible for the next scheduled slot
      // immediately; do not wait for the next periodic background worker.
      await _refreshSchedule();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wallpaper added to your automatic collection.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add wallpaper: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _previewOnlineImage(WallpaperOnlineImage image) async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final snapshot = await ref.read(wallpaperSnapshotProvider(day).future);
    final rawAyah = snapshot['ayah'];
    final ayah = rawAyah is Map
        ? Map<String, Object?>.from(rawAyah)
        : const <String, Object?>{};
    final arabic = ayah['arabic'] is String ? ayah['arabic']! as String : '';
    final translation = ayah['translation'] is String
        ? ayah['translation']! as String
        : '';
    final reference = ayah['reference'] is String
        ? ayah['reference']! as String
        : '';
    final settings = snapshot['settings'] is Map
        ? Map<String, Object?>.from(snapshot['settings']! as Map)
        : const <String, Object?>{};
    final showArabic = settings['showArabic'] != false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          image.thumbnailUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: Color(0xFF172B29),
                            child: Icon(Icons.broken_image_outlined,
                              color: Colors.white, size: 56),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x18000000),
                                Color(0x30000000),
                                Color(0xD9000000),
                              ],
                              stops: [0, 0.48, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 28,
                          right: 28,
                          bottom: 150,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 54,
                                height: 1,
                                color: const Color(0xFFE7C77B),
                              ),
                              if (showArabic && arabic.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                Text(
                                  arabic,
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    height: 1.9,
                                    shadows: [Shadow(color: Colors.black, blurRadius: 14)],
                                  ),
                                ),
                              ],
                              if (translation.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(
                                  translation,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    height: 1.5,
                                    shadows: [Shadow(color: Colors.black, blurRadius: 8)],
                                  ),
                                ),
                              ],
                              if (reference.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'QURAN · $reference',
                                  style: const TextStyle(
                                    color: Color(0xFFFFE3A6),
                                    fontSize: 11,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w700,
                                    shadows: [Shadow(color: Colors.black, blurRadius: 8)],
                                  ),
                                ),
                              ],
                              if (reference.isEmpty) ...[
                                const SizedBox(height: 16),
                                const Text(
                                  'Your saved content selection will be applied when this photo is used.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    shadows: [Shadow(color: Colors.black, blurRadius: 8)],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  tooltip: 'Close image preview',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(image.displayName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('${image.width} × ${image.height} · ${image.license}',
                          style: const TextStyle(color: Colors.white70)),
                        Text('Credit: ${image.artist}',
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openWallpaperSource(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'commons.wikimedia.org') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This source link is not trusted.')),
        );
      }
      return;
    }
    try {
      await const MethodChannel('com.noor.noor/wallpaper_browser')
          .invokeMethod<bool>('openUrl', {'url': uri.toString()});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open the browser: $error')),
        );
      }
    }
  }

  Future<void> _fetchFromInternet() async {
    if (_busy) return;
    final queryController = TextEditingController(text: 'Makkah Kaaba golden hour mosque architecture');
    final source = WallpaperOnlineSource();
    var results = <WallpaperOnlineImage>[];
    final selectedUrls = <String>{};
    var searching = false;
    String? downloadingId;
    String? progressLabel;
    String? error;
    var sheetOpen = true;

    Future<void> downloadStarterSet(StateSetter update) async {
      if (searching || downloadingId != null) return;
      const starterQueries = [
        'Makkah Kaaba mosque photography',
        'Masjid al Haram Kaaba courtyard photography',
        'Madinah Prophet Mosque green dome photography',
        'Prophet Mosque courtyard umbrellas photography',
        'Sheikh Zayed Grand Mosque photography',
        'Blue Mosque Istanbul interior photography',
        'Hassan II Mosque architecture photography',
        'Sultan Qaboos Grand Mosque photography',
        'Faisal Mosque Islamabad photography',
        'Badshahi Mosque Lahore photography',
        'mosque crescent moon night photography',
        'mosque waterfront reflection photography',
        'Islamic mosaic archway photography',
        'Ramadan fanous lantern photography',
        'Ramadan mosque night lights photography',
        'Ramadan crescent moon skyline photography',
        'Eid al Fitr mosque celebration photography',
        'Eid al Adha mosque courtyard photography',
        'Mount Arafat landscape photography',
        'Jabal al Noor Makkah photography',
        'Makkah city skyline photography',
        'Madinah city skyline photography',
        'Islamic geometric mosque interior photography',
        'Ottoman mosque courtyard photography',
        'Persian mosque tilework photography',
        'Moroccan mosque architecture photography',
        'Andalusian Islamic architecture photography',
        'Islamic garden courtyard photography',
        'Islamic gardens fountains photography',
        'date palm oasis landscape photography',
        'desert dunes golden hour photography',
        'mountain valley sunrise landscape photography',
        'forest lake reflection landscape photography',
        'ocean coast sunset landscape photography',
        'starry night desert landscape photography',
        'crescent moon over mountains photography',
        'moonlit sea landscape photography',
        'olive grove landscape photography',
        'rose garden morning photography',
        'waterfall green landscape photography',
      ];
      const fallbackQueries = [
        'Islamic mosque architecture high resolution photography',
        'Kaaba Makkah high resolution photo',
        'Madinah mosque high resolution photo',
        'Islamic courtyard archway high resolution photo',
        'crescent moon mosque night high resolution photo',
        'Eid mosque architecture high resolution photo',
        'Ramadan lantern high resolution photo',
        'Islamic garden landscape high resolution photo',
        'nature landscape portrait photography',
        'mosque minaret sunset portrait photography',
      ];
      update(() {
        searching = true;
        error = null;
        progressLabel = 'Searching for at least 100 reusable photographs…';
      });
      var added = 0;
      final failures = <String>[];
      final downloadedUrls = _items
          .map((item) => item.sourceUrl)
          .whereType<String>()
          .toSet();
      final alreadySaved = downloadedUrls.length;
      final remaining = alreadySaved >= 100 ? 0 : 100 - alreadySaved;
      if (remaining == 0) {
        update(() {
          searching = false;
          progressLabel = null;
          error = 'Your 100-photo collection is already saved for offline use.';
        });
        return;
      }
      final seenUrls = <String>{...downloadedUrls};
      final candidates = <WallpaperOnlineImage>[];

      final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));

      // Save each valid result as soon as it is found. The previous flow waited
      // for every search query to finish before starting its first download,
      // which made the collection builder appear stuck for a long time.
      Future<void> collect(String query, int index, int total) async {
        try {
          update(() => progressLabel =
              'Searching topic $index of $total · ${candidates.length} photos found · $added saved');
          final found = await source.search(query);
          for (final image in found) {
            if (!mounted || !sheetOpen || added >= remaining) break;
            if (!seenUrls.add(image.sourceUrl)) continue;
            candidates.add(image);
            update(() => progressLabel =
                'Found ${candidates.length} licensed photos · saving photo ${alreadySaved + added + 1} of 100');
            update(() {
              downloadingId = image.title;
              progressLabel =
                  'Downloading photo ${alreadySaved + added + 1} of 100 · ${image.displayName}';
            });
            try {
              final bytes = await source.download(image);
              if (!mounted || !sheetOpen) return;
              await store.importBytes(
                bytes,
                fileExtension: image.extension,
                displayName: image.displayName,
                sourceUrl: image.sourceUrl,
                filePageUrl: image.filePageUrl,
                license: image.license,
                licenseUrl: image.licenseUrl,
                artist: image.artist,
                collection: image.collection,
              );
              downloadedUrls.add(image.sourceUrl);
              added++;
            } catch (downloadError) {
              if (failures.length < 8) {
                failures.add('${image.displayName}: $downloadError');
              }
            } finally {
              if (mounted && sheetOpen) {
                update(() {
                  downloadingId = null;
                  progressLabel =
                      'Saved ${alreadySaved + added} of 100 · searching for more licensed photos';
                });
              }
            }
          }
        } catch (searchError) {
          if (failures.length < 8) failures.add('$query: $searchError');
        }
      }

      for (var i = 0; i < starterQueries.length && added < remaining; i++) {
        if (!mounted || !sheetOpen) return;
        await collect(starterQueries[i], i + 1, starterQueries.length);
      }
      if (added < remaining) {
        for (var i = 0; i < fallbackQueries.length && added < remaining; i++) {
          if (!mounted || !sheetOpen) return;
          await collect(
            fallbackQueries[i],
            starterQueries.length + i + 1,
            starterQueries.length + fallbackQueries.length,
          );
        }
      }

      if (!mounted || !sheetOpen) return;
      await _reload();
      await _refreshSchedule();
      update(() {
        searching = false;
        downloadingId = null;
        progressLabel = null;
        final totalSaved = alreadySaved + added;
        if (totalSaved >= 100) {
          error = 'All 100 collection wallpapers are saved for offline use.';
        } else if (added == 0) {
          error = candidates.isEmpty
              ? 'No photos passed the source, resolution and reuse-licence checks. Try the browser search or another connection. ${failures.take(2).join(' · ')}'
              : 'No new photos could be saved. Found ${candidates.length} candidates; check the connection and retry. ${failures.take(2).join(' · ')}';
        } else {
          error = 'Saved $totalSaved of 100 photos. ${100 - totalSaved} remain; found ${candidates.length} candidates. Retry to continue. ${failures.take(2).join(' · ')}';
        }
      });
      if (alreadySaved + added >= 100 && mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The 100-photo wallpaper collection is ready offline.')),
        );
      } else if (added > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Collection progress: ${alreadySaved + added} of 100 wallpapers saved. Retry to continue.')),
        );
      }
    }

    Future<void> downloadSelected(StateSetter update) async {
      if (searching || downloadingId != null || selectedUrls.isEmpty) return;
      final chosen = results.where((image) => selectedUrls.contains(image.sourceUrl)).toList();
      update(() {
        searching = true;
        error = null;
        progressLabel = 'Downloading selected wallpapers…';
      });
      var added = 0;
      var skipped = 0;
      final failures = <String>[];
      final completedUrls = <String>{};
      final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
      for (var index = 0; index < chosen.length; index++) {
        final image = chosen[index];
        if (!mounted || !sheetOpen) return;
        update(() {
          downloadingId = image.title;
          progressLabel = 'Downloading ${index + 1} of ${chosen.length} · $added saved';
        });
        try {
          final bytes = await source.download(image);
          await store.importBytes(
            bytes,
            fileExtension: image.extension,
            displayName: image.displayName,
            sourceUrl: image.sourceUrl,
            filePageUrl: image.filePageUrl,
            license: image.license,
            licenseUrl: image.licenseUrl,
            artist: image.artist,
            collection: image.collection,
          );
          completedUrls.add(image.sourceUrl);
          added++;
        } catch (downloadError) {
          skipped++;
          if (failures.length < 4) failures.add('${image.displayName}: $downloadError');
        }
      }
      if (!mounted || !sheetOpen) return;
      await _reload();
      await _refreshSchedule();
      update(() {
        searching = false;
        downloadingId = null;
        progressLabel = null;
        selectedUrls.removeAll(completedUrls);
        error = skipped > 0
            ? 'Saved $added; $skipped selected downloads failed. Failed items remain selected for retry. ${failures.take(2).join(' · ')}'
            : 'Saved $added selected wallpapers for offline use.';
      });
      if (added > 0 && skipped == 0 && mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Downloaded $added selected wallpapers for offline use.')),
        );
      } else if (added > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved $added wallpapers; $skipped failed and remain selected for retry.')),
        );
      }
    }

    Future<void> search(StateSetter update) async {
      final term = queryController.text.trim();
      if (term.length < 2) {
        update(() => error = 'Enter at least two characters.');
        return;
      }
      update(() { searching = true; error = null; selectedUrls.clear(); });
      try {
        final found = await source.search(term);
        if (!sheetOpen) return;
        update(() {
          results = found;
          searching = false;
          if (found.isEmpty) error = 'No suitably licensed, high-resolution images found. Try another search.';
        });
      } catch (_) {
        if (!sheetOpen) return;
        update(() {
          searching = false;
          error = 'Could not reach Wikimedia Commons. Check your internet connection and try again.';
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, update) => SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.88,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(sheetContext).bottom + 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(child: Text('Fetch Islamic wallpapers',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton(onPressed: searching || downloadingId != null ? null : () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close_rounded)),
                ]),
                const Text('Search Wikimedia Commons for reusable photographs. Downloaded images are saved on your phone and work offline.'),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: searching || downloadingId != null
                        ? null
                        : () => downloadStarterSet(update),
                    icon: searching || downloadingId != null
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.collections_rounded),
                    label: Text(
                      downloadingId == null
                          ? 'Build 100-photo collection'
                          : 'Downloading licensed photos…',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: selectedUrls.isEmpty || searching || downloadingId != null
                        ? null
                        : () => downloadSelected(update),
                    icon: const Icon(Icons.download_for_offline_rounded),
                    label: Text('Download selected photos (${selectedUrls.length})'),
                  ),
                ),
                if (progressLabel != null) ...[
                  const SizedBox(height: 6),
                  Text(progressLabel!, style: Theme.of(sheetContext).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    'Makkah Kaaba golden sunset',
                    'Madinah Prophet Mosque green dome',
                    'Prophet Mosque courtyard umbrellas',
                    'Sheikh Zayed Grand Mosque reflection',
                    'Blue Mosque interior architecture',
                    'Night mosque crescent moon',
                    'Mosque waterfront reflection',
                    'Islamic mosaic archway details',
                    'Lantern crescent and dates',
                    'Floral Islamic archway',
                    'Grand marble mosque courtyard',
                    'Ramadan mosque night lights',
                    'Mount Arafat sunset',
                    'Kaaba night lights',
                    'Madinah mosque evening',
                    'Geometric mosque interior',
                  ].map((term) => ActionChip(
                    label: Text(term),
                    onPressed: searching || downloadingId != null ? null : () {
                      queryController.text = term;
                      search(update);
                    },
                  )).toList(),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(
                    controller: queryController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => search(update),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Madinah mosque at night',
                      prefixIcon: Icon(Icons.search_rounded),
                      border: OutlineInputBorder(),
                    ),
                  )),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: searching ? null : () => search(update),
                    child: searching
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Search'),
                  ),
                ]),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(color: Theme.of(sheetContext).colorScheme.error)),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: searching && results.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : results.isEmpty
                      ? const Center(child: Text('Search for Kaaba, Madinah, mosque architecture, lanterns, gardens or Islamic patterns.'))
                      : ListView.separated(
                          itemCount: results.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final image = results[index];
                            final busy = downloadingId == image.title;
                            return Card(
                              clipBehavior: Clip.antiAlias,
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                SizedBox(
                                  width: 112,
                                  height: 154,
                                  child: InkWell(
                                    onTap: () => _previewOnlineImage(image),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.network(
                                          image.thumbnailUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => const ColoredBox(
                                            color: Color(0xFFE8E1D5),
                                            child: Icon(Icons.image_not_supported_outlined),
                                          ),
                                        ),
                                        const Align(
                                          alignment: Alignment.bottomRight,
                                          child: Padding(
                                            padding: EdgeInsets.all(6),
                                            child: Icon(Icons.zoom_in_rounded, color: Colors.white),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(image.displayName, maxLines: 3, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 5),
                                    Text('${image.width} × ${image.height}', style: Theme.of(context).textTheme.bodySmall),
                                    Text('License: ${image.license}', style: Theme.of(context).textTheme.bodySmall),
                                    Text('Credit: ${image.artist}', maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: downloadingId != null
                                            ? null
                                            : () => _openWallpaperSource(image.filePageUrl),
                                        icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                                        label: const Text('Open original website'),
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Checkbox(
                                              value: selectedUrls.contains(image.sourceUrl),
                                              onChanged: downloadingId != null ? null : (checked) {
                                                update(() {
                                                  if (checked == true) {
                                                    selectedUrls.add(image.sourceUrl);
                                                  } else {
                                                    selectedUrls.remove(image.sourceUrl);
                                                  }
                                                });
                                              },
                                            ),
                                            const Text('Select'),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Align(alignment: Alignment.centerRight, child: FilledButton.tonalIcon(
                                      onPressed: downloadingId != null ? null : () async {
                                        update(() { downloadingId = image.title; error = null; });
                                        try {
                                          final bytes = await source.download(image);
                                          await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).importBytes(
                                            bytes,
                                            fileExtension: image.extension,
                                            displayName: image.displayName,
                                            sourceUrl: image.sourceUrl,
                                            filePageUrl: image.filePageUrl,
                                            license: image.license,
                                            licenseUrl: image.licenseUrl,
                                            artist: image.artist,
                                            collection: image.collection,
                                          );
                                          if (!mounted) return;
                                          await _reload();
                                          await _refreshSchedule();
                                          if (!mounted || !sheetContext.mounted) return;
                                          ScaffoldMessenger.of(sheetContext).showSnackBar(
                                            const SnackBar(content: Text('Wallpaper downloaded and added to automatic rotation.')),
                                          );
                                          Navigator.pop(sheetContext);
                                        } catch (downloadError) {
                                          if (sheetContext.mounted) {
                                            update(() => error = 'Could not download ${image.displayName}: $downloadError');
                                          }
                                        } finally {
                                          if (sheetContext.mounted) update(() => downloadingId = null);
                                        }
                                      },
                                      icon: busy
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(Icons.download_rounded),
                                      label: Text(busy ? 'Downloading' : 'Download'),
                                    )),
                                  ]),
                                )),
                              ]),
                            );
                          },
                        ),
                ),
                TextButton.icon(
                  onPressed: searching || downloadingId != null
                      ? null
                      : () => _openWallpaperSource(
                          'https://commons.wikimedia.org/wiki/Special:MediaSearch?type=image&search=${Uri.encodeQueryComponent(queryController.text.trim().isEmpty ? 'Islamic mosque photography' : queryController.text.trim())}',
                        ),
                  icon: const Icon(Icons.open_in_browser_rounded),
                  label: const Text('Open search in phone browser'),
                ),
                Text('Images are sourced from Wikimedia Commons. Check each file page for full licence terms and attribution.',
                  style: Theme.of(sheetContext).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
    sheetOpen = false;
    queryController.dispose();
  }

  Future<void> _refreshSchedule() async {
    final prefs = ref.read(sharedPrefsProvider);
    if (!(prefs.getBool(kAutoEnabledKey) ?? false)) return;
    await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
  }

  Future<void> _toggle(WallpaperImageEntry item, bool enabled) async {
    await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).setEnabled(item.id, enabled);
    await _reload();
    await _refreshSchedule();
  }

  Future<void> _showAttribution(WallpaperImageEntry item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 14),
            if (item.artist != null) ...[
              const Text('Photographer / creator', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.artist!),
              const SizedBox(height: 12),
            ],
            if (item.license != null) ...[
              const Text('Licence', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.license!),
              if (item.licenseUrl != null && item.licenseUrl!.isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(item.licenseUrl!),
              ],
              const SizedBox(height: 12),
            ],
            if (item.filePageUrl != null) ...[
              const Text('Original source page', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.filePageUrl!),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: item.filePageUrl!));
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(content: Text('Source link copied.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy source link'),
                ),
              ),
            ],
            if (item.sourceUrl != null)
              Text('Downloaded image: saved offline on this device.',
                style: Theme.of(sheetContext).textTheme.bodySmall),
            if (item.license == null && item.artist == null && item.filePageUrl == null)
              const Text('This image was added from your phone gallery. No online attribution was supplied.'),
          ],
        ),
      ),
    );
  }


  Future<void> _setGroupEnabled(List<WallpaperImageEntry> entries, bool enabled) async {
    final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
    try {
      for (final entry in entries) {
        await store.setEnabled(entry.id, enabled);
      }
      await _reload();
      await _refreshSchedule();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update wallpaper selection: $error')),
        );
      }
    }
  }

  Widget _savedWallpaperSection(String title, List<WallpaperImageEntry> entries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text('$title · ${entries.length}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          if (entries.isNotEmpty) ...[
            TextButton(onPressed: () => _setGroupEnabled(entries, true), child: const Text('Select all')),
            TextButton(onPressed: () => _setGroupEnabled(entries, false), child: const Text('Clear')),
          ],
        ]),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: NoorSpacing.md),
            child: Text(
              title == 'Downloaded wallpapers'
                  ? 'No internet wallpapers downloaded yet. Browse online to save licensed photographs.'
                  : 'No gallery wallpapers yet. Import a photo from your phone.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          for (final item in entries)
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                AspectRatio(
                  aspectRatio: 9 / 13,
                  child: Image.file(File(item.path), fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined))),
                ),
                SwitchListTile(
                  value: item.enabled,
                  onChanged: (value) => _toggle(item, value),
                  title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text([
                    item.enabled ? 'Included in automatic rotation' : 'Paused — not used automatically',
                    if (item.license != null) 'License: ${item.license}',
                    if (item.artist != null) 'Credit: ${item.artist}',
                  ].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
                  secondary: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (item.filePageUrl != null || item.license != null || item.licenseUrl != null || item.artist != null)
                      IconButton(tooltip: 'View image credits', onPressed: () => _showAttribution(item), icon: const Icon(Icons.info_outline_rounded)),
                    IconButton(tooltip: 'Remove from Noor', onPressed: () => _remove(item), icon: const Icon(Icons.delete_outline_rounded)),
                  ]),
                ),
              ]),
            ),
      ],
    );
  }

  Future<void> _remove(WallpaperImageEntry item) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove wallpaper?'),
      content: const Text('This removes Noor’s saved copy only. The original photo in your phone gallery is not deleted.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
      ],
    ));
    if (yes != true) return;
    await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).remove(item.id);
    await _reload();
    await _refreshSchedule();
  }

  Widget _homeTab(BuildContext tabContext) {
    final enabled = _items.where((entry) => entry.enabled).length;
    final downloaded = _items.where((entry) => entry.sourceUrl != null).length;
    final imported = _items.length - downloaded;
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(NoorSpacing.lg),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.wallpaper_rounded, size: 30),
              const SizedBox(height: 12),
              Text('Your wallpaper studio',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Choose a classic Noor scene, browse real photographs, or build a personal offline collection.'),
              const SizedBox(height: 16),
              Row(children: [
                _statPill('66 classic', Icons.auto_awesome_outlined),
                const SizedBox(width: 8),
                _statPill('${_items.length} saved', Icons.photo_library_outlined),
              ]),
              const SizedBox(height: 8),
              Text('$enabled wallpapers selected for automatic rotation',
                style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text('$downloaded downloaded · $imported imported from your gallery',
                style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        _homeAction(
          icon: Icons.collections_bookmark_outlined,
          title: 'Classic Noor Wallpapers',
          subtitle: 'Explore the 66 original built-in scenes.',
          onTap: () => DefaultTabController.of(tabContext).animateTo(1),
        ),
        _homeAction(
          icon: Icons.photo_library_outlined,
          title: 'My Wallpapers',
          subtitle: 'Manage saved photos and choose what rotates.',
          onTap: () => DefaultTabController.of(tabContext).animateTo(3),
        ),
        _homeAction(
          icon: Icons.public_rounded,
          title: 'Discover photographs',
          subtitle: 'Browse reusable real photos and download them offline.',
          onTap: () => DefaultTabController.of(tabContext).animateTo(4),
        ),
        _homeAction(
          icon: Icons.tune_rounded,
          title: 'Live wallpaper settings',
          subtitle: 'Configure content, clock, appearance and automatic changes.',
          onTap: () => context.push('/wallpaper/auto'),
        ),
      ],
    );
  }

  Widget _statPill(String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _homeAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => Card(
    margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
    child: ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );

  Widget _classicTab() {
    final entries = wallpaperBackgrounds.asMap().entries
        .where((entry) => _selectedCategory == 'All' ||
            (entry.value.scenery != null &&
                _matchesCategory(entry.value.scenery!, _selectedCategory)))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Text('Classic Noor Wallpapers · ${wallpaperBackgrounds.length}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Your original built-in illustrated and gradient scenes. This collection is kept separate from downloaded photographs.'),
        const SizedBox(height: NoorSpacing.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            'All',
            'Mosques',
            'Makkah & Madinah',
            'Quran & Lanterns',
            'Islamic Architecture',
            'Ramadan',
            'Eid & Sacred Days',
            'Hijri Nights',
            'Grand Courtyards',
            'Sacred Arches',
            'Nature & Sky',
          ].map((category) => ChoiceChip(
            label: Text(category),
            selected: _selectedCategory == category,
            onSelected: (selected) {
              if (selected) setState(() => _selectedCategory = category);
            },
          )).toList(),
        ),
        const SizedBox(height: NoorSpacing.md),
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text('No scenes in this category yet.')),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: entries.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: NoorSpacing.sm,
              mainAxisSpacing: NoorSpacing.sm,
              childAspectRatio: 0.62,
            ),
            itemBuilder: (context, index) {
              final background = entries[index].value;
              final label = background.scenery?.label ?? 'Noor wallpaper ${entries[index].key + 1}';
              return Semantics(
                button: true,
                label: 'Preview $label',
                child: GestureDetector(
                  onTap: () => _previewBackground(context, background),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(fit: StackFit.expand, children: [
                      if (background.scenery != null)
                        CustomPaint(painter: SceneryPainter(background.scenery!))
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [background.top, background.bottom],
                            ),
                          ),
                        ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          color: Colors.black.withValues(alpha: 0.48),
                          child: Row(children: [
                            Expanded(child: Text(label, maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                            const Icon(Icons.zoom_in_rounded, color: Colors.white),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _collectionsTab(BuildContext tabContext) {
    const categories = [
      'Mosques',
      'Makkah & Madinah',
      'Quran & Lanterns',
      'Islamic Architecture',
      'Ramadan',
      'Eid & Sacred Days',
      'Hijri Nights',
      'Grand Courtyards',
      'Sacred Arches',
      'Nature & Sky',
    ];
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Text('Wallpaper Collections',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Browse the original Noor scenes by subject. Collections are virtual categories; they do not create folders in your phone gallery.'),
        const SizedBox(height: NoorSpacing.md),
        for (final category in categories)
          Card(
            margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
            child: ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(category, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${wallpaperBackgrounds.where((background) =>
                background.scenery != null && _matchesCategory(background.scenery!, category)).length} classic scenes'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                setState(() => _selectedCategory = category);
                DefaultTabController.of(tabContext).animateTo(1);
              },
            ),
          ),
      ],
    );
  }

  Widget _myWallpapersTab() {
    const photoCollections = [
      'All', 'Dates & Ramadan', 'Mosques', 'Cairo Night',
      'Makkah & Madinah', 'Historic Islamic Cities',
      'Courtyards & Architecture', 'Islamic Heritage & Geometric Details',
      'Gardens & Landscapes', 'Quran & Spiritual Aesthetics',
      'Islamic Hospitality & Still Life', 'Imported', 'Other',
    ];
    final matchesCollection = (WallpaperImageEntry item) =>
        _selectedPhotoCollection == 'All' || item.collection == _selectedPhotoCollection;
    final bundled = _items.where((item) =>
        item.id.startsWith('bundled-photo-') && matchesCollection(item)).toList();
    final downloaded = _items.where((item) =>
        item.sourceUrl != null &&
        !item.id.startsWith('bundled-photo-') &&
        matchesCollection(item)).toList();
    final imported = _items.where((item) =>
        item.sourceUrl == null && matchesCollection(item)).toList();
    return ListView(
    padding: const EdgeInsets.all(NoorSpacing.md),
    children: [
      Text('My Wallpapers', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Your downloaded and imported photographs are stored privately on this device and remain available offline.'),
      const SizedBox(height: NoorSpacing.md),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final collection in photoCollections)
          ChoiceChip(label: Text(collection), selected: _selectedPhotoCollection == collection,
            onSelected: (selected) { if (selected) setState(() => _selectedPhotoCollection = collection); }),
      ]),
      const SizedBox(height: NoorSpacing.md),
      _savedWallpaperSection('Photographs included in this APK', bundled),
      const SizedBox(height: NoorSpacing.lg),
      _savedWallpaperSection('Additional downloaded photographs', downloaded),
      const SizedBox(height: NoorSpacing.lg),
      _savedWallpaperSection('Imported from your gallery', imported),
      const SizedBox(height: NoorSpacing.md),
      OutlinedButton.icon(
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Import a photo from this device'),
      ),
    ],
  );
  }

  Widget _discoverTab() => ListView(
    padding: const EdgeInsets.all(NoorSpacing.md),
    children: [
      Text('Discover Photographs', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Browse Wikimedia Commons for real photographs with reuse-friendly licences. Preview each image and save it to your offline collection.'),
      const SizedBox(height: NoorSpacing.md),
      Container(
        padding: const EdgeInsets.all(NoorSpacing.md),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('100-photo collection', style: TextStyle(fontWeight: FontWeight.w800)),
          SizedBox(height: 5),
          Text('Explore Makkah and Madinah, mosque architecture, Cairo evenings, Ramadan lanterns and dates, Quran-inspired still life, gardens and Islamic heritage. Every bundled photo is checked for a supported reuse licence and stored for offline use.'),
        ]),
      ),
      const SizedBox(height: NoorSpacing.md),
      FilledButton.icon(
        onPressed: _busy ? null : _fetchFromInternet,
        icon: const Icon(Icons.cloud_download_outlined),
        label: const Text('Browse and build 100-photo collection'),
      ),
      const SizedBox(height: NoorSpacing.sm),
      OutlinedButton.icon(
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('Import from phone gallery'),
      ),
      const SizedBox(height: NoorSpacing.lg),
      Text('Offline photographs · ${_items.where((item) => item.sourceUrl != null).length}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: NoorSpacing.xs),
      const Text('The 100 bundled photographs are available without internet. Open My Wallpapers to browse categories, review credits and manage automatic rotation.'),
    ],
  );

  Widget _liveSettingsTab() => Center(
    child: Padding(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.tune_rounded, size: 42),
          const SizedBox(height: 12),
          Text('Live wallpaper settings',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Manage Quran and Hadith content, clock, prayer details, text appearance, wallpaper rotation and live wallpaper activation in one organized settings area.',
            textAlign: TextAlign.center),
          const SizedBox(height: NoorSpacing.lg),
          FilledButton.icon(
            onPressed: () => context.push('/wallpaper/auto'),
            icon: const Icon(Icons.settings_rounded),
            label: const Text('Open live wallpaper settings'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Wallpaper Studio', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: 'Import a wallpaper',
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add_photo_alternate_outlined),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.home_outlined), text: 'Home'),
              Tab(icon: Icon(Icons.collections_bookmark_outlined), text: 'Classic 66'),
              Tab(icon: Icon(Icons.grid_view_rounded), text: 'Collections'),
              Tab(icon: Icon(Icons.photo_library_outlined), text: 'My Wallpapers'),
              Tab(icon: Icon(Icons.public_rounded), text: 'Discover'),
              Tab(icon: Icon(Icons.tune_rounded), text: 'Live Settings'),
            ],
          ),
        ),
        body: Builder(
          builder: (tabContext) => TabBarView(
            children: [
              _homeTab(tabContext),
              _classicTab(),
              _collectionsTab(tabContext),
              _myWallpapersTab(),
              _discoverTab(),
              _liveSettingsTab(),
            ],
          ),
        ),
      ),
    );
  }
}
