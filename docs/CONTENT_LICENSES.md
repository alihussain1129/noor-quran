# Content license and redistribution review

**Status: incomplete; no blanket approval is asserted.**

- Tanzil Quran text: bundled; confirm and preserve the exact current Tanzil terms, attribution and modification restrictions in the release package.
- QuranEnc translations: bundled Urdu Junagarhi and English Noor International Center packs; preserve provider attribution and verify the exact pack terms/version for redistribution.
- Sahih al-Bukhari Arabic: the new builder uses the `ara-bukhari` edition from `fawazahmed0/hadith-api`. Its repository exposes an Unlicense file, and the API licensing notes explicitly state that the served Arabic text matches this Unlicense dataset. The builder keeps the database as `candidate` / `termsConfirmed=false`; the owner must review and explicitly confirm before the app shows it. Preserve attribution, exact source URL, retrieval timestamp and SHA-256. This source provides Arabic; it does not provide the desired Urdu translation.
- Sahih al-Bukhari Urdu/English: no translation is bundled by the Arabic importer. The API licensing page says its English translations are copyrighted and are not served. Urdu translation rights and a stable source-ID join must be confirmed separately before import.
- HadeethEnc.com: it publishes separate Arabic, Urdu and English Hadith-encyclopedia datasets and republication conditions. The user's local staging command downloaded those files, but they are not a complete Sahih al-Bukhari translation and must not be relabelled or merged as Bukhari. Preserve exact content, source/publisher, version metadata, update obligations and no-inappropriate-advertising condition. The exact downloaded editions and cross-language ID mapping still require review; no HadeethEnc data is bundled.
- Urdu Tafsir al-Sa'di: QuranEnc has an official Urdu edition page at https://quranenc.com/en/browse/urdu_saadi. Its conditional republication terms require unchanged content, QuranEnc/publisher attribution, version and transcript metadata, reporting notes, keeping current with the latest edition, and no inappropriate advertising. No pack is bundled; catalogue version, complete coverage and app registry review remain pending.
- Bayan-ul-Quran and Tafhim-ul-Quran: not bundled; redistribution rights for the exact editions are not verified. QuranEnc also publishes Tafseer editions under its conditional republication terms; an exporter is available, but each exact edition must be checked and reviewed before release.
- Dua packs: none bundled; source/license unknown until a specific pack is selected.

Mark any unknown dataset license as **UNKNOWN / NOT VERIFIED**. Keep source attribution and notices. This document is an engineering provenance note, not legal advice.
