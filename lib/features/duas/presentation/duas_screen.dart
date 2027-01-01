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

// The three destinations keep reading, installed content and pack management
// separate without changing the offline content model.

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

  Widget _browseTab(
    ColorScheme cs,
    List<DuaCategory> categories,
    AsyncValue<List<DuaEntry>>? searchResults,
  ) => ListView(
    padding: const EdgeInsets.all(NoorSpacing.md),
    children: [
      Text(
        'Explore Quranic and Prophetic supplications from your installed offline packs.',
        style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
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
              ? const _DuaEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No matching duas',
                  subtitle: 'Try another word or reference.',
                )
              : Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    for (final entry in matches)
                      ListTile(
                        title: Text(entry.title ?? entry.arabic,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${entry.category} · ${entry.reference ?? ''}'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => DuaDetailScreen(entry: entry),
                          ),
                        ),
                      ),
                  ]),
                ),
        ),
      else if (categories.isEmpty)
        const _DuaEmptyState(
          icon: Icons.menu_book_outlined,
          title: 'Your dua library is empty',
          subtitle: 'Install a dua pack from My Library or Import.',
        )
      else
        ...categories.asMap().entries.map((item) {
          final category = item.value;
          return Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: NoorSpacing.sm,
                  vertical: 3,
                ),
                leading: Icon(
                  Icons.auto_stories_outlined,
                  color: cs.primary,
                ),
                title: Text(
                  category.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${category.count} duas'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DuaListScreen(category: category.name),
                  ),
                ),
              ),
              if (item.key != categories.length - 1)
                const Divider(height: 1, indent: 52),
            ],
          );
        }),
    ],
  );

  Widget _libraryTab(
    ColorScheme cs,
    List<DuaPack> packs,
    List<RegistryEntry> registry,
  ) => ListView(
    padding: const EdgeInsets.all(NoorSpacing.md),
    children: [
      Text('Installed content',
          style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
      const SizedBox(height: NoorSpacing.md),
      if (packs.isEmpty)
        const _DuaEmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'No installed packs',
          subtitle: 'Import a legally obtained pack to build your offline library.',
        )
      else
        ...packs.map((pack) => Card(
          margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
          child: ListTile(
            leading: const Icon(Icons.library_books_outlined),
            title: Text(pack.title),
            subtitle: Text('${pack.sourceName}\n${_status(pack, registry)}'),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: 'Remove pack',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _remove(pack),
            ),
          ),
        )),
    ],
  );

  Widget _importTab(ColorScheme cs) => ListView(
    padding: const EdgeInsets.all(NoorSpacing.md),
    children: [
      const _DuaEmptyState(
        icon: Icons.file_download_outlined,
        title: 'Add an offline dua pack',
        subtitle: 'Only import content you are legally permitted to use. Source and licence information stays attached to each pack.',
      ),
      const SizedBox(height: NoorSpacing.md),
      const Text('1. Create the import folder'),
      const SizedBox(height: NoorSpacing.xs),
      SelectableText(_adbHelp,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
      const SizedBox(height: NoorSpacing.md),
      FilledButton.icon(
        onPressed: _busy ? null : _install,
        icon: _busy
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.install_mobile_rounded),
        label: Text(_busy ? 'Importing…' : 'Import pack files'),
      ),
      if (_note != null) ...[
        const SizedBox(height: NoorSpacing.md),
        Text(_note!, style: TextStyle(color: cs.error)),
      ],
      for (final result in _results)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            result.ok ? Icons.check_circle_outline : Icons.error_outline,
            color: result.ok ? cs.primary : cs.error,
          ),
          title: Text(result.file.isEmpty ? result.message : result.file),
          subtitle: result.file.isEmpty ? null : Text(result.message),
        ),
    ],
  );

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

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Duas & Adhkar',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.menu_book_outlined), text: 'Browse'),
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'My Library'),
              Tab(icon: Icon(Icons.add_to_drive_outlined), text: 'Import'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _browseTab(cs, categories, searchResults),
            _libraryTab(cs, packs, registry),
            _importTab(cs),
          ],
        ),
      ),
    );
  }
}


class _DuaEmptyState extends StatelessWidget {
  const _DuaEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 34, color: cs.primary),
          const SizedBox(height: NoorSpacing.sm),
          Text(title, textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: NoorSpacing.xs),
          Text(subtitle, textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
        ],
      ),
    );
  }
}
