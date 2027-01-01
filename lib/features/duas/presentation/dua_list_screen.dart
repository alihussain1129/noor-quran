import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/duas_providers.dart';
import 'dua_detail_screen.dart';

/// The duas of one category, in the order the pack gave them.
class DuaListScreen extends ConsumerWidget {
  const DuaListScreen({super.key, required this.category});

  final String category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(duaEntriesProvider(category));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          category,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
        ),
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Could not read the duas.')),
        data: (list) => list.isEmpty
            ? const Center(child: Text('No duas in this category.'))
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: list.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 68, endIndent: 16),
                itemBuilder: (context, i) {
                  final e = list[i];
                  final title = e.title ?? e.arabic;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: NoorSpacing.md,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      radius: 19,
                      backgroundColor: Theme.of(context)
                          .colorScheme.primaryContainer,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: e.title == null ? TextDirection.rtl : null,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: e.reference == null
                        ? null
                        : Text(e.reference!, maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DuaDetailScreen(entry: e),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
