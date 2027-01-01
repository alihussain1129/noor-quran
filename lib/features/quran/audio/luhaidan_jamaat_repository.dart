import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/surah_meta_data.dart';

const _cachedLuhaidanFeedKey = 'quran_audio.luhaidan_jamaat_feed.v1';
const _cachedLuhaidanAppleFeedKey = 'quran_audio.luhaidan_apple_feed.v1';

const luhaidanJamaatPodcastFeed =
    'https://anchor.fm/s/110841e10/podcast/rss';

class LuhaidanJamaatEpisode {
  const LuhaidanJamaatEpisode({
    required this.id,
    required this.title,
    required this.audioUrl,
    this.publishedAt,
    this.duration,
    this.surahNumber,
    this.startAyah,
    this.endAyah,
  });

  final String id;
  final String title;
  final Uri audioUrl;
  final DateTime? publishedAt;
  final Duration? duration;
  final int? surahNumber;
  final int? startAyah;
  final int? endAyah;

  bool get hasSurahReference => surahNumber != null;

  bool get hasQuranReference =>
      hasSurahReference && startAyah != null && endAyah != null;

  /// Stable, bounded filename tied to both the publisher episode ID and the
  /// exact enclosure URL. A publisher can retain a GUID while replacing its
  /// MP3; the replacement must never play an older downloaded recording.
  static String offlineFileNameFor(LuhaidanJamaatEpisode episode) {
    final identity = '${episode.id}\n${episode.audioUrl}';
    final digest = sha256.convert(utf8.encode(identity)).toString();
    final extension = episode.audioUrl.path.toLowerCase().endsWith('.m4a')
        ? 'm4a'
        : 'mp3';
    return 'jamaat_$digest.$extension';
  }

  LuhaidanJamaatEpisode withQuranReference({
    required int surahNumber,
    required int startAyah,
    required int endAyah,
  }) {
    return LuhaidanJamaatEpisode(
      id: id,
      title: title,
      audioUrl: audioUrl,
      publishedAt: publishedAt,
      duration: duration,
      surahNumber: surahNumber,
      startAyah: startAyah,
      endAyah: endAyah,
    );
  }
}

