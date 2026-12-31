import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// Versioned, transactional wallpaper generations.
///
/// Layout under [WallpaperGenerationStore.root]:
///   active.json              {"v":1,"active":"g-..","previous":"g-.."}
///   g-TIME-RAND/         one complete generation
///     manifest.json          sizes and SHA-256 of every file
///     snapshot.json, layer.png (optional), background.png (optional)
///   lock                     cross-engine publish lock (token + heartbeat)
///   .tmp-g-...               work in progress, never read
///
/// A generation becomes visible only when `active.json` is atomically
/// replaced after the whole generation validated. Anything that fails
/// leaves the previously active generation untouched.
const kGenerationSchema = 1;

const _pointerName = 'active.json';
const _lockName = 'lock';
final _idPattern = RegExp(r'^g-[0-9a-z]+-[0-9a-f]+$');
const _allowedFiles = <String>{'snapshot.json', 'layer.png', 'background.png'};

/// True for a structurally complete PNG: signature, non-zero size in the
/// header, and the closing IEND chunk (so truncated files are rejected).
bool looksLikePng(Uint8List b) {
  if (b.length < 45) {
    return false;
  }
  const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (var i = 0; i < 8; i++) {
    if (b[i] != sig[i]) {
      return false;
    }
  }
  final bd = ByteData.sublistView(b);
  if (bd.getUint32(16) == 0 || bd.getUint32(20) == 0) {
    return false;
  }
  const iend = [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82];
  final n = b.length;
  for (var i = 0; i < 8; i++) {
    if (b[n - 8 + i] != iend[i]) {
      return false;
    }
  }
  return true;
}

Map<String, dynamic>? _decodeMap(String s) {
  try {
    final d = jsonDecode(s);
    if (d is Map<String, dynamic>) {
      return d;
    }
  } catch (_) {
    // Not valid JSON.
  }
  return null;
}

class GenerationRef {
  GenerationRef(this.id, this.dir, this.createdAt, this.fileNames);

  final String id;
  final Directory dir;
  final int createdAt;
  final Set<String> fileNames;

  File file(String name) => File('${dir.path}/$name');
  bool get hasLayer => fileNames.contains('layer.png');
  bool get hasBackground => fileNames.contains('background.png');
}

class _Lock {
  _Lock(this.file, this.token, this.timer);

  final File file;
  final String token;
  final Timer timer;

  bool stillOwner() {
    try {
      return file.readAsStringSync() == token;
    } catch (_) {
      return false;
    }
  }

  /// Removes the lock only if it is still ours. Never removes another
  /// publisher's lock.
  void release() {
    timer.cancel();
    if (stillOwner()) {
      try {
        file.deleteSync();
      } catch (_) {
        // Already gone.
      }
    }
  }
}

class WallpaperGenerationStore {
  WallpaperGenerationStore(
    this.root, {
    this.staleAfter = const Duration(seconds: 60),
    this.heartbeatEvery = const Duration(seconds: 5),
    this.lockWait = const Duration(seconds: 30),
    this.pollEvery = const Duration(milliseconds: 100),
    this.keepCount = 3,
    this.pruneGrace = const Duration(minutes: 10),
    this.pruneEnabled = false,
    this.beforeSwitch,
  });

  final Directory root;

  /// A lock whose heartbeat is older than this may be taken over.
  final Duration staleAfter;
  final Duration heartbeatEvery;
  final Duration lockWait;
  final Duration pollEvery;
  final int keepCount;
  final Duration pruneGrace;

  /// Off until the Android reader is known to cope with a generation
  /// disappearing while it is being read.
  final bool pruneEnabled;

  /// Test hook, called after the generation is validated and moved into
  /// place but before the pointer is switched.
  final Future<void> Function()? beforeSwitch;

  final _rng = Random.secure();

  File get _pointerFile => File('${root.path}/$_pointerName');

  String _hex(int n) =>
      List.generate(n, (_) => _rng.nextInt(16).toRadixString(16)).join();

  String _newId() =>
      'g-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-${_hex(8)}';

