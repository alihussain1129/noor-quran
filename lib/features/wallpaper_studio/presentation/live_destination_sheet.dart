import 'package:flutter/material.dart';

import '../data/live_destination.dart';
import '../data/live_wallpaper_channel.dart';

Future<LiveDestination?> showLiveDestinationSheet(
  BuildContext context,
  LiveWallpaperTargets targets,
) {
  return showModalBottomSheet<LiveDestination>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _LiveDestinationSheet(targets: targets),
  );
}

enum LockFallbackChoice { cancel, staticLock }

Future<LockFallbackChoice> showLiveLockFallbackNotice(
  BuildContext context,
) async {
  final choice = await showDialog<LockFallbackChoice>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Live lock screen not available'),
      content: const Text(
        'Android on this phone does not let apps apply a live wallpaper to '
        'the lock screen alone.\n\n'
        'Static image (not live): sets a still image on the lock screen. '
        'It will not animate.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, LockFallbackChoice.cancel),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, LockFallbackChoice.staticLock),
          child: const Text('Set static lock image'),
        ),
      ],
    ),
  );
  return choice ?? LockFallbackChoice.cancel;
}

Future<void> showLiveOutcomeDialog(BuildContext context, LiveOutcome outcome) {
  final (title, icon, color) = switch (outcome.kind) {
    LiveOutcomeKind.confirmed => (
      'Applied and confirmed',
      Icons.check_circle_rounded,
      Colors.green,
    ),
    LiveOutcomeKind.homeConfirmedLockUnknown => (
      'Home screen confirmed',
      Icons.check_circle_outline_rounded,
      Colors.green,
    ),
    LiveOutcomeKind.partial => (
      'Applied differently than requested',
      Icons.info_rounded,
      Colors.orange,
    ),
    LiveOutcomeKind.notApplied => (
      'Not applied',
      Icons.error_outline_rounded,
      Colors.red,
    ),
  };
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(icon, color: color, size: 36),
      title: Text(title),
      content: Text(outcome.message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

class _LiveDestinationSheet extends StatefulWidget {
  const _LiveDestinationSheet({required this.targets});

  final LiveWallpaperTargets targets;

  @override
  State<_LiveDestinationSheet> createState() => _LiveDestinationSheetState();
}

class _LiveDestinationSheetState extends State<_LiveDestinationSheet> {
  LiveDestination _selected = LiveDestination.both;

  String get _androidLine {
    final sdk = widget.targets.sdk;
    if (sdk <= 0) return 'Compatibility could not be checked on this device.';
    final name = sdk >= 33 ? 'Android ${sdk - 20}' : 'Android (API $sdk)';
    return 'This phone runs $name.';
  }

  String _description(LiveDestination d) {
    final support = liveSupportFor(d, widget.targets);
    if (support == LiveSupport.staticFallbackOnly) {
      return 'Live wallpaper cannot be set to the lock screen alone on this '
          'phone. This will set a static lock-screen image only; the home '
          'screen will remain unchanged.';
    }
    return 'In Android\u2019s dialog, choose \u201C${systemDialogChoice(d)}\u201D.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lockUnsupported =
        liveSupportFor(_selected, widget.targets) ==
        LiveSupport.staticFallbackOnly;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Where should the live wallpaper go?',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(_androidLine, style: theme.textTheme.bodySmall),
            const SizedBox(height: 14),
            _OptionCard(
              icon: Icons.lock_rounded,
              title: 'Lock screen only',
              description: _description(LiveDestination.lockOnly),
              selected: _selected == LiveDestination.lockOnly,
              onTap: () => setState(() => _selected = LiveDestination.lockOnly),
            ),
            _OptionCard(
              icon: Icons.home_rounded,
              title: 'Home screen only',
              description: _description(LiveDestination.homeOnly),
              selected: _selected == LiveDestination.homeOnly,
              onTap: () => setState(() => _selected = LiveDestination.homeOnly),
            ),
            _OptionCard(
              icon: Icons.smartphone_rounded,
              title: 'Lock screen and home screen',
              description: _description(LiveDestination.both),
              selected: _selected == LiveDestination.both,
              onTap: () => setState(() => _selected = LiveDestination.both),
            ),
            const SizedBox(height: 4),
            Text(
              'After you apply it, Noor asks Android what is really set. '
              'Opening the preview alone is never reported as success.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(context, _selected),
              child: Text(
                lockUnsupported
                    ? 'Set static lock image'
                    : 'Open Android preview',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        clipBehavior: Clip.antiAlias,
        color: selected
            ? primary.withValues(alpha: 0.08)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? primary : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: selected ? primary : null),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(description, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? primary : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
