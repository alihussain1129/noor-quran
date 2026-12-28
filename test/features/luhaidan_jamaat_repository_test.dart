import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/luhaidan_jamaat_repository.dart';

void main() {
  group('LuhaidanJamaatRepository.parsePodcastFeed', () {
    test('parses publisher episodes and their audio metadata', () {
      const feed = '''
        <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
          <channel>
            <item>
              <title>Surah Al-Isra | محمد اللحيدان</title>
              <guid>episode-1</guid>
              <pubDate>Mon, 28 Dec 2026 10:00:00 GMT</pubDate>
              <enclosure url="https://media.example.org/episode.mp3" type="audio/mpeg"/>
              <itunes:duration>3:29</itunes:duration>
            </item>
            <item>
              <title>Recording without an enclosure</title>
              <guid>episode-2</guid>
            </item>
            <item>
              <title>Insecure audio must be rejected</title>
              <enclosure url="http://media.example.org/insecure.mp3"/>
            </item>
          </channel>
        </rss>
      ''';

      final episodes = LuhaidanJamaatRepository.parsePodcastFeed(feed);

      expect(episodes, hasLength(1));
      expect(episodes.single.id, 'episode-1');
      expect(episodes.single.title, contains('Al-Isra'));
      expect(
        episodes.single.audioUrl,
        Uri.parse('https://media.example.org/episode.mp3'),
      );
      expect(episodes.single.duration, const Duration(minutes: 3, seconds: 29));
      expect(episodes.single.publishedAt, DateTime.utc(2026, 12, 28, 10));
    });

    test('extracts the published Surah and ayah range from episode titles', () {
      final episodes = LuhaidanJamaatRepository.parsePodcastFeed('''
        <rss version="2.0"><channel>
          <item>
            <title>Surah Al-Isra | سوره الإسراء (19-23) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/isra.mp3"/>
          </item>
          <item>
            <title>Surah Ghafir | سوره غافر (16-17) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/ghafir.mp3"/>
          </item>
          <item>
            <title>Surah At-Tawbah | سوره التوبة (40) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/tawbah.mp3"/>
          </item>
        </channel></rss>
      ''');
      expect(episodes[0].surahNumber, 17);
      expect(episodes[0].startAyah, 19);
      expect(episodes[0].endAyah, 23);
      expect(episodes[1].surahNumber, 40);
      expect(episodes[1].startAyah, 16);
      expect(episodes[1].endAyah, 17);
      expect(episodes[2].surahNumber, 9);
      expect(episodes[2].startAyah, 40);
      expect(episodes[2].endAyah, 40);
    });

    test('does not guess a Quran passage when the title is ambiguous', () {
      final reference = LuhaidanJamaatRepository.parseQuranReference(
        'Beautiful recitation by Sheikh Muhammad Al-Luhaidan',
      );
      expect(reference.surahNumber, isNull);
      expect(reference.startAyah, isNull);
      expect(reference.endAyah, isNull);
    });

    test('returns an empty list when the feed has no playable items', () {
      expect(
        LuhaidanJamaatRepository.parsePodcastFeed(
          '<rss version="2.0"><channel><item><title>Not playable</title></item></channel></rss>',
        ),
        isEmpty,
      );
    });

    test('rejects malformed feed XML', () {
      expect(
        () => LuhaidanJamaatRepository.parsePodcastFeed('<rss><channel>'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
