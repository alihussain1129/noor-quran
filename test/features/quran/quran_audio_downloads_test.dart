import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_audio_downloads.dart';

void main() {
  group('QuranAudioDownloads.hasMpegAudioHeader', () {
    test('accepts an ID3-tagged MP3 stream', () {
      expect(
        QuranAudioDownloads.hasMpegAudioHeader([0x49, 0x44, 0x33]),
        isTrue,
      );
    });

    test('accepts an MPEG audio frame sync header', () {
      expect(
        QuranAudioDownloads.hasMpegAudioHeader([0xFF, 0xFB, 0x90]),
        isTrue,
      );
    });

    test('rejects HTML error pages saved with an mp3 extension', () {
      expect(
        QuranAudioDownloads.hasMpegAudioHeader([0x3C, 0x68, 0x74]),
        isFalse,
      );
    });

    test('rejects incomplete headers', () {
      expect(
        QuranAudioDownloads.hasMpegAudioHeader([0x49, 0x44]),
        isFalse,
      );
    });
  });
}
