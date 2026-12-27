# Occasion-aware wallpaper policy

## Behaviour

- Ordinary Hijri dates retain the wallpaper content mode selected by the user.
- Recognised occasion dates temporarily select mixed Quran/Hadith mode for
  auto-generated wallpaper slots. This does not rewrite saved wallpaper
  settings.
- The occasion date uses the same Hijri calculation and -1/0/+1 adjustment
  as the existing wallpaper calendar.
- If no eligible Hadith source is available, the existing mixed-mode planner
  falls back to Quran content; it does not invent or substitute narrations.
- Ramadan's final ten nights use a distinct profile. Noor must not claim that
  Laylatul Qadr is certainly on one fixed date.
- 15 Sha'ban is labelled as a community observance with differing scholarly
  views. The date must not be used to present disputed narrations or rituals
  as universally established Sunnah.

## Current implementation boundary

This first implementation changes the automatic wallpaper planner's content
policy only. It does not yet provide a curated occasion-specific verse/Hadith
catalogue, a visible occasion label on the rendered wallpaper, or a guarantee
that both sources appear on the same single wallpaper image. Those require
source-verified content metadata and a deliberate multi-block renderer update.
The user's saved Quran-only/Hadith-only/mixed preference remains unchanged.

## Ramadan feature direction

The existing Ramadan screen already provides the Hijri countdown, prayer-time
based Suhoor/Iftar information, alarms and Eid date. Planned additions should
reuse those systems and add optional local-only features: Quran reading goals,
a daily worship checklist, fasting-day notes, charity/good-deed tracking, and
a last-ten-nights guide. Progress should be private, reversible and included
in Noor's encrypted database backup where practical. No worship target should
be presented as obligatory or used to shame users.


## Additional Ramadan tools

The Ramadan screen now includes a local Quran completion tracker. The reader
chooses one, two, or three khatams, sees an approximate daily juz target based
on the calendar's 29/30-day length, and manually records completed juz. This is
intentionally independent of bookmarks and does not claim to infer reading
history. The chosen target and count remain on the device.

During the final ten calendar nights, the screen also displays a short guide:
seek Laylatul Qadr across the last ten nights, with special attention to odd
nights, and includes the dua taught to Aisha (Jami' at-Tirmidhi 3513, Hasan
Sahih) plus the report to seek it in the odd nights (Sahih al-Bukhari 2017).
No fixed date is asserted.

The daily checklist remains optional and local-only. These tools are prompts,
not a measure of faith or a replacement for personal scholarly guidance.
