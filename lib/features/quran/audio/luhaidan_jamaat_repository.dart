import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

const luhaidanJamaatPodcastFeed =
    'https://anchor.fm/s/110841e10/podcast/rss';

class LuhaidanJamaatEpisode {
  const LuhaidanJamaatEpisode({
    required this.id,
    required this.title,
    required this.audioUrl,
    this.publishedAt,
    this.duration,
  });

  final String id;
  final String title;
  final Uri audioUrl;
  final DateTime? publishedAt;
  final Duration? duration;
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
