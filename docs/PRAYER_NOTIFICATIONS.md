# Prayer-time notifications

Noor schedules the five prayer times (Fajr, Dhuhr, Asr, Maghrib and Isha) from
the location and calculation settings already stored on the device. Sunrise is
not scheduled.

## Runtime behaviour

- Flutter calculates a rolling 370-day list whenever the user enables alerts,
  changes prayer method/madhab/location, or opens Noor.
- Android stores that list in private app preferences and arms only the next
  alarm. The receiver displays the notification and advances to the next time.
- A boot receiver restores the next pending alarm after device restart.
- If Android exact-alarm access is unavailable, Noor uses an inexact idle alarm;
  Android may deliver it later than the calculated prayer time.
- Notification permission is required on Android 13 and newer.
- The schedule is local-only. No location or prayer settings are uploaded.

## Device verification still required

1. Grant notification permission when Android asks.
2. Enable Prayer time notifications on the Prayer screen after setting location.
3. Confirm a notification appears for a near-future test time.
4. Close Noor and verify the next alert still arrives.
5. Restart the phone and verify the next alert is restored.
6. Test with exact-alarm access allowed and denied to confirm the inexact fallback.

The Android system and device vendor may apply battery restrictions. This feature
must be validated on the target phone before describing it as verified.