  Future<Map<String, dynamic>?> readPointer() async {
    try {
      return _decodeMap(await _pointerFile.readAsString());
    } catch (_) {
      return null;
    }
  }

  List<String> _generationIds() {
    if (!root.existsSync()) {
      return const [];
    }
    return root
        .listSync()
        .whereType<Directory>()
        .map((d) => p.basename(d.path))
        .where(_idPattern.hasMatch)
        .toList();
  }

  // ---- lock -------------------------------------------------------------

  bool _isStale(File f) {
    try {
      return DateTime.now().difference(f.lastModifiedSync()) > staleAfter;
    } catch (_) {
      return false;
    }
  }

  void _takeOver(File f) {
    // Rename is atomic: only one waiter can move the stale lock away. If a
    // live holder raced us, it notices before switching the pointer and
    // discards its work, so the active wallpaper is never affected.
    final moved = File('${root.path}/$_lockName.stale-${_hex(8)}');
    try {
      f.renameSync(moved.path);
      moved.deleteSync();
    } catch (_) {
      // Somebody else took it over first.
    }
  }

  Future<_Lock?> _acquire() async {
    await root.create(recursive: true);
    final file = File('${root.path}/$_lockName');
    final token = _hex(16);
    final deadline = DateTime.now().add(lockWait);
    while (true) {
      var created = false;
      try {
        file.createSync(exclusive: true);
        created = true;
      } on FileSystemException catch (_) {
        // Held by someone else.
      }
      if (created) {
        try {
          file.writeAsStringSync(token, flush: true);
        } catch (_) {
          try {
            file.deleteSync();
          } catch (_) {
            // Nothing more to do.
          }
          return null;
        }
        final timer = Timer.periodic(heartbeatEvery, (_) {
          // A stale lock may have been atomically moved aside and replaced
          // while this publisher was still doing work. Never refresh the
          // replacement owner's heartbeat through the shared lock path.
          if (!file.existsSync() || file.readAsStringSync() != token) {
            return;
          }
          try {
            file.setLastModifiedSync(DateTime.now());
          } catch (_) {
            // Lock lost: detected before the pointer switch.
          }
        });
        return _Lock(file, token, timer);
      }
      if (_isStale(file)) {
        _takeOver(file);
        continue;
      }
      if (DateTime.now().isAfter(deadline)) {
        return null;
      }
      await Future<void>.delayed(pollEvery);
    }
  }

  // ---- reading ----------------------------------------------------------

  /// Loads a known generation by id, validating its manifest and files.
  /// Used when refreshing scheduled slots without changing their content.
  Future<GenerationRef?> loadGeneration(
    String id, {
    bool verifyHashes = true,
  }) async {
    if (!_idPattern.hasMatch(id)) return null;
    return _loadDir(
      Directory('${root.path}/$id'),
      id,
      verify: verifyHashes,
    );
  }

  Future<GenerationRef?> _loadDir(
    Directory dir,
    String id, {
    required bool verify,
  }) async {
    try {
      final m = _decodeMap(
        await File('${dir.path}/manifest.json').readAsString(),
      );
      if (m == null || m['v'] != kGenerationSchema || m['id'] != id) {
        return null;
      }
      final created = m['createdAt'];
      final files = m['files'];
      if (created is! int ||
          files is! Map ||
          !files.containsKey('snapshot.json')) {
        return null;
      }
      final names = <String>{};
      for (final e in files.entries) {
        final name = e.key;
        final spec = e.value;
        if (name is! String || !_allowedFiles.contains(name) || spec is! Map) {
          return null;
        }
        final f = File('${dir.path}/$name');
        if (!f.existsSync() || f.lengthSync() != spec['size']) {
          return null;
        }
        if (verify) {
          final bytes = await f.readAsBytes();
          if (sha256.convert(bytes).toString() != spec['sha256']) {
            return null;
          }
          if (name.endsWith('.png') && !looksLikePng(bytes)) {
            return null;
          }
          if (name == 'snapshot.json' &&
              _decodeMap(utf8.decode(bytes)) == null) {
            return null;
          }
        }
        names.add(name);
      }
      return GenerationRef(id, dir, created, names);
    } catch (_) {
      return null;
    }
  }

