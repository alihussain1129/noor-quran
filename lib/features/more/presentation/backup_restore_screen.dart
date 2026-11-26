import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/backup/noor_backup_service.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/storage/prefs.dart';
import '../../hadith/data/hadith_providers.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  bool _busy = false;
  bool _restoreWasStarted = false;
  String? _status;

  Future<String?> _passwordDialog({required bool confirm}) async {
    final password = TextEditingController();
    final repeated = TextEditingController();
    String? error;
    try {
      return await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              confirm ? 'Protect your Noor backup' : 'Unlock Noor backup',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Use at least 12 characters. Noor cannot recover a forgotten backup password.',
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: password,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Backup password',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (confirm) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: repeated,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm password',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (password.text.length < 12) {
                    setDialogState(() => error = 'Use at least 12 characters.');
                    return;
                  }
                  if (confirm && password.text != repeated.text) {
                    setDialogState(() => error = 'The passwords do not match.');
                    return;
                  }
                  Navigator.pop(dialogContext, password.text);
                },
                child: Text(confirm ? 'Continue' : 'Unlock'),
              ),
            ],
          ),
        ),
      );
    } finally {
      password.dispose();
      repeated.dispose();
    }
  }

  Future<void> _createBackup() async {
    if (_busy) return;
    final password = await _passwordDialog(confirm: true);
    if (password == null || !mounted) return;
    setState(() {
      _busy = true;
      _status = 'Preparing an encrypted backup…';
    });
    try {
      await NoorBackupService.createAndExport(
        database: ref.read(databaseProvider),
        preferences: ref.read(sharedPrefsProvider),
        password: password,
      );
      if (!mounted) return;
      setState(() => _status = 'Your encrypted backup was saved.');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Encrypted Noor backup saved.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup could not be created: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_busy) return;
    final password = await _passwordDialog(confirm: false);
    if (password == null || !mounted) return;

    _restoreWasStarted = false;
    setState(() {
      _busy = true;
      _status = 'Select and verify your backup…';
    });
    try {
      final payload = await NoorBackupService.chooseAndReadBackup(
        password: password,
      );
      if (!mounted || payload == null) return;
      await NoorBackupService.validatePayload(payload);
      if (!mounted) return;

      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore this Noor backup?'),
          content: Text(
            'Backup date: ${payload.createdAt.toLocal()}\n'
            'Databases: ${payload.databaseCount}\n'
            'App files: ${payload.fileCount}\n'
            'Saved settings: ${payload.preferenceCount}\n\n'
            'Restoring replaces the current Noor data; it does not merge records. '
            'Noor first makes a private recovery copy of the current data. '
            'The app will close when restoration finishes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;

      setState(() => _status = 'Creating a recovery copy and restoring…');

      // Close the optional read-only Hadith database before replacing files.
      final hadithStore = await ref.read(hadithStoreProvider.future);
      await hadithStore?.close();
      ref.invalidate(hadithStoreProvider);

      _restoreWasStarted = true;
      final safetyPath = await NoorBackupService.restorePayload(
        payload: payload,
        database: ref.read(databaseProvider),
        preferences: ref.read(sharedPrefsProvider),
      );
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Noor restored successfully'),
          content: Text(
            'Your backup has been restored. A private recovery copy of the previous app data is retained at:\n\n$safetyPath\n\nClose Noor and open it again to load the restored data.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close Noor'),
            ),
          ],
        ),
      );
      await SystemNavigator.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = null);
      if (_restoreWasStarted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Restore needs recovery'),
            content: Text(
              'Noor could not finish the restore. The previous data has a private recovery snapshot. '
              'Close and reopen Noor so startup recovery can complete. Details: $e',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close Noor'),
              ),
            ],
          ),
        );
        await SystemNavigator.pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore was not completed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lastBackup = ref
        .watch(sharedPrefsProvider)
        .getString('noor.backup.lastCreated');
    final lastBackupDate = DateTime.tryParse(lastBackup ?? '');
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          if (!Platform.isAndroid)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(NoorSpacing.md),
                child: Text(
                  'Portable encrypted backup and restore is currently available on Android only.',
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, size: 34, color: cs.primary),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(
                    'Keep your Noor data safe',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: NoorSpacing.xs),
                  const Text(
                    'Create a password-protected backup that you can save outside Noor. '
                    'Use it after reinstalling Noor or moving to another device.',
                    style: TextStyle(height: 1.55),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: ListTile(
              leading: Icon(
                lastBackupDate == null
                    ? Icons.warning_amber_rounded
                    : Icons.verified_outlined,
                color: lastBackupDate == null ? cs.error : cs.primary,
              ),
              title: Text(
                lastBackupDate == null
                    ? 'No backup recorded on this installation'
                    : 'Last backup created',
              ),
              subtitle: Text(
                lastBackupDate == null
                    ? 'Create and export a backup before uninstalling Noor.'
                    : lastBackupDate.toLocal().toString(),
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.lock_outline_rounded, color: cs.primary),
                  title: const Text('Create encrypted backup'),
                  subtitle: const Text(
                    'Save databases, bookmarks, settings and app files',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy || !Platform.isAndroid ? null : _createBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.restore_rounded, color: cs.primary),
                  title: const Text('Restore from backup'),
                  subtitle: const Text(
                    'Choose a Noor backup file and enter its password',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy || !Platform.isAndroid ? null : _restoreBackup,
                ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: NoorSpacing.sm),
          ],
          if (_status != null)
            Text(_status!, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: NoorSpacing.md),
          Text(
            'Important: keep the backup file and its password somewhere safe and separate from your phone. '
            'If you forget the password, the encrypted backup cannot be opened. '
            'Noor does not upload your backup to a cloud account.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
          ),
        ],
      ),
    );
  }
}
