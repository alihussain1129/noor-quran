import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';

import '../data/surah_meta_data.dart';
import 'podcast_transcript_aligner.dart';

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
    this.transcriptUrl,
  });

  final String id;
  final String title;
  final Uri audioUrl;
  final DateTime? publishedAt;
  final Duration? duration;
  final int? surahNumber;
  final int? startAyah;
  final int? endAyah;
  final Uri? transcriptUrl;

  bool get hasSurahReference => surahNumber != null;

  bool get hasQuranReference =>
      surahNumber != null && startAyah != null && endAyah != null;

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
      transcriptUrl: transcriptUrl,
    );
  }
}

class LuhaidanJamaatRepository {
  LuhaidanJamaatRepository({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  List<LuhaidanJamaatEpisode>? _cachedEpisodes;

  Future<List<LuhaidanJamaatEpisode>> fetchEpisodes({
    bool refresh = false,
  }) async {
    if (!refresh && _cachedEpisodes != null) return _cachedEpisodes!;

    // Reopen the last successful episode catalogue immediately. This is
    // especially important offline: do not wait through two network timeouts
    // before showing recordings that are already cached on this device.
    if (!refresh) {
      final cached = await _readCachedEpisodes();
      if (cached.isNotEmpty) {
        _cachedEpisodes = cached;
        return cached;
      }
    }

    // Spotify for Creators' legacy Anchor hostname can fail DNS resolution on
    // some mobile networks. Prefer the publisher RSS feed, but do not make it
    // a single point of failure: Apple exposes the same public episodes and
    // their original HTTPS audio enclosures through its public lookup API.
    try {
      final response = await _dio.get<String>(
        luhaidanJamaatPodcastFeed,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: true,
          receiveTimeout: const Duration(seconds: 30),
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
          await _saveCachedEpisodes(episodes);
          return episodes;
        }
      }
    } catch (_) {
      // Continue to the independent Apple directory endpoint below.
    }

    try {
      final fallback = await _dio.get<Map<String, dynamic>>(
        'https://itunes.apple.com/lookup',
        queryParameters: {
          'id': '1896828926',
          'entity': 'podcastEpisode',
          'limit': 200,
        },
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      final episodes = parseAppleLookup(fallback.data);
      if (episodes.isNotEmpty) {
        _cachedEpisodes = episodes;
        await _saveCachedEpisodes(episodes);
        return episodes;
      }
    } catch (_) {
      // The last successful public listing remains available offline.
    }

    final cached = await _readCachedEpisodes();
    if (cached.isNotEmpty) {
      _cachedEpisodes = cached;
      return cached;
    }
    throw const SocketException(
      'Taraweeh recordings are unavailable. Connect to the internet once to load the episode list.',
    );
  }

  static const _episodeCacheKey = 'quran.taraweeh.luhaidan.episodes.v1';

  /// Downloads an explicitly published word-timed WebVTT transcript.
  /// Sentence-level captions are not converted into invented word timings.
  Future<List<PodcastTranscriptCue>?> fetchWordTranscript(
    LuhaidanJamaatEpisode episode,
  ) async {
    final uri = episode.transcriptUrl;
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    final response = await _dio.get<String>(
      uri.toString(),
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: true,
        receiveTimeout: const Duration(seconds: 30),
        headers: const {'Accept': 'text/vtt, text/plain'},
      ),
    );
    final body = response.data;
    if (body == null || body.isEmpty || body.length > 2 * 1024 * 1024) {
      return null;
    }
    final cues = PodcastTranscriptAligner.parseWebVtt(body);
    return cues.isEmpty ? null : cues;
  }

  Future<void> _saveCachedEpisodes(
    List<LuhaidanJamaatEpisode> episodes,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _episodeCacheKey,
        jsonEncode([
          for (final episode in episodes)
            {
              'id': episode.id,
              'title': episode.title,
              'audioUrl': episode.audioUrl.toString(),
              'publishedAt': episode.publishedAt?.toIso8601String(),
              'durationMs': episode.duration?.inMilliseconds,
              'surahNumber': episode.surahNumber,
              'startAyah': episode.startAyah,
              'endAyah': episode.endAyah,
              'transcriptUrl': episode.transcriptUrl?.toString(),
            },
        ]),
      );
    } catch (_) {
      // A cache write must never make a valid online listing unavailable.
    }
  }

  Future<List<LuhaidanJamaatEpisode>> _readCachedEpisodes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_episodeCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final episodes = <LuhaidanJamaatEpisode>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final title = item['title']?.toString().trim() ?? '';
        final audio = item['audioUrl']?.toString() ?? '';
        final uri = Uri.tryParse(audio);
        if (id.isEmpty || title.isEmpty || uri == null ||
            uri.scheme != 'https' || uri.host.isEmpty) {
          continue;
        }
        final published = item['publishedAt']?.toString();
        final duration = item['durationMs'];
        final surah = item['surahNumber'];
        final start = item['startAyah'];
        final end = item['endAyah'];
        final transcript = item['transcriptUrl']?.toString();
        final transcriptUri = transcript == null ? null : Uri.tryParse(transcript);
        episodes.add(LuhaidanJamaatEpisode(
          id: id,
          title: title,
          audioUrl: uri,
          publishedAt: published == null
              ? null
              : DateTime.tryParse(published)?.toUtc(),
          duration: duration is num && duration > 0
              ? Duration(milliseconds: duration.round())
              : null,
          surahNumber: surah is int ? surah : null,
          startAyah: start is int ? start : null,
          endAyah: end is int ? end : null,
          transcriptUrl: transcriptUri != null && transcriptUri.scheme == 'https' && transcriptUri.host.isNotEmpty ? transcriptUri : null,
        ));
      }
      return List.unmodifiable(episodes);
    } catch (_) {
      return const [];
    }
  }

  /// Parses Apple's public podcast lookup response. The API returns the
  /// show plus episode records; only records with a secure playable enclosure
  /// are accepted. No Quran passage is inferred beyond the published title.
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
      if (title.isEmpty || uri == null ||
          uri.scheme != 'https' || uri.host.isEmpty) {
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
          transcriptUrl: transcriptUrl,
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
    // Some publisher titles write a passage backwards, e.g. "(65-59)".
    // Normalize its endpoints; the Quran reader always traverses forward.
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

      Uri? transcriptUrl;
      for (final element in item.descendants.whereType<XmlElement>()) {
        if (element.name.local == 'transcript') {
          final candidate = element.getAttribute('url');
          final type = element.getAttribute('type')?.toLowerCase() ?? '';
          final uri = candidate == null ? null : Uri.tryParse(candidate);
          if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && (type.contains('vtt') || type.contains('webvtt'))) {
            transcriptUrl = uri;
          }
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
