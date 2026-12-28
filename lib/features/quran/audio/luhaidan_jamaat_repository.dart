import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

import '../data/surah_meta_data.dart';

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

  bool get hasQuranReference =>
      surahNumber != null && startAyah != null && endAyah != null;
}

class LuhaidanJamaatRepository {
  LuhaidanJamaatRepository({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  List<LuhaidanJamaatEpisode>? _cachedEpisodes;

  Future<List<LuhaidanJamaatEpisode>> fetchEpisodes({
    bool refresh = false,
  }) async {
    if (!refresh && _cachedEpisodes != null) return _cachedEpisodes!;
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
    if (body == null || body.trim().isEmpty) {
      throw const FormatException('The Taraweeh podcast feed was empty.');
    }
    final episodes = parsePodcastFeed(body);
    if (episodes.isEmpty) {
      throw const FormatException(
        'No playable recordings were found in the Taraweeh podcast feed.',
      );
    }
    _cachedEpisodes = episodes;
    return episodes;
  }


  /// Extracts the Surah and verse range published in the episode title.
  /// This identifies the Quran passage, but does not invent audio timestamps.
  static ({int? surahNumber, int? startAyah, int? endAyah})
      parseQuranReference(String title) {
    final englishTitle = title.split('|').first
        .replaceFirst(RegExp(r'^\s*Surah\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s+-\s+.*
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

      final quranReference = parseQuranReference(title);
      episodes.add(
        LuhaidanJamaatEpisode(
          id: id,
          title: title,
          audioUrl: Uri.parse(audioUrl),
          publishedAt: publishedAt,
          duration: duration,
          surahNumber: quranReference.surahNumber,
          startAyah: quranReference.startAyah,
          endAyah: quranReference.endAyah,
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
), '')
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
      final arabicPart = title.split('|').skip(1).join('|');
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
    final start = int.tryParse(match.group(1)!);
    final end = int.tryParse(match.group(2) ?? match.group(1)!);
    final maximum = surahMetaData[surahNumber - 1].ayahs;
    if (start == null || end == null ||
        start < 1 || end < start || end > maximum) {
      return (surahNumber: surahNumber, startAyah: null, endAyah: null);
    }
    return (surahNumber: surahNumber, startAyah: start, endAyah: end);
  }

  static String _surahConsonantKey(String value) {
    var letters = value.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    for (final prefix in const ['aal', 'ash', 'al', 'at', 'as', 'az', 'an', 'ad']) {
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

      episodes.add(
        LuhaidanJamaatEpisode(
          id: id,
          title: title,
          audioUrl: Uri.parse(audioUrl),
          publishedAt: publishedAt,
          duration: duration,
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
