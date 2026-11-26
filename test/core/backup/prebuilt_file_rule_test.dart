import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/backup/prebuilt_file_rule.dart';

void main() {
  test('prebuilt databases and their sidecars are recognised', () {
    expect(isPrebuiltDbFileName('prebuilt_quranenc_urdu_saadi_ur.db'), isTrue);
    expect(isPrebuiltDbFileName('prebuilt_x.db-wal'), isTrue);
    expect(isPrebuiltDbFileName('prebuilt_x.db-shm'), isTrue);
  });

  test('normal databases are not prebuilt', () {
    expect(isPrebuiltDbFileName('noor.db'), isFalse);
    expect(isPrebuiltDbFileName('hadith.db'), isFalse);
    expect(isPrebuiltDbFileName('my_prebuilt_x.db'), isFalse);
    expect(isPrebuiltDbFileName(''), isFalse);
  });
}
