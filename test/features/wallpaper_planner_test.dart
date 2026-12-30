import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

List<ContentRef> _pool(ContentKind k, int n) => [
  for (var i = 1; i <= n; i++) ContentRef(k, '$i'),
];

List<PlanSlot> _plan({
  DateTime? from,
  int slots = 10,
  RotationInterval rotation = RotationInterval.daily,
  ContentMode mode = ContentMode.quran,
  int ayahs = 50,
  int hadiths = 50,
  List<String> recent = const [],
  List<String> backgrounds = const ['a', 'b', 'c'],
  BackgroundMode bgMode = BackgroundMode.random,
  String? fixed,
  String? last,
  int seed = 1,
}) => buildPlan(
  from: from ?? DateTime(2026, 11, 21, 15, 30),
  slots: slots,
  rotation: rotation,
  mode: mode,
  ayahPool: _pool(ContentKind.ayah, ayahs),
  hadithPool: _pool(ContentKind.hadith, hadiths),
  recentContent: recent,
  backgrounds: backgrounds,
  backgroundMode: bgMode,
  fixedBackground: fixed,
  lastBackground: last,
  seed: seed,
);

List<String> _keys(List<PlanSlot> p) => [for (final s in p) s.content.key];

void main() {
  test('quran mode gives only ayat and no repeats while the pool lasts', () {
    final p = _plan();
    expect(p, hasLength(10));
    expect(p.every((s) => s.content.kind == ContentKind.ayah), isTrue);
    expect(_keys(p).toSet(), hasLength(10));
  });

  test('hadith mode gives only hadith', () {
    final p = _plan(mode: ContentMode.hadith);
    expect(p.every((s) => s.content.kind == ContentKind.hadith), isTrue);
  });

  test('hadith mode with no hadith source gives an empty plan', () {
    expect(_plan(mode: ContentMode.hadith, hadiths: 0), isEmpty);
  });

  test('mixed mode uses both kinds, and only ayat when there is no hadith', () {
    final both = _plan(mode: ContentMode.mixed, slots: 40);
    expect(both.map((s) => s.content.kind).toSet(), hasLength(2));
    final only = _plan(mode: ContentMode.mixed, hadiths: 0);
    expect(only.every((s) => s.content.kind == ContentKind.ayah), isTrue);
  });

  test('recent items are avoided', () {
    final recent = [
      for (final c in _pool(ContentKind.ayah, 50).take(40)) c.key,
    ];
    final p = _plan(recent: recent);
    for (final s in p) {
      expect(recent.contains(s.content.key), isFalse);
    }
  });

  test('the same inputs give the same plan, another seed does not', () {
    expect(_keys(_plan()), _keys(_plan()));
    expect(_keys(_plan()), isNot(_keys(_plan(seed: 2))));
  });

  test('a one-item pool still works', () {
    final p = _plan(ayahs: 1, slots: 3);
    expect(_keys(p), ['ayah:1', 'ayah:1', 'ayah:1']);
  });

  test('daily slots start at local midnight, one per day', () {
    final p = _plan(slots: 3);
    expect(p.map((s) => s.start).toList(), [
      DateTime(2026, 11, 21),
      DateTime(2026, 11, 22),
      DateTime(2026, 11, 23),
    ]);
  });

  test('12 hour slots start at 00:00 and 12:00', () {
    final p = _plan(rotation: RotationInterval.every12h, slots: 4);
    expect(p.map((s) => s.start).toList(), [
      DateTime(2026, 11, 21, 12),
      DateTime(2026, 11, 22),
      DateTime(2026, 11, 22, 12),
      DateTime(2026, 11, 23),
    ]);
  });

  test('weekly slots start on Monday', () {
    final p = _plan(rotation: RotationInterval.weekly, slots: 3);
    expect(p.map((s) => s.start).toList(), [
      DateTime(2026, 11, 16),
      DateTime(2026, 11, 23),
      DateTime(2026, 11, 30),
    ]);
  });

  test('manual rotation gives a single slot', () {
    expect(_plan(rotation: RotationInterval.manual), hasLength(1));
  });

  test('sequential backgrounds continue after the last one used', () {
    final p = _plan(bgMode: BackgroundMode.sequential, last: 'c', slots: 4);
    expect(p.map((s) => s.background).toList(), ['a', 'b', 'c', 'a']);
  });

  test('manual sequential updates move forward through every background', () {
    const backgrounds = ['1', '2', '3', '4', '5'];
    var current = '1';
    final shown = <String>[];
    for (var i = 0; i < 7; i++) {
      current = nextSequentialBackground(backgrounds, current);
      shown.add(current);
    }
    expect(shown, ['2', '3', '4', '5', '1', '2', '3']);
  });

  test('sequential updates start at the first background if current is unknown', () {
    expect(nextSequentialBackground(['1', '2', '3'], 'removed'), '1');
    expect(nextSequentialBackground(['1', '2', '3'], null), '1');
  });

  test('prepared sequential wallpaper is reused only when it is next', () {
    const backgrounds = ['1', '2', '3', '4', '5'];
    expect(
      canReuseSequentialBackground(
        mode: BackgroundMode.sequential,
        backgrounds: backgrounds,
        current: '1',
        prepared: '2',
      ),
      isTrue,
    );
    expect(
      canReuseSequentialBackground(
        mode: BackgroundMode.sequential,
        backgrounds: backgrounds,
        current: '1',
        prepared: '1',
      ),
      isFalse,
    );
    expect(
      canReuseSequentialBackground(
        mode: BackgroundMode.random,
        backgrounds: backgrounds,
        current: '1',
        prepared: '1',
      ),
      isTrue,
    );
  });

  test('random backgrounds never repeat back to back', () {
    final p = _plan(bgMode: BackgroundMode.random, last: 'a', slots: 30);
    final bgs = p.map((s) => s.background).toList();
    expect(bgs.first, isNot('a'));
    for (var i = 1; i < bgs.length; i++) {
      expect(bgs[i], isNot(bgs[i - 1]));
    }
  });

  test('random backgrounds handle duplicate entries without repeating', () {
    final p = _plan(
      backgrounds: const ['a', 'b', 'b'],
      last: 'a',
      slots: 20,
    );
    final bgs = p.map((slot) => slot.background).toList();
    expect(bgs.every((background) => ['a', 'b'].contains(background)), isTrue);
    expect(bgs.first, isNot('a'));
    for (var i = 1; i < bgs.length; i++) {
      expect(bgs[i], isNot(bgs[i - 1]));
    }
  });

  test('fixed background stays, and falls back to the first one', () {
    final p = _plan(bgMode: BackgroundMode.fixed, fixed: 'b');
    expect(p.every((s) => s.background == 'b'), isTrue);
    final q = _plan(bgMode: BackgroundMode.fixed);
    expect(q.every((s) => s.background == 'a'), isTrue);
  });

  test('a single background is allowed to repeat', () {
    final p = _plan(backgrounds: const ['only'], slots: 3);
    expect(p.every((s) => s.background == 'only'), isTrue);
  });
}
