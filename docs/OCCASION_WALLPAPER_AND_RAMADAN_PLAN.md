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

The planner now uses a small curated Quran reference set where the connection
is direct: Ramadan (2:183, 2:185), the last ten nights (2:185 and 97:1-5),
Eid al-Fitr (2:185), Arafah (2:198), and Eid al-Adha (22:34-37). It does not
assign a special Quran verse to Islamic New Year, Ashura, or 15 Sha'ban where a
direct occasion-specific text is not established by this implementation.

Hadiths are drawn only from the installed, terms-checked source. That source
schema currently has no topic tags, so Noor does not pretend to curate
occasion-specific Hadith by guessing from text or inventing metadata. Eligible
Quran and Hadith items alternate across the planned occasion slots; both are
not yet composed together on one single wallpaper image. A visible occasion
label and a two-content renderer remain future work. The user's saved
Quran-only/Hadith-only/mixed preference remains unchanged.

## Ramadan feature direction

The existing Ramadan screen already provides the Hijri countdown, prayer-time
based Suhoor/Iftar information, alarms and Eid date. Planned additions should
reuse those systems and add optional local-only features: Quran reading goals,
a daily worship checklist, fasting-day notes, charity/good-deed tracking, and
a last-ten-nights guide. Progress should be private and reversible. The current reading-plan and daily
goal counters use local SharedPreferences and are not yet confirmed as part of
the encrypted database backup. No worship target should be presented as
obligatory or used to shame users.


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