  /// The generation the wallpaper should show: active, else previous, else
  /// the newest valid generation on disk, else null (use the legacy files).
  /// [verifyHashes] re-reads every file and checks its SHA-256.
  Future<GenerationRef?> resolveActive({bool verifyHashes = false}) async {
    final ptr = await readPointer();
    for (final key in const ['active', 'previous']) {
      final v = ptr?[key];
      if (v is String && _idPattern.hasMatch(v)) {
        final g = await _loadDir(
          Directory('${root.path}/$v'),
          v,
          verify: verifyHashes,
        );
        if (g != null) {
          return g;
        }
      }
    }
    GenerationRef? best;
    for (final id in _generationIds()) {
      final g = await _loadDir(
        Directory('${root.path}/$id'),
        id,
        verify: verifyHashes,
      );
      if (g != null && (best == null || g.createdAt > best.createdAt)) {
        best = g;
      }
    }
    return best;
  }

  // ---- publishing -------------------------------------------------------

  /// Returns the new generation id, or null if nothing was published. A null
  /// result never changes the wallpaper that is currently active.
  Future<String?> publish({
    required String snapshotJson,
    Uint8List? layer,
    Uint8List? background,
    bool activate = true,
  }) async {
    if (_decodeMap(snapshotJson) == null) {
      return null;
    }
    if (layer != null && !looksLikePng(layer)) {
      return null;
    }
    if (background != null && !looksLikePng(background)) {
      return null;
    }

    _Lock? lock;
    try {
      lock = await _acquire();
    } catch (_) {
      return null;
    }
    if (lock == null) {
      return null;
    }
    final held = lock;

    Directory? tmp;
    Directory? finalDir;
    var switched = false;
    try {
      final id = _newId();
      tmp = Directory('${root.path}/.tmp-$id');
      await tmp.create(recursive: true);

      final files = <String, Uint8List>{
        'snapshot.json': Uint8List.fromList(utf8.encode(snapshotJson)),
        'layer.png': ?layer,
        'background.png': ?background,
      };
      final specs = <String, Object?>{};
      for (final e in files.entries) {
        await File('${tmp.path}/${e.key}').writeAsBytes(e.value, flush: true);
        specs[e.key] = {
          'size': e.value.length,
          'sha256': sha256.convert(e.value).toString(),
        };
      }
      await File('${tmp.path}/manifest.json').writeAsString(
        jsonEncode({
          'v': kGenerationSchema,
          'id': id,
          'createdAt': DateTime.now().millisecondsSinceEpoch,
          'files': specs,
        }),
        flush: true,
      );

      // Validate the whole generation as it sits on disk.
      if (await _loadDir(tmp, id, verify: true) == null) {
        return null;
      }

      finalDir = Directory('${root.path}/$id');
      await tmp.rename(finalDir.path);
      tmp = null;

      final hook = beforeSwitch;
      if (hook != null) {
        await hook();
      }
      if (!held.stillOwner()) {
        return null; // Lost the lock: discard, keep the active wallpaper.
      }
      if (!activate) {
        // Keep this validated generation available for a later atomic
        // schedule/pointer switch without disturbing the currently active
        // wallpaper while a multi-slot schedule is being rebuilt.
        switched = true;
        return id;
      }

      final old = await readPointer();
      String? previous;
      for (final key in const ['active', 'previous']) {
        final v = old?[key];
        if (v is String &&
            v != id &&
            _idPattern.hasMatch(v) &&
            await _loadDir(Directory('${root.path}/$v'), v, verify: false) !=
                null) {
          previous = v;
          break;
        }
      }
      final ptrTmp = File('${root.path}/$_pointerName.tmp-${held.token}');
      await ptrTmp.writeAsString(
        jsonEncode({
          'v': kGenerationSchema,
          'active': id,
          'previous': previous,
        }),
        flush: true,
      );
      await ptrTmp.rename(_pointerFile.path); // The only visible switch.
      switched = true;

      try {
        await prune();
      } catch (_) {
        // Pruning is best effort.
      }
      return id;
    } catch (_) {
      return null;
    } finally {
      try {
        if (tmp != null && tmp.existsSync()) {
          tmp.deleteSync(recursive: true);
        }
        if (!switched && finalDir != null && finalDir.existsSync()) {
          finalDir.deleteSync(recursive: true);
        }
      } catch (_) {
        // Leftovers are removed by a later publish or prune.
      }
      held.release();
    }
  }

