# Noor Dua Library — Editorial and verification standard

## Product requirement

The existing Dua tab is to become a built-in, searchable, category-based library of supplications from the Quran and Hadith. The library must be usable in airplane mode and its source data must live in this repository. It must not depend on a user downloading JSON packs manually.

## Scope and completeness

“Every dua” must be handled as a documented corpus, not an unsupported claim. The Quran corpus will include supplications spoken by Prophets, believers, angels and the Prophet Muhammad ﷺ where the words are actually presented as supplication in the Quran. It must be compiled by verse-level review, not only by searching for “Rabbana”.

The Hadith corpus will be compiled collection by collection. Each record must retain its collection, book/chapter where available, hadith number, Arabic matn, narrator/context, and grading with the grading authority. Include Sahih and Hasan narrations; do not silently upgrade disputed or weak reports. Repeated narrations with meaningful wording differences remain separately traceable.

The bundled library currently contains an expanded curated set (25 Quranic supplications and 16 Prophetic supplications). This is a useful offline collection, but it is not yet a claim that the complete Quran-and-Hadith corpus is finished. Completeness requires a documented verse-by-verse Quran review and collection-by-collection Hadith audit.

## Text and translation rules

- Arabic Quran text must match the app's chosen Quran text edition and exact verse boundaries.
- Arabic Hadith text must be checked against the cited collection and edition.
- English and Urdu meanings in the starter set are original Noor translations, not copied from a third-party translation.
- Transliteration is a reading aid and must not replace Arabic.
- Quran references use Surah and ayah. Hadith references use collection and exact hadith number.
- Context notes must distinguish words spoken by a Prophet, believers, angels, or quoted groups.
- A topical category (e.g. Rizq, Shifa, family) is an editorial aid, not a claim that the source promises a particular result.
- Never invent a special count, time, guaranteed outcome, or virtue without an authentic source.

## Authentication and editorial review

Before a record is marked verified:
1. Verify Arabic text against the primary Quran/Hadith text.
2. Verify exact verse/hadith reference and surrounding context.
3. Record the named hadith grading authority and wording exactly where a grade is available.
4. Have the Urdu and English meanings reviewed for accuracy and respectful wording.
5. Run duplicate, missing-reference, Arabic-empty, translation-empty and schema checks.
6. Record the reviewer and review date in the content review log.

Sahih al-Bukhari and Sahih Muslim reports are identified as such. For other collections, a grade is shown only when a cited grading authority supplies it. A website's displayed grade must be attributed to that grading authority (for example, Darussalam), not stated as a universal consensus.

## Offline and backup acceptance criteria

- The approved dataset is packaged with the Android app and installed into Noor's local SQLite database at startup or first use.
- The Dua tab reads from local SQLite only; no network is needed to browse, search, open, or copy a dua.
- Content updates are versioned in GitHub and delivered through normal app releases; no remote dependency is required for core access.
- Noor's encrypted backup includes the installed dua tables/data. Restore tests must prove that dua entries, references, translations and bookmarks survive export/import.
- Bundled assets remain recoverable from the APK and repository; backup exclusions must be explicit and tested.
- A missing or invalid bundled pack must never silently erase an existing local library.

## Current expanded offline content

- `assets/duas/quranic_duas.json`: selected Quranic supplications.
- `assets/duas/hadith_duas.json`: selected Prophetic supplications with source references.

These files are the canonical source content for this starter stage. The production offline installer is wired into startup and the library can be searched locally in Arabic, Urdu, English and references. The full corpus audit and a dedicated visible grading/context model remain subsequent work.
