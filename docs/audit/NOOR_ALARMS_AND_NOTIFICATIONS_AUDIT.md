# Alarms and notifications

**Status key:** READ = I read the code. EXECUTED = I ran it and saw the result. NOT EXAMINED = not looked at. FIXED = changed in this patch, not yet run on a device.

| Item | Status | Notes |
|---|---|---|
| Rolling schedule builder (prayer_alarm_scheduler.dart) | READ | Builds up to 370 days; Ramadan suhoor/iftar marked ring:true. |
| Native scheduler (PrayerAlarmScheduler.kt) | READ | Arms one alarm at a time; falls back to inexact when exact is denied. |
| Ringing service (RamadanAlarmService.kt) | READ, FIXED | Invalid or deleted tone URI used to ring silently. Now tries the chosen tone, then the phone default alarm, then any default sound, then posts the backup-channel notification. |
| Permission flow (MainActivity.kt) | READ, FIXED | When POST_NOTIFICATIONS was requested, the schedule was dropped. It is now kept and armed when the user grants; a cancel clears it. |
| Boot receiver and manifest | READ, FIXED | Added MY_PACKAGE_REPLACED so an app update re-arms the alarm. |
| Per-prayer sound, offsets, custom alarms, snooze, iftar lead time | READ | Not present. Only one global ring switch, one prayer tone, one Ramadan tone and a suhoor lead time. |
| Behaviour on a real phone (Doze, OEM battery limits, full-screen intent) | NOT EXAMINED | Needs a device. |
| Kotlin compile of the edited files | NOT EXAMINED | No Kotlin or Android toolchain in this session. Run `flutter build apk --debug`. |
