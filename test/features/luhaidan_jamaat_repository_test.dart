import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/luhaidan_jamaat_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'keeps the in-memory Taraweeh catalogue when offline refresh fails',
    () async {
      SharedPreferences.setMockInitialValues({});
      const feed = '''
        <rss version="2.0"><channel>
          <item>
            <title>Surah Al-Isra | سوره الإسراء (19-23)</title>
            <guid>episode-memory-cache</guid>
            <enclosure url="https://media.example.org/isra.mp3" type="audio/mpeg"/>
          </item>
        </channel></rss>
      ''';
      final dio = Dio();
      var requests = 0;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests++;
            if (requests == 1) {
              handler.resolve(
                Response<String>(
                  requestOptions: options,
                  data: feed,
                  statusCode: 200,
                ),
              );
            } else {
              handler.reject(
                DioException(
                  requestOptions: options,
                  type: DioExceptionType.connectionError,
                ),
              );
            }
          },
        ),
      );

      final repository = LuhaidanJamaatRepository(dio: dio);
      final first = await repository.fetchEpisodes();
      expect(first, hasLength(1));
      await (await SharedPreferences.getInstance()).clear();

      final refreshed = await repository.fetchEpisodes(refresh: true);
      expect(refreshed, hasLength(1));
      expect(refreshed.single.id, 'episode-memory-cache');
      expect(refreshed.single.audioUrl, first.single.audioUrl);
    },
  );

  test('offline filenames are bounded and tied to the exact recording URL', () {
    final original = LuhaidanJamaatEpisode(
      id: 'episode-${List.filled(400, "x").join()}',
      title: 'Surah Al-Isra',
      audioUrl: Uri.parse('https://media.example.org/original.mp3'),
    );
    final replacement = LuhaidanJamaatEpisode(
      id: original.id,
      title: original.title,
      audioUrl: Uri.parse('https://media.example.org/replacement.mp3'),
    );

    final originalName = LuhaidanJamaatEpisode.offlineFileNameFor(original);
    expect(originalName, hasLength(75));
    expect(originalName, startsWith('jamaat_'));
    expect(
      LuhaidanJamaatEpisode.offlineFileNameFor(replacement),
      isNot(originalName),
    );
    expect(
      LuhaidanJamaatEpisode.offlineFileNameFor(original),
      originalName,
    );
    final m4a = LuhaidanJamaatEpisode(
      id: 'apple-episode',
      title: 'Apple podcast episode',
      audioUrl: Uri.parse('https://audio.example.org/episode.m4a'),
    );
    expect(
      LuhaidanJamaatEpisode.offlineFileNameFor(m4a),
      endsWith('.m4a'),
    );
  });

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

    test('parses Apple podcast lookup episodes when the publisher RSS host is unavailable', () {
      final episodes = LuhaidanJamaatRepository.parseAppleLookup({
        'resultCount': 3,
        'results': [
          {'wrapperType': 'track', 'trackName': 'Muhammad Al-Luhaidan'},
          {
            'wrapperType': 'podcastEpisode',
            'trackId': 1000776926522,
            'trackName': 'Surah Ya-Sin | سوره يس (59-65) - محمد اللحيدان',
            'episodeUrl': 'https://audio.example.org/yasin.m4a',
            'releaseDate': '2026-12-29T18:00:00Z',
            'trackTimeMillis': 83000,
          },
          {
            'wrapperType': 'podcastEpisode',
            'trackId': 1000776926523,
            'trackName': 'Unsafe episode',
            'episodeUrl': 'http://audio.example.org/unsafe.mp3',
          },
        ],
      });

      expect(episodes, hasLength(1));
      expect(episodes.single.id, '1000776926522');
      expect(episodes.single.audioUrl,
          Uri.parse('https://audio.example.org/yasin.m4a'));
      expect(episodes.single.duration, const Duration(seconds: 83));
      expect(episodes.single.surahNumber, 36);
      expect(episodes.single.startAyah, 59);
      expect(episodes.single.endAyah, 65);
    });

    test('extracts the publisher Surah and Ayah range', () {
      final episodes = LuhaidanJamaatRepository.parsePodcastFeed('''
        <rss version="2.0"><channel>
          <item><title>Surah Al-Isra | سوره الإسراء (19-23) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/isra.mp3"/></item>
          <item><title>Surah Ghafir | سوره غافر (16-17) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/ghafir.mp3"/></item>
          <item><title>Surah At-Tawbah | سوره التوبة (40) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/tawbah.mp3"/></item>
          <item><title>Surah Al-Haqqah | سوره الحاقة (18-32) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/haqqah.mp3"/></item>
          <item><title>Surah Az-Zumar | سوره الزمر - وسيق الذين كفروا إلى جهنم زمرا (68-75) - محمد اللحيدان</title>
            <enclosure url="https://media.example.org/zumar.mp3"/></item>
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
      expect(episodes[3].surahNumber, 69);
      expect(episodes[3].startAyah, 18);
      expect(episodes[3].endAyah, 32);
      expect(episodes[4].surahNumber, 39);
      expect(episodes[4].startAyah, 68);
      expect(episodes[4].endAyah, 75);
    });

    test('normalizes a publisher Ayah range written in descending order', () {
      final reference = LuhaidanJamaatRepository.parseQuranReference(
        'Surah Ya-Sin | سوره يس (65-59) - محمد اللحيدان',
      );
      expect(reference.surahNumber, 36);
      expect(reference.startAyah, 59);
      expect(reference.endAyah, 65);
    });

    test('keeps a named Surah available when the publisher omits its Ayah range', () {
      final reference = LuhaidanJamaatRepository.parseQuranReference(
        'Surah Al-Insan (Without Effects) | سوره الإنسان (بدون مؤثرات) - محمد اللحيدان',
      );
      expect(reference.surahNumber, 76);
      expect(reference.startAyah, isNull);
      expect(reference.endAyah, isNull);

      final episode = LuhaidanJamaatRepository.parsePodcastFeed('''
        <rss version="2.0"><channel><item>
          <title>Surah Al-Insan (Without Effects) | سوره الإنسان (بدون مؤثرات) - محمد اللحيدان</title>
          <enclosure url="https://media.example.org/insan.mp3"/>
        </item></channel></rss>
      ''').single;
      expect(episode.hasSurahReference, isTrue);
      expect(episode.hasQuranReference, isFalse);
    });

    test('does not guess an unspecified Quran passage', () {
      final reference = LuhaidanJamaatRepository.parseQuranReference(
        'Beautiful recitation by Sheikh Muhammad Al-Luhaidan',
      );
      expect(reference.surahNumber, isNull);
      expect(reference.startAyah, isNull);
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
