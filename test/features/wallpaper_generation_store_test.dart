import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_generation_store.dart';

final Uint8List png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
const snap = '{"v":1,"dateKey":"2026-11-22"}';

void main() {
  late Directory base;
  late Directory root;

  setUp(() {
    base = Directory.systemTemp.createTempSync('noor_gen_');
    root = Directory('${base.path}/noor_wallpaper');
  });
  tearDown(() {
    if (base.existsSync()) {
      base.deleteSync(recursive: true);
    }
  });

  WallpaperGenerationStore store({
    Duration? stale,
    Duration? wait,
    bool prune = false,
    Future<void> Function()? hook,
  }) => WallpaperGenerationStore(
    root,
    staleAfter: stale ?? const Duration(milliseconds: 400),
    heartbeatEvery: const Duration(milliseconds: 40),
    lockWait: wait ?? const Duration(seconds: 5),
    pollEvery: const Duration(milliseconds: 10),
    pruneEnabled: prune,
    pruneGrace: Duration.zero,
    beforeSwitch: hook,
  );

  Future<String?> pub(WallpaperGenerationStore s) =>
      s.publish(snapshotJson: snap, layer: png, background: png);

  Map<String, dynamic> pointer() =>
      jsonDecode(File('${root.path}/active.json').readAsStringSync())
          as Map<String, dynamic>;

  List<String> genDirs() => !root.existsSync()
      ? []
      : root
            .listSync()
            .whereType<Directory>()
            .map((d) => d.path.split('/').last)
            .where((n) => n.startsWith('g-'))
            .toList();

  List<String> leftovers() => !root.existsSync()
      ? []
      : root
            .listSync()
            .map((e) => e.path.split('/').last)
            .where((n) => n.startsWith('.tmp-') || n.startsWith('lock'))
            .toList();

  void flipMiddleByte(File f) {
    final b = f.readAsBytesSync();
    b[b.length ~/ 2] ^= 0xFF;
    f.writeAsBytesSync(b);
  }

  test('png check accepts a real png and rejects damage', () {
    expect(looksLikePng(png), isTrue);
    expect(looksLikePng(Uint8List.fromList([1, 2, 3])), isFalse);
    expect(
      looksLikePng(Uint8List.sublistView(png, 0, png.length - 4)),
      isFalse,
    );
  });

  test('first publish creates a valid generation and no leftovers', () async {
    final s = store();
    expect(await s.resolveActive(), isNull); // nothing yet: legacy is used
    final id = await pub(s);
    expect(id, isNotNull);
    final g = await s.resolveActive(verifyHashes: true);
    expect(g!.id, id);
    expect(g.hasLayer && g.hasBackground, isTrue);
    expect(pointer()['previous'], isNull);
    expect(leftovers(), isEmpty);
  });

  test('second publish keeps the first as previous', () async {
    final s = store();
    final a = await pub(s);
    final b = await pub(s);
    expect(pointer()['active'], b);
    expect(pointer()['previous'], a);
  });

  test('publishing a prepared generation does not change the active pointer', () async {
    final s = store();
    final current = await pub(s);
    final prepared = await s.publish(
      snapshotJson: snap,
      layer: png,
      background: png,
      activate: false,
    );

    expect(prepared, isNotNull);
    expect(prepared, isNot(current));
    expect(pointer()['active'], current);
    expect(await s.loadGeneration(prepared!), isNotNull);

    expect(await s.activateExisting(prepared), isTrue);
    expect(pointer()['active'], prepared);
    expect(pointer()['previous'], current);
  });

  test('a verified prepared generation can be activated without republishing', () async {
    final s = store();
    final prepared = await pub(s);
    final current = await pub(s);
    expect(pointer()['active'], current);

    expect(await s.activateExisting(prepared!), isTrue);
    expect(pointer()['active'], prepared);
    expect(pointer()['previous'], current);
    expect((await s.resolveActive(verifyHashes: true))!.id, prepared);
  });

  test('a corrupt prepared generation cannot replace the active one', () async {
    final s = store();
    final prepared = await pub(s);
    final current = await pub(s);
    final layer = File('${root.path}/$prepared/layer.png');
    final bytes = layer.readAsBytesSync();
    bytes[bytes.length ~/ 2] ^= 0xFF;
    layer.writeAsBytesSync(bytes);

    expect(await s.activateExisting(prepared!), isFalse);
    expect(pointer()['active'], current);
  });

  test('activation rejects an invalid generation id', () async {
    final s = store();
    final current = await pub(s);
    expect(await s.activateExisting('../active.json'), isFalse);
    expect(pointer()['active'], current);
  });

  test('invalid input publishes nothing and leaves no files', () async {
    final s = store();
    expect(await s.publish(snapshotJson: '[1]'), isNull);
    expect(await s.publish(snapshotJson: 'not json'), isNull);
    expect(
      await s.publish(snapshotJson: snap, layer: Uint8List.fromList([1, 2, 3])),
      isNull,
    );
    expect(genDirs(), isEmpty);
    expect(leftovers(), isEmpty);
  });

  test('a failure during publish keeps the active generation', () async {
    final good = await pub(store());
    final bad = store(hook: () async => throw StateError('boom'));
    expect(await pub(bad), isNull);
    expect(pointer()['active'], good);
    expect(genDirs(), hasLength(1));
    expect(leftovers(), isEmpty);
  });

  test('checksum failure falls back to the previous generation', () async {
    final s = store();
    final a = await pub(s);
    final b = await pub(s);
    flipMiddleByte(File('${root.path}/$b/layer.png'));
    expect((await s.resolveActive(verifyHashes: true))!.id, a);
    // A size-only check cannot see a same-length change; hashes can.
    expect((await s.resolveActive())!.id, b);
    flipMiddleByte(File('${root.path}/$a/layer.png'));
    expect(await s.resolveActive(verifyHashes: true), isNull);
  });

  test('truncated file is rejected without hashing', () async {
    final s = store();
    final a = await pub(s);
    final b = await pub(s);
    final f = File('${root.path}/$b/background.png');
    f.writeAsBytesSync(png.sublist(0, 20));
    expect((await s.resolveActive())!.id, a);
  });

  test('corrupt pointer recovers the newest valid generation', () async {
    final s = store();
    await pub(s);
    final b = await pub(s);
    File('${root.path}/active.json').writeAsStringSync('not json');
    expect((await s.resolveActive(verifyHashes: true))!.id, b);
  });

  test('legacy files are never touched', () async {
    File('${base.path}/noor_ayah_layer.png').writeAsBytesSync(png);
    File('${base.path}/noor_background.png').writeAsBytesSync(png);
    final s = store();
    expect(await s.resolveActive(), isNull);
    expect(await pub(s), isNotNull);
    expect(File('${base.path}/noor_ayah_layer.png').readAsBytesSync(), png);
    expect(File('${base.path}/noor_background.png').readAsBytesSync(), png);
  });

  test('two publishers at once both succeed, one after the other', () async {
    final r = await Future.wait([pub(store()), pub(store())]);
    expect(r.whereType<String>(), hasLength(2));
    expect(r[0], isNot(r[1]));
    final g = await store().resolveActive(verifyHashes: true);
    expect(g, isNotNull);
    expect(pointer()['previous'], isNotNull);
    expect(r, contains(pointer()['active']));
    expect(leftovers(), isEmpty);
  });

  test('a stale lock is taken over', () async {
    root.createSync(recursive: true);
    final lock = File('${root.path}/lock')..writeAsStringSync('dead-process');
    lock.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 1)));
    expect(await pub(store()), isNotNull);
    expect(leftovers(), isEmpty);
  });

  test(
    'a live lock is never removed and publishing waits then gives up',
    () async {
      root.createSync(recursive: true);
      File('${root.path}/lock').writeAsStringSync('someone-else');
      final s = store(
        stale: const Duration(seconds: 5),
        wait: const Duration(milliseconds: 300),
      );
      expect(await pub(s), isNull);
      expect(File('${root.path}/lock').readAsStringSync(), 'someone-else');
      expect(genDirs(), isEmpty);
    },
  );

  test('losing the lock discards the new generation', () async {
    final good = await pub(store());
    final s = store(hook: () async => File('${root.path}/lock').deleteSync());
    expect(await pub(s), isNull);
    expect(pointer()['active'], good);
    expect(genDirs(), hasLength(1));
  });

  test('heartbeat protects a slow publish from takeover', () async {
    final slow = store(
      hook: () => Future<void>.delayed(const Duration(milliseconds: 900)),
    );
    final fa = pub(slow);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final fb = pub(store());
    final ia = await fa;
    final ib = await fb;
    expect(ia, isNotNull);
    expect(ib, isNotNull);
    expect(pointer()['active'], ib);
    expect(pointer()['previous'], ia);
  });

  test('schedule-aware cleanup preserves scheduled and fallback generations', () async {
    final s = store();
    final first = await pub(s);
    final second = await pub(s);
    final third = await pub(s);
    final fourth = await pub(s);
    expect([first, second, third, fourth].every((id) => id != null), isTrue);

    // The pointer protects fourth (active) and third (previous). The
    // schedule protects first even though it is older than both.
    File('${root.path}/schedule.json').writeAsStringSync(
      jsonEncode({
        'v': 1,
        'slots': [
          {'id': first},
        ],
      }),
    );
    final firstPass = await s.pruneUnreferenced(
      keepIds: const {},
      grace: Duration.zero,
    );

    // The first pass records when the generation became unreferenced; it
    // must not use the generation's old creation time as the grace clock.
    expect(firstPass, 0);
    final secondId = second!;
    expect(genDirs(), contains(secondId));
    final retired = File('${root.path}/.retired-$secondId');
    expect(retired.existsSync(), isTrue);
    retired.setLastModifiedSync(
      DateTime.now().subtract(const Duration(minutes: 1)),
    );

    final removed = await s.pruneUnreferenced(
      keepIds: {first!},
      grace: Duration.zero,
    );

    expect(removed, 1);
    expect(genDirs(), containsAll([first, third, fourth]));
    expect(genDirs(), isNot(contains(secondId)));
    expect((await s.resolveActive(verifyHashes: true))!.id, fourth);
  });

  test('schedule-aware cleanup keeps recent unreferenced generations', () async {
    final s = store();
    final old = await pub(s);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final active = await pub(s);

    final removed = await s.pruneUnreferenced(
      keepIds: const {},
      grace: const Duration(hours: 1),
    );

    expect(removed, 0);
    expect(genDirs(), containsAll([old, active]));
  });

  test('schedule cleanup removes only abandoned temporary generations', () async {
    root.createSync(recursive: true);
    final stale = Directory(
      '${root.path}/.tmp-g-abc123-0123456789abcdef',
    )..createSync();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final cutoff = DateTime.now();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final recent = Directory(
      '${root.path}/.tmp-g-def456-fedcba9876543210',
    )..createSync();

    final removed = await store().pruneUnreferenced(
      keepIds: const {},
      grace: Duration.zero,
      now: cutoff,
    );

    expect(removed, 1);
    expect(stale.existsSync(), isFalse);
    expect(recent.existsSync(), isTrue);
  });

  test('pruning keeps three generations, and does nothing when off', () async {
    final off = store();
    for (var i = 0; i < 5; i++) {
      await pub(off);
    }
    expect(genDirs(), hasLength(5));

    base.deleteSync(recursive: true);
    base.createSync(recursive: true);
    final on = store(prune: true);
    for (var i = 0; i < 5; i++) {
      await pub(on);
    }
    expect(genDirs(), hasLength(3));
    expect(
      genDirs(),
      containsAll([pointer()['active'], pointer()['previous']]),
    );
    expect((await on.resolveActive(verifyHashes: true)), isNotNull);
  });
}
