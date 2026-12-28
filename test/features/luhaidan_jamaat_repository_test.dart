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
