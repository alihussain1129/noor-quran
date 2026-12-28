import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_models.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/content/duas_pack_installer.dart';
import '../data/duas_providers.dart';
import 'dua_list_screen.dart';
import 'dua_detail_screen.dart';

const _adbHelp =
    'adb shell mkdir -p /sdcard/Android/data/com.noor.noor/files/duas_import\n'
    'adb push pack.json /sdcard/Android/data/com.noor.noor/files/duas_import/';

/// Offline Quranic and Prophetic supplications, installed packs and their
/// licence status. Additional packs can be imported from files obtained legally.
class DuasScreen extends ConsumerStatefulWidget {
  const DuasScreen({super.key, this.importDir});

  /// For tests; the app's import folder is used when null.
  final Directory? importDir;

  @override
  ConsumerState<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends ConsumerState<DuasScreen> {
  bool _busy = false;
  String _searchQuery = '';
  String? _note;
  List<DuasInstallResult> _results = const [];

  void _refresh() {
    ref.invalidate(duaPacksProvider);
    ref.invalidate(duaCategoriesProvider);
    ref.invalidate(duaEntriesProvider);
    ref.invalidate(duaEntryProvider);
    ref.invalidate(duaSearchProvider);
    ref.invalidate(contentRegistryProvider);
  }

  Future<void> _install() async {
    final dir = widget.importDir ?? Directory(duasImportDirPath);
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
    List<DuasInstallResult> r;
    try {
      r = await DuasPackInstaller.installFolder(
        ref.read(databaseProvider),
        dir,
        allowUncleared: !kReleaseMode,
      );
    } catch (e) {
      r = [DuasInstallResult('', false, 'Could not read the folder: $e')];
    }
    if (!mounted) return;
    _refresh();
    setState(() {
      _busy = false;
      _results = r;
      _note = r.isEmpty ? 'No .json files found in the import folder.' : null;
    });
  }

  Future<void> _remove(DuaPack pack) async {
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
    await DuasPackInstaller.remove(ref.read(databaseProvider), pack.id);
    _refresh();
  }

  String _status(DuaPack pack, List<RegistryEntry> registry) {
    RegistryEntry? e;
    for (final r in registry) {
      if (r.source.id == pack.sourceId) e = r;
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
    final categories = ref
        .watch(duaCategoriesProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <DuaCategory>[]);
    final packs = ref
        .watch(duaPacksProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <DuaPack>[]);
    final searchResults = _searchQuery.trim().isEmpty
        ? null
        : ref.watch(duaSearchProvider(_searchQuery));
    final registry = ref
        .watch(contentRegistryProvider)
        .maybeWhen(data: (v) => v, orElse: () => const <RegistryEntry>[]);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Duas & Adhkar',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Text(
            'Noor includes Quranic supplications and Prophetic duas for offline '
            'reading. Each pack shows its source and licence status; pending '
            'means available in this personal library but not cleared for '
            'public redistribution.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: NoorSpacing.md),
          TextField(
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: const InputDecoration(
              labelText: 'Search duas',
              hintText: 'Arabic, Urdu, English or source reference',
              prefixIcon: Icon(Icons.search_rounded),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          if (_searchQuery.trim().isNotEmpty)
            searchResults!.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Text('Could not search the offline dua library.'),
              data: (matches) => matches.isEmpty
                  ? const Card(
                      child: Padding(
                        padding: EdgeInsets.all(NoorSpacing.md),
                        child: Text('No matching duas found.'),
                      ),
                    )
                  : Card(
                      child: Column(
                        children: [
                          for (final entry in matches)
                            ListTile(
                              title: Text(
                                entry.title ?? entry.arabic,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text('${entry.category} · ${entry.reference ?? ''}'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => DuaDetailScreen(entry: entry),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            )
          else if (categories.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(NoorSpacing.md),
                child: Text('No duas are installed.'),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final c in categories)
                    ListTile(
                      title: Text(c.name),
                      trailing: Text(
                        '${c.count}',
                        semanticsLabel: '${c.count} duas',
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DuaListScreen(category: c.name),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (packs.isNotEmpty) ...[
            const SizedBox(height: NoorSpacing.lg),
            Text(
              'Installed packs',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NoorSpacing.sm),
            Card(
              child: Column(
                children: [
                  for (final pk in packs)
                    ListTile(
                      title: Text(pk.title),
                      subtitle: Text(
                        '${pk.sourceName} · ${_status(pk, registry)}',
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
          ],
          const SizedBox(height: NoorSpacing.lg),
          Text(
            'Import an additional dua pack',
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
              label: const Text('Import additional pack'),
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
