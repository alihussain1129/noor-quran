# Dua library source and review log

## Primary source indexes

- Quran text and verse context: https://quran.com/
- Hadith Arabic text, collection references and displayed grading: https://sunnah.com/
- Sunnah.com's Du'a chapter in Riyad as-Salihin (1465 onward): https://sunnah.com/riyadussalihin/16
- Example morning/evening protection dua: Sunan Ibn Majah 3871, with the page displaying Sahih (Darussalam): https://sunnah.com/ibnmajah:3871

## Review status

The checked-in starter entries carry exact verse or hadith references and original Noor English/Urdu renderings. They are not yet marked as a complete corpus. Hadith grade text is retained in the source JSON for editorial traceability; the current Dua database schema does not yet expose a dedicated grade field.

## Known technical gap

The current Dua UI describes the library as empty and relies on manually imported JSON packs. The starter JSON files are committed to GitHub but are not yet wired into the app's bundled asset installer. Do not describe the offline feature as delivered until the installer, database migration, startup integration, UI metadata and backup/restore tests are complete.
