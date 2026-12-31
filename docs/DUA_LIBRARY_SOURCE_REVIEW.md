# Dua library source and review log

## Primary source indexes

- Quran text and verse context: https://quran.com/
- Hadith Arabic text, collection references and displayed grading: https://sunnah.com/
- Sunnah.com's Du'a chapter in Riyad as-Salihin (1465 onward): https://sunnah.com/riyadussalihin/16
- Example morning/evening protection dua: Sunan Ibn Majah 3871, with the page displaying Sahih (Darussalam): https://sunnah.com/ibnmajah:3871

## Review status

The bundled offline library currently contains 37 Quranic supplications and 19 Prophetic supplications. Each entry has Arabic, original Noor English and Urdu meanings, and an exact Quran verse or Hadith collection/number reference. Hadith grading text is included in the displayed reference string so it survives the current database schema. This is an expanded curated collection, not yet a claim of an exhaustive corpus; Quranic entries still require verse-by-verse completeness review and Hadith entries require collection-by-collection auditing.

## Technical status

The bundled JSON assets are included in the APK and installed into the local SQLite database at startup. The Dua screen supports offline search across Arabic, Urdu, English and source references. Manual JSON pack import remains available for additional collections. Full corpus completeness and a dedicated grade/context display model remain open editorial improvements.
