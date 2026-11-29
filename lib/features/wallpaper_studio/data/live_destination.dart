import 'live_wallpaper_channel.dart';

enum LiveDestination { lockOnly, homeOnly, both }

enum LiveSupport {
  /// Noor opens Android's preview and the destination is picked in Android's
  /// own dialog.
  viaSystemDialog,

  /// Android gives apps no way to apply a live wallpaper to the lock screen
  /// alone on this version.
  staticFallbackOnly,
}

LiveSupport liveSupportFor(LiveDestination d, LiveWallpaperTargets t) {
  switch (d) {
    case LiveDestination.homeOnly:
    case LiveDestination.both:
      return LiveSupport.viaSystemDialog;
    case LiveDestination.lockOnly:
      return t.perScreenKnown
          ? LiveSupport.viaSystemDialog
          : LiveSupport.staticFallbackOnly;
  }
}

/// The row to tap in Android's own "Set wallpaper" dialog.
String systemDialogChoice(LiveDestination d) => switch (d) {
  LiveDestination.homeOnly => 'Home screen',
  LiveDestination.both => 'Home screen and lock screen',
  LiveDestination.lockOnly => 'Lock screen',
};

enum LiveOutcomeKind {
  confirmed,
  partial,
  homeConfirmedLockUnknown,
  notApplied,
}

class LiveOutcome {
  const LiveOutcome(this.kind, this.message);
  final LiveOutcomeKind kind;
  final String message;
}

/// Compares what was requested with what Android reports afterwards.
/// Opening the preview is never treated as success.
LiveOutcome verifyLiveOutcome(
  LiveDestination requested,
  LiveWallpaperTargets after,
) {
  const notApplied = LiveOutcome(
    LiveOutcomeKind.notApplied,
    'Android does not report Noor as your live wallpaper, so nothing was '
    'applied. The preview may have been closed without setting it.',
  );
  final home = after.home;

  if (!after.perScreenKnown) {
    if (!home) return notApplied;
    return switch (requested) {
      LiveDestination.homeOnly => const LiveOutcome(
        LiveOutcomeKind.homeConfirmedLockUnknown,
        'Live wallpaper confirmed on the home screen. This Android version '
        'cannot report the lock screen, so Noor cannot say whether it is '
        'also there.',
      ),
      LiveDestination.both => const LiveOutcome(
        LiveOutcomeKind.homeConfirmedLockUnknown,
        'Live wallpaper confirmed on the home screen. You asked for both '
        'screens, but this Android version cannot report the lock screen. '
        'Check your lock screen to be sure.',
      ),
      LiveDestination.lockOnly => const LiveOutcome(
        LiveOutcomeKind.notApplied,
        'A live wallpaper on the lock screen alone is not supported on this '
        'Android version.',
      ),
    };
  }

  final lock = after.lock == true;
  if (!home && !lock) return notApplied;
  return switch (requested) {
    LiveDestination.homeOnly =>
      home && !lock
          ? const LiveOutcome(
              LiveOutcomeKind.confirmed,
              'Live wallpaper confirmed on the home screen only.',
            )
          : home
          ? const LiveOutcome(
              LiveOutcomeKind.partial,
              'Live on the home screen, but Android also applied it to the '
              'lock screen.',
            )
          : const LiveOutcome(
              LiveOutcomeKind.partial,
              'Android applied it to the lock screen only, not the home '
              'screen.',
            ),
    LiveDestination.both =>
      home && lock
          ? const LiveOutcome(
              LiveOutcomeKind.confirmed,
              'Live wallpaper confirmed on the home screen and the lock '
              'screen.',
            )
          : home
          ? const LiveOutcome(
              LiveOutcomeKind.partial,
              'Live on the home screen only. The lock screen was not '
              'applied.',
            )
          : const LiveOutcome(
              LiveOutcomeKind.partial,
              'Live on the lock screen only. The home screen was not '
              'applied.',
            ),
    LiveDestination.lockOnly =>
      lock && !home
          ? const LiveOutcome(
              LiveOutcomeKind.confirmed,
              'Live wallpaper confirmed on the lock screen only.',
            )
          : lock
          ? const LiveOutcome(
              LiveOutcomeKind.partial,
              'Live on the lock screen, but Android also applied it to the '
              'home screen.',
            )
          : const LiveOutcome(
              LiveOutcomeKind.partial,
              'Applied to the home screen, not the lock screen.',
            ),
  };
}
