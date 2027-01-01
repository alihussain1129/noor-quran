import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';

import '../data/tafseer_inline.dart';
import '../data/translation_settings.dart';
import '../data/translation_providers.dart';

/// Height the switches need when used as an AppBar bottom.
const double readerSwitchesHeight = 56;

/// Two independent ON/OFF pills shown under the reader AppBar.
/// Tarjuma and Tafseer never change each other.
class ReaderContentSwitches extends ConsumerWidget {
  const ReaderContentSwitches({
    super.key,
    required this.accent,
    required this.text,
    required this.muted,
  });

  final Color accent;
  final Color text;
  final Color muted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tarjuma = ref.watch(tarjumaVisibleProvider);
    final tafseer = ref.watch(tafseerInlineProvider.select((s) => s.enabled));
    final hasTranslations = ref.watch(translationPacksProvider).maybeWhen(
      data: (packs) => packs.isNotEmpty,
      orElse: () => false,
    );
    return SizedBox(
      height: readerSwitchesHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: Row(
          children: [
            if (hasTranslations)
              Expanded(
                child: _Pill(
                  switchKey: const Key('tarjuma-switch'),
                  icon: Icons.menu_book_outlined,
                  label: AppLocalizations.of(context).readerTranslations,
                  on: tarjuma,
                  accent: accent,
                  text: text,
                  muted: muted,
                  onChanged: (v) => unawaited(
                    ref.read(tarjumaVisibleProvider.notifier).set(v),
                  ),
                ),
              ),
            if (hasTranslations) const SizedBox(width: 10),
            Expanded(
              child: _Pill(
                switchKey: const Key('tafseer-switch'),
                icon: Icons.auto_stories_outlined,
                label: AppLocalizations.of(context).readerTafseer,
                on: tafseer,
                accent: accent,
                text: text,
                muted: muted,
                onChanged: (v) => unawaited(
                  ref.read(tafseerInlineProvider.notifier).setEnabled(v),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.switchKey,
    required this.icon,
    required this.label,
    required this.on,
    required this.accent,
    required this.text,
    required this.muted,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final String label;
  final bool on;
  final Color accent;
  final Color text;
  final Color muted;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? accent.withValues(alpha: 0.12) : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: (on ? accent : muted).withValues(alpha: 0.45)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onChanged(!on),
        child: Padding(
          padding: const EdgeInsets.only(left: 12, right: 6),
          child: Row(
            children: [
              Icon(icon, size: 18, color: on ? accent : muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                on ? 'ON' : 'OFF',
                style: TextStyle(
                  color: on ? accent : muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 2),
              SizedBox(
                width: 44,
                height: 28,
                child: FittedBox(
                  child: Switch(
                    key: switchKey,
                    value: on,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: onChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