  /// Atomically activates an already-published generation after verifying
  /// every file. The existing active generation remains the fallback.
  Future<bool> activateExisting(String id) async {
    if (!_idPattern.hasMatch(id)) {
      return false;
    }
    _Lock? lock;
    try {
      lock = await _acquire();
    } catch (_) {
      return false;
    }
    if (lock == null) {
      return false;
    }
    final held = lock;
    try {
      final target = await _loadDir(
        Directory('${root.path}/$id'),
        id,
        verify: true,
      );
      if (target == null || !held.stillOwner()) {
        return false;
      }
      final old = await readPointer();
      if (old?['active'] == id) {
        return true;
      }
      String? previous;
      for (final key in const ['active', 'previous']) {
        final candidate = old?[key];
        if (candidate is String &&
            candidate != id &&
            _idPattern.hasMatch(candidate) &&
            await _loadDir(
                  Directory('${root.path}/$candidate'),
                  candidate,
                  verify: false,
                ) !=
                null) {
          previous = candidate;
          break;
        }
      }
      if (!held.stillOwner()) {
        return false;
      }
      final pointerTemp = File(
        '${root.path}/$_pointerName.tmp-${held.token}',
      );
      await pointerTemp.writeAsString(
        jsonEncode({
          'v': kGenerationSchema,
          'active': id,
          'previous': previous,
        }),
        flush: true,
      );
      if (!held.stillOwner()) {
        try {
          await pointerTemp.delete();
        } catch (_) {
          // A leftover temp pointer is never read as active.
        }
        return false;
      }
      await pointerTemp.rename(_pointerFile.path);
      return true;
    } catch (_) {
      return false;
    } finally {
      held.release();
    }
  }

  // ---- pruning ----------------------------------------------------------

