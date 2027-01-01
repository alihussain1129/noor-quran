import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_models.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/content/tafseer_blocks_installer.dart';
import '../../../core/content/tafseer_pack_installer.dart';
import '../../quran/data/tafseer_blocks_providers.dart';
import '../../quran/data/tafseer_providers.dart';

const _adbBlocksHelp =
    'adb shell mkdir -p /sdcard/Android/data/com.noor.noor/files/tafseer_blocks_import\n'
    'adb push urdu_saadi_blocks_pack.json /sdcard/Android/data/com.noor.noor/files/tafseer_blocks_import/';

const _adbHelp =
    'adb shell mkdir -p /sdcard/Android/data/com.noor.noor/files/tafseer_import\n'
    'adb push pack.json /sdcard/Android/data/com.noor.noor/files/tafseer_import/';

/// Installed tafseer packs and their licence status. Noor bundles no tafseer.
/// A pack is installed only from a file you obtained legally.
class TafseerPacksScreen extends ConsumerStatefulWidget {
  const TafseerPacksScreen({super.key, this.importDir});

  /// For tests; the app's import folder is used when null.
  final Directory? importDir;

  @override
  ConsumerState<TafseerPacksScreen> createState() => _TafseerPacksScreenState();
}

class _TafseerPacksScreenState extends ConsumerState<TafseerPacksScreen> {
  bool _busy = false;
  String? _note;
  List<TafseerInstallResult> _results = const [];

  Future<void> _install() async {
    final dir = widget.importDir ?? Directory(tafseerImportDirPath);
    if (!dir.existsSync()) {
      setState(() {
        _note = 'Import folder not found. Create it and copy a pack file in.';
        _results = const [];
      });
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    List<TafseerInstallResult> r;
    try {
      r = await TafseerPackInstaller.installFolder(
        ref.read(databaseProvider),
        dir,
        allowUncleared: !kReleaseMode,
      );
    } catch (e) {
      r = [TafseerInstallResult('', false, 'Could not read the folder: $e')];
    }
    if (!mounted) return;
    ref.invalidate(tafseerPacksProvider);
    ref.invalidate(contentRegistryProvider);
    setState(() {
      _busy = false;
      _results = r;
      _note = r.isEmpty ? 'No .json files found in the import folder.' : null;
    });
  }

  Future<void> _installBlocks() async {
    final dir = Directory(tafseerBlocksImportDirPath);
    if (!dir.existsSync()) {
      setState(() {
        _note = 'Blocks import folder not found. Create it and copy a pack file in.';
        _results = const [];
      });
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    List<TafseerInstallResult> r;
    try {
      r = await TafseerBlocksInstaller.installFolder(
        ref.read(databaseProvider),
        dir,
        allowUncleared: !kReleaseMode,
      );
    } catch (e) {
      r = [TafseerInstallResult('', false, 'Could not read the folder: $e')];
    }
    if (!mounted) return;
    ref.invalidate(tafseerBlocksPacksProvider);
    ref.invalidate(contentRegistryProvider);
    setState(() {
      _busy = false;
      _results = r;
      _note = r.isEmpty ? 'No .json files found in the blocks folder.' : null;
    });
  }

  Future<void> _removeBlocks(TafseerBlocksPackInfo pack) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this pack?'),
        content: Text(
          '"${pack.title}" will be removed from this phone. Your licence '
          'review in the registry is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await ref.read(tafseerBlocksRepositoryProvider).remove(pack.id);
    ref.invalidate(tafseerBlocksPacksProvider);
  }

  Future<void> _remove(TafseerPack pack) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this pack?'),
        content: Text(
          '"${pack.title}" will be removed from this phone. Your licence '
          'review in the registry is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await TafseerPackInstaller.remove(ref.read(databaseProvider), pack.id);
    ref.invalidate(tafseerPacksProvider);
  }

  String _status(TafseerPack pack, List<RegistryEntry> registry) =>
      _statusById(pack.sourceId, registry);

  String _statusById(String sourceId, List<RegistryEntry> registry) {
    RegistryEntry? e;
    for (final r in registry) {
      if (r.source.id == sourceId) e = r;
    }
    final l = e?.licence;
    if (e == null || l == null) return 'Licence status unknown';
    if (e.canBundle) return 'Licence verified';
    return switch (l.status) {
      VerificationStatus.rejected => 'Licence rejected',
      VerificationStatus.verified => 'Licence verified, permissions incomplete',
      _ => 'Licence not verified',
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final packs = ref
        .watch(tafseerPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <TafseerPack>[]);
    final blockPacks = ref
        .watch(tafseerBlocksPacksProvider)
        .maybeWhen(
          data: (v) => v,
          orElse: () => const <TafseerBlocksPackInfo>[],
        );
    final registry = ref
        .watch(contentRegistryProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <RegistryEntry>[]);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tafseer packs',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Text(
            'Noor does not include any tafseer. A pack is installed only from '
            'a file you obtained legally, and only counts as cleared once its '
            'licence is verified in the registry. In release builds a pack '
            'installs only when its licence is verified.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/quran/tafseer-search'),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Search tafseer'),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          if (packs.isEmpty && blockPacks.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(NoorSpacing.md),
                child: Text('No tafseer pack is installed.'),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final bp in blockPacks)
                    ListTile(
                      title: Text(bp.title),
                      subtitle: Text(
                        '${bp.author} · ${bp.language} · typed blocks '
                        '(${bp.blockCount}) · '
                        '${_statusById(bp.sourceId, registry)}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _removeBlocks(bp),
                      ),
                    ),
                  for (final pk in packs)
                    ListTile(
                      title: Text(pk.title),
                      subtitle: Text(
                        '${pk.author} · ${pk.language} · ${_status(pk, registry)}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _remove(pk),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: NoorSpacing.lg),
          Text(
            'Install from the import folder',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          const SelectableText(
            _adbHelp,
            style: TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _busy ? null : _install,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded),
              label: const Text('Install from import folder'),
            ),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text(
            'Install a typed blocks pack',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          const SelectableText(
            _adbBlocksHelp,
            style: TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _busy ? null : _installBlocks,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Install blocks pack'),
            ),
          ),
          if (_note != null)
            Padding(
              padding: const EdgeInsets.only(top: NoorSpacing.sm),
              child: Text(_note!),
            ),
          for (final r in _results)
            Padding(
              padding: const EdgeInsets.only(top: NoorSpacing.sm),
              child: Text(
                '${r.file.isEmpty ? '' : '${r.file}: '}${r.message}',
                style: TextStyle(color: r.ok ? cs.primary : cs.error),
              ),
            ),
        ],
      ),
    );
  }
}