class LuhaidanJamaatRepository {
  LuhaidanJamaatRepository({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  List<LuhaidanJamaatEpisode>? _cachedEpisodes;

  Future<String?> _readSavedFeed() async {
    try {
      return (await SharedPreferences.getInstance())
          .getString(_cachedLuhaidanFeedKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveFeed(String body) async {
    try {
      await (await SharedPreferences.getInstance())
          .setString(_cachedLuhaidanFeedKey, body);
    } catch (_) {
      // A storage failure must not prevent this successful online response
      // from being used for the current session.
    }
  }

  Future<List<LuhaidanJamaatEpisode>> _episodesFromSavedFeed() async {
    final body = await _readSavedFeed();
    if (body != null && body.trim().isNotEmpty) {
      try {
        final episodes = parsePodcastFeed(body);
        if (episodes.isNotEmpty) return episodes;
      } catch (_) {
        // Try the independently cached Apple directory response below.
      }
    }
    try {
      final appleBody = (await SharedPreferences.getInstance())
          .getString(_cachedLuhaidanAppleFeedKey);
      if (appleBody == null || appleBody.trim().isEmpty) return const [];
      return parseAppleLookup(jsonDecode(appleBody));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveAppleFeed(String body) async {
    try {
      await (await SharedPreferences.getInstance())
          .setString(_cachedLuhaidanAppleFeedKey, body);
    } catch (_) {
      // Keep a valid online result usable even if its cache write fails.
    }
  }

  Future<List<LuhaidanJamaatEpisode>> fetchEpisodes({
    bool refresh = false,
  }) async {
    if (!refresh && _cachedEpisodes != null) return _cachedEpisodes!;

    // The last successfully parsed publisher feed is a local source of truth.
    // Opening Taraweeh must not require a network request when this cache exists.
    if (!refresh) {
      final saved = await _episodesFromSavedFeed();
      if (saved.isNotEmpty) {
        _cachedEpisodes = saved;
        return saved;
      }
    }

    try {
      final response = await _dio.get<String>(
        luhaidanJamaatPodcastFeed,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: true,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 6),
          headers: const {
            'Accept': 'application/rss+xml, application/xml, text/xml',
          },
        ),
      );
      final body = response.data;
      if (body != null && body.trim().isNotEmpty) {
        final episodes = parsePodcastFeed(body);
        if (episodes.isNotEmpty) {
          _cachedEpisodes = episodes;
          await _saveFeed(body);
          return episodes;
        }
      }
    } catch (_) {
      // The legacy Anchor hostname can fail on some mobile networks. Try
      // Apple's public podcast directory before falling back to local cache.
    }

    try {
      final response = await _dio.get<String>(
        'https://itunes.apple.com/lookup',
        queryParameters: {
          'id': '1896828926',
          'entity': 'podcastEpisode',
          'limit': 200,
        },
        options: Options(
          responseType: ResponseType.plain,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final body = response.data;
      if (body != null && body.trim().isNotEmpty) {
        final episodes = parseAppleLookup(jsonDecode(body));
        if (episodes.isNotEmpty) {
          _cachedEpisodes = episodes;
          await _saveAppleFeed(body);
          return episodes;
        }
      }
    } catch (_) {
      // Both network sources can be unavailable. Keep the last local catalogue.
    }

    final saved = await _episodesFromSavedFeed();
    if (saved.isNotEmpty) {
      _cachedEpisodes = saved;
      return saved;
    }

    // A refresh can fail after this repository has already loaded a valid
    // catalogue in memory (for example, when its preference cache could not
    // be written). Do not discard that usable list just because the device
    // is currently offline.
    final memoryCached = _cachedEpisodes;
    if (memoryCached != null && memoryCached.isNotEmpty) {
      return memoryCached;
    }

    throw const SocketException(
      'Taraweeh recordings are not available offline yet. Open this section '
      'while connected once to save the episode catalogue.',
    );
  }

  /// Parses Apple's public podcast directory response. Only secure audio
  /// enclosures are accepted; Quran references are derived from the title
  /// using the same strict parser as the publisher RSS feed.
  static List<LuhaidanJamaatEpisode> parseAppleLookup(Object? payload) {
    if (payload is! Map) return const [];
    final rawResults = payload['results'];
    if (rawResults is! List) return const [];
    final episodes = <LuhaidanJamaatEpisode>[];
    for (final raw in rawResults) {
      if (raw is! Map) continue;
      final title = raw['trackName']?.toString().trim() ?? '';
      final audio = raw['episodeUrl']?.toString().trim() ?? '';
      final uri = Uri.tryParse(audio);
      if (title.isEmpty ||
          uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty) {
        continue;
      }
      final trackId = raw['trackId']?.toString();
      if (trackId == null || trackId.isEmpty) continue;
      final publishedText = raw['releaseDate']?.toString();
      final publishedAt = publishedText == null
          ? null
          : DateTime.tryParse(publishedText)?.toUtc();
      final durationValue = raw['trackTimeMillis'];
      final duration = durationValue is num && durationValue > 0
          ? Duration(milliseconds: durationValue.round())
          : null;
      final reference = parseQuranReference(title);
      episodes.add(
        LuhaidanJamaatEpisode(
          id: trackId,
          title: title,
          audioUrl: uri,
          publishedAt: publishedAt,
          duration: duration,
          surahNumber: reference.surahNumber,
          startAyah: reference.startAyah,
          endAyah: reference.endAyah,
        ),
      );
    }
    return List.unmodifiable(episodes);
  }

  /// Reads the Surah and verse range published in the episode title.
  /// This identifies Quran text only; audio timestamps are calibrated separately.
  static ({int? surahNumber, int? startAyah, int? endAyah})
      parseQuranReference(String title) {
    final englishTitle = title
        .split('|')
        .first
        .replaceFirst(RegExp(r'^\s*Surah\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s+-\s+.*$'), '')
        .trim();

    final englishKey = _surahConsonantKey(englishTitle);
    int? surahNumber;
    for (final meta in surahMetaData) {
      if (englishKey.isNotEmpty &&
          englishKey == _surahConsonantKey(meta.transliteration)) {
        surahNumber = meta.number;
        break;
      }
    }

    if (surahNumber == null && title.contains('|')) {
      final arabicPart = title
          .split('|')
          .skip(1)
          .join('|')
          .replaceAll(RegExp(r'\([^)]*\)'), '')
          .replaceAll(RegExp(r'\s+-\s+.*$'), '')
          .trim();
      final arabicKey = _arabicSurahKey(arabicPart);
      for (final meta in surahMetaData) {
        if (arabicKey.isNotEmpty &&
            arabicKey == _arabicSurahKey(meta.arabic)) {
          surahNumber = meta.number;
          break;
        }
      }
    }

    final match = RegExp(r'\((\d{1,3})(?:\s*[-–]\s*(\d{1,3}))?\)')
        .firstMatch(title);
    if (surahNumber == null || match == null) {
      return (surahNumber: surahNumber, startAyah: null, endAyah: null);
    }

    final first = int.tryParse(match.group(1)!);
    final second = int.tryParse(match.group(2) ?? match.group(1)!);
    final maximum = surahMetaData[surahNumber - 1].ayahs;
    if (first == null ||
        second == null ||
        first < 1 ||
        second < 1 ||
        first > maximum ||
        second > maximum) {
      return (surahNumber: surahNumber, startAyah: null, endAyah: null);
    }
    // Publisher titles occasionally list the endpoints in descending order.
    // Normalize them so the reader and timeline always move forward.
    final start = first < second ? first : second;
    final end = first > second ? first : second;
    return (surahNumber: surahNumber, startAyah: start, endAyah: end);
  }

  static String _surahConsonantKey(String value) {
    var letters = value.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    for (final prefix in const [
      'aal',
      'ash',
      'al',
      'at',
      'as',
      'az',
      'an',
      'ad',
    ]) {
      if (letters.startsWith(prefix)) {
        letters = letters.substring(prefix.length);
        break;
      }
    }
    return letters.replaceAll(RegExp(r'[aeiou]'), '');
  }

  static String _arabicSurahKey(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll('سورة', '')
      .replaceAll('سوره', '')
      .replaceAll(RegExp(r'[^\u0600-\u06FF]'), '');

  /// Parses publisher RSS items and accepts only HTTPS audio enclosures.
  /// A public feed does not imply permission to store recordings offline.
  static List<LuhaidanJamaatEpisode> parsePodcastFeed(String source) {
    final document = XmlDocument.parse(source);
    final episodes = <LuhaidanJamaatEpisode>[];
    for (final item in document.findAllElements('item')) {
      final title = item.getElement('title')?.innerText.trim() ?? '';
      if (title.isEmpty) continue;

      String? audioUrl;
      for (final enclosure in item.findElements('enclosure')) {
        final candidate = enclosure.getAttribute('url')?.trim();
        final uri = candidate == null ? null : Uri.tryParse(candidate);
        if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
          audioUrl = uri.toString();
          break;
        }
      }
      if (audioUrl == null) continue;

      final guid = item.getElement('guid')?.innerText.trim();
      final id = guid == null || guid.isEmpty ? audioUrl : guid;
      final publishedText = item.getElement('pubDate')?.innerText.trim();
      DateTime? publishedAt;
      if (publishedText != null && publishedText.isNotEmpty) {
        try {
          publishedAt = HttpDate.parse(publishedText).toUtc();
        } on FormatException {
          publishedAt = DateTime.tryParse(publishedText)?.toUtc();
        }
      }

      Duration? duration;
      for (final element in item.descendants.whereType<XmlElement>()) {
        if (element.name.local == 'duration') {
          duration = _parseDuration(element.innerText.trim());
          break;
        }
      }

      final reference = parseQuranReference(title);
      episodes.add(
        LuhaidanJamaatEpisode(
          id: id,
          title: title,
          audioUrl: Uri.parse(audioUrl),
          publishedAt: publishedAt,
          duration: duration,
          surahNumber: reference.surahNumber,
          startAyah: reference.startAyah,
          endAyah: reference.endAyah,
        ),
      );
    }
    return List.unmodifiable(episodes);
  }

  static Duration? _parseDuration(String value) {
    final parts = value.split(':');
    if (parts.isEmpty || parts.length > 3) return null;
    final numbers = parts.map(int.tryParse).toList(growable: false);
    if (numbers.any((part) => part == null || part < 0)) return null;
    if (numbers.length == 1) return Duration(seconds: numbers[0]!);
    if (numbers.length == 2) {
      return Duration(minutes: numbers[0]!, seconds: numbers[1]!);
    }
    return Duration(
      hours: numbers[0]!,
      minutes: numbers[1]!,
      seconds: numbers[2]!,
    );
  }
}
