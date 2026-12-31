# Occasion-aware wallpaper policy

## Behaviour

- Ordinary Hijri dates retain the wallpaper content mode selected by the user.
- Every scheduled wallpaper slot throughout a recognised occasion displays
  exactly one item: either one Quran Ayat or one Hadith, never both together.
- The occasion temporarily overrides Quran-only, Hadith-only, or mixed
  preference. The saved preference is not changed and automatically resumes
  on ordinary dates.
- When both eligible sources are installed, occasion slots alternate between
  Quran and Hadith using a stable slot counter, so rebuilding the schedule
  does not change an already planned prayer-time wallpaper.
- If one source is unavailable, the planner uses the eligible source rather
  than inventing or substituting text.
- With a saved prayer location, the planner switches Hijri occasion dates at
  Maghrib, so an occasion begins on its Islamic evening as well as its daylight
  prayer slots. Without a location, it falls back to the calendar's civil
  midnight date. The same -1/0/+1 Hijri adjustment is applied.
- If no eligible Hadith source is available, the existing mixed-mode planner
  falls back to Quran content; it does not invent or substitute narrations.
- Ramadan's final ten nights use a distinct profile. Noor must not claim that
  Laylatul Qadr is certainly on one fixed date.
- 15 Sha'ban is labelled as a community observance with differing scholarly
  views. The date must not be used to present disputed narrations or rituals
  as universally established Sunnah.

## Current implementation boundary

The planner uses curated Quran references: Ramadan (2:183, 2:185), the last
ten nights (2:185 and 97:1-5), Eid al-Fitr (2:185), Arafah (2:198), and
Eid al-Adha (22:34-37). It also uses contextual reminders for Islamic New Year
(59:18, reflection on deeds), Ashura (10:90, the rescue of Bani Israel), and
15 Sha'ban (39:53, Allah's mercy). These contextual verses do not establish a
special status for those dates or prescribe any associated ritual.

Hadiths are drawn only from the installed, terms-checked Sahih al-Bukhari
source and filtered by source-issued Hadith IDs whose chapter/topic directly
matches the occasion. Current mappings are Ramadan (1901, 1902), the last ten
nights (2017, 2018), Eid al-Fitr (952, 953), Eid al-Adha (968), and Ashura
(2002, 2004). These IDs are the source's stable hadithnumber values, not
invented local identifiers. Where this Bukhari source has no directly related
record, the planner uses the curated Quran reminder instead; it does not
substitute an unrelated Hadith. The Day of Arafah uses Quran 2:198 because
this installed collection does not provide the relevant Arafah fasting report.
15 Sha'ban uses a general mercy verse only, and no special-night Hadith is
assigned because the observance and its specific narrations are disputed.

Eligible Quran and occasion-filtered Hadith items alternate across scheduled
slots. A single wallpaper never combines the two.
A visible occasion label remains future work. The user's saved
Quran-only/Hadith-only/mixed preference remains unchanged.

## Ramadan feature direction

The Ramadan screen retains its existing Hijri countdown, prayer-time based
Suhoor/Iftar information, alarms and Eid date, and now adds an optional Quran
reading target (one to three khatams), a daily worship checklist, a private
fasting journal, and a last-ten-nights guide. Charity and kindness are included
as optional daily goals. Progress is private, local-first and reversible.

The reading-plan, daily-goal, fasting-status and fasting-note values use
SharedPreferences. The backup service exports supported SharedPreferences
values (including the integer, boolean and string values used by these
features) into the encrypted backup, and restore writes them back. The backup
archive test covers the Ramadan reading-plan, daily-goal and fasting-journal
keys. No worship target is presented as obligatory or used to shame users.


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

The daily checklist and fasting journal remain optional and local-only. The
fasting journal stores a daily status and a short optional note; it does not
calculate missed fasts or judge the reason for a status. Charity and kindness
are included as an optional daily goal. These tools are prompts,
not a measure of faith or a replacement for personal scholarly guidance.


## Hadith reference checks

The occasion Hadith IDs were checked against the collection's standard
Sahih al-Bukhari numbering and chapter context:

- Ramadan: [1901](https://sunnah.com/bukhari:1901) (fasting Ramadan with faith
  and seeking reward) and [1902](https://sunnah.com/bukhari:1902) (the
  Prophet's generosity during Ramadan).
- Last ten nights: [2017](https://sunnah.com/bukhari:2017) and
  [2018](https://sunnah.com/bukhari:2018).
- Eid al-Fitr: [952](https://sunnah.com/bukhari:952) and
  [953](https://sunnah.com/bukhari:953).
- Eid al-Adha: [968](https://sunnah.com/bukhari:968).
- Ashura: [2002](https://sunnah.com/bukhari:2002) and
  [2004](https://sunnah.com/bukhari:2004).

The app still displays the Arabic source record and its source reference;
this mapping does not add unlicensed translations.
