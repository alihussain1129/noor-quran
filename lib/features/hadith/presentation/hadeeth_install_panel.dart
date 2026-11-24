import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/content/tafseer_pack_installer.dart'
    show TafseerInstallResult;
import '../data/hadeeth_installer.dart';
import '../data/hadeeth_providers.dart';

const _adbHelp =
    'adb shell mkdir -p /sdcard/Android/data/com.noor.noor/files/hadeethenc_import\n'
    'adb push hadeethenc.db /sdcard/Android/data/com.noor.noor/files/hadeethenc_import/';

/// Shown where no hadith file is installed. Installs the HadeethEnc database
/// from the app's import folder, gated by the content registry.
class HadeethInstallPanel extends ConsumerStatefulWidget {
  const HadeethInstallPanel({super.key});

  @override
  ConsumerState<HadeethInstallPanel> createState() =>
      _HadeethInstallPanelState();
}

class _HadeethInstallPanelState extends ConsumerState<HadeethInstallPanel> {
  bool _busy = false;
  List<TafseerInstallResult> _results = const [];

  Future<void> _install() async {
    setState(() => _busy = true);
    List<TafseerInstallResult> r;
    try {
      final dest = p.join(await getDatabasesPath(), hadeethDbFileName);
      r = await HadeethInstaller.installFromFolder(
        ref.read(databaseProvider),
        Directory(hadeethImportDirPath),
        dest,
        allowUncleared: !kReleaseMode,
      );
    } catch (e) {
      r = [TafseerInstallResult('', false, 'Could not install: $e')];
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _results = r;
    });
    ref.invalidate(hadeethStoreProvider);
    ref.invalidate(contentRegistryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: NoorSpacing.md),
        const SelectableText(
          _adbHelp,
          style: TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
        const SizedBox(height: NoorSpacing.sm),
        FilledButton.icon(
          onPressed: _busy ? null : _install,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded),
          label: const Text('Install HadeethEnc database'),
        ),
        for (final r in _results)
          Padding(
            padding: const EdgeInsets.only(top: NoorSpacing.sm),
            child: Text(
              r.message,
              textAlign: TextAlign.center,
              style: TextStyle(color: r.ok ? cs.primary : cs.error),
            ),
          ),
      ],
    );
  }
}