  /// Removes only valid generations that are no longer referenced by the
  /// current auto-rotation schedule. The active and previous generations are
  /// always retained, and a grace period protects readers that already opened
  /// a generation immediately before the schedule changed.
  ///
  /// The store lock serializes cleanup with publish/activation. Unknown or
  /// malformed directories are deliberately left untouched.
  Future<int> pruneUnreferenced({
    required Set<String> keepIds,
    Duration grace = const Duration(minutes: 30),
    DateTime? now,
  }) async {
    _Lock? lock;
    try {
      lock = await _acquire();
    } catch (_) {
      return 0;
    }
    if (lock == null) return 0;
    final held = lock;
    try {
      final ptr = await readPointer();
      final keep = <String>{
        for (final id in keepIds)
          if (_idPattern.hasMatch(id)) id,
      };
      for (final key in const ['active', 'previous']) {
        final value = ptr?[key];
        if (value is String && _idPattern.hasMatch(value)) {
          keep.add(value);
        }
      }

      // Read the persisted schedule while holding the store lock as well.
      // This protects slots written by another auto-engine run after the
      // caller computed [keepIds], including a concurrent schedule refresh.
      try {
        final schedule = _decodeMap(
          await File('${root.path}/schedule.json').readAsString(),
        );
        final slots = schedule?['slots'];
        if (slots is List) {
          for (final slot in slots) {
            if (slot is! Map) continue;
            final id = slot['id'];
            if (id is String && _idPattern.hasMatch(id)) {
              keep.add(id);
            }
          }
        }
      } catch (_) {
        // A missing or malformed schedule adds no IDs; explicit keepIds and
        // the active/previous pointer remain protected.
      }

      final cutoff = (now ?? DateTime.now()).subtract(grace);
      var removed = 0;

      // A generation can be several days old while still referenced by the
      // current schedule. Its directory timestamp therefore cannot provide a
      // reader grace period when the schedule is replaced. Record the first
      // time it is observed as unreferenced and only delete it after grace.
      for (final id in keep) {
        final retired = File('${root.path}/.retired-$id');
        if (await retired.exists()) {
          try {
            await retired.delete();
          } catch (_) {
            // If deletion fails, reset the marker so a later retirement still
            // receives a full reader grace period.
            try {
              await retired.setLastModified(DateTime.now());
            } catch (_) {
              // The generation remains protected while it is in [keep].
            }
          }
        }
      }
      for (final id in _generationIds()) {
        if (keep.contains(id) || !held.stillOwner()) continue;
        final dir = Directory('${root.path}/$id');
        final generation = await _loadDir(dir, id, verify: false);
        // Never delete an unknown, incomplete, or malformed directory.
        if (generation == null) continue;
        final retired = File('${root.path}/.retired-$id');
        try {
          if (!await retired.exists()) {
            await retired.writeAsString(
              DateTime.now().toUtc().toIso8601String(),
              flush: true,
            );
            continue;
          }
          if ((await retired.lastModified()).isAfter(cutoff)) continue;
          await dir.delete(recursive: true);
          try {
            await retired.delete();
          } catch (_) {
            // A leftover marker is harmless and can be removed next time.
          }
          removed++;
        } catch (_) {
          // A later cleanup can retry without risking a referenced generation.
        }
      }

      // A crashed publish can leave a .tmp-g-* directory. It is safe to
      // remove only after the same grace period and while holding the store
      // lock; recent/in-progress work is never touched.
      // The temporary directory name is `.tmp-` followed by a valid generation ID.
      // Reuse the generation validator instead of maintaining a second pattern.
      bool isTemporaryGeneration(String name) =>
          name.startsWith('.tmp-') && _idPattern.hasMatch(name.substring(5));
      if (root.existsSync()) {
        for (final entity in root.listSync()) {
          if (entity is! Directory) continue;
          final name = p.basename(entity.path);
          if (!isTemporaryGeneration(name) || !held.stillOwner()) continue;
          try {
            if (entity.statSync().modified.isBefore(cutoff)) {
              await entity.delete(recursive: true);
              removed++;
            }
          } catch (_) {
            // Leave anything that cannot be safely inspected or removed.
          }
        }
      }
      return removed;
    } finally {
      held.release();
    }
  }

  /// Keeps the active, the previous and the newest others up to [keepCount].
  /// Only valid generations created by this store are ever removed, and only
  /// when older than [pruneGrace]. Never runs unless [pruneEnabled].
  Future<int> prune() async {
    if (!pruneEnabled) {
      return 0;
    }
    final ptr = await readPointer();
    final active = ptr?['active'];
    final previous = ptr?['previous'];
    if (active is! String ||
        await _loadDir(
              Directory('${root.path}/$active'),
              active,
              verify: false,
            ) ==
            null) {
      return 0;
    }
    final keep = <String>{active, if (previous is String) previous};
    final all = <GenerationRef>[];
    for (final id in _generationIds()) {
      final g = await _loadDir(
        Directory('${root.path}/$id'),
        id,
        verify: false,
      );
      if (g != null) {
        all.add(g);
      }
    }
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final g in all) {
      if (keep.length >= keepCount) {
        break;
      }
      keep.add(g.id);
    }
    var removed = 0;
    for (final g in all) {
      if (keep.contains(g.id)) {
        continue;
      }
      final age = DateTime.now().difference(g.dir.statSync().modified);
      if (age < pruneGrace) {
        continue;
      }
      try {
        await g.dir.delete(recursive: true);
        removed++;
      } catch (_) {
        // Skip anything that cannot be removed.
      }
    }
    return removed;
  }
}
