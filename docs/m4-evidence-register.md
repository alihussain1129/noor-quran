# M4 evidence register (2026-11-21)

Status key: V = verified from the primary source; U = unverified or third-party
claim only; X = blocked / open.

| Requirement | Source | Verification | Implementation | Remaining blocker |
|---|---|---|---|---|
| Tanzil text licence (CC BY 3.0, verbatim, credit) | Terms in downloaded file, tanzil.net | V (owner review, sha256 bf4f57b9...12c8) | Registry verified; installer checks checksum | none |
| Tanzil has no Indo-Pak text | tanzil.net docs (types: Uthmani, Simple) | V | Edition registered as Uthmani | none |
| Font bundling conditions | api-docs.quran.foundation font-rendering + Developer Terms | V (read 2026-11-21) | Registered as licence_pending; loader written; font not bundled | Owner confirms active Developer Console account |
| Font version and file | font-rendering page; downloaded file sha256 4c8f002e...ddff5 (335,984 bytes) | V (downloaded, TrueType) | Hash stored in registry | Glyph coverage unchecked (needs synced text) |
| text_indopak_nastaleeq works only with that font | font-rendering page | V | Strict loader, no-fallback style | Visual check on device |
| Offline copy only via Content Sync; no prepackaged DB | Developer Terms 3.1 | V | Nothing from QF bundled | none |
| 7-day sync rule | Developer Terms 3.1 | V | sync_policy (due at 6d, overdue at 7d) | none |
| quran_core:1 counts (114/6236/83665/30/60/240) | Content Sync getting-started | V (documented), not checked live | Validator + applier | Live snapshot needs credentials |
| Prelive quran_core is incomplete (surahs 1-2) | Content Sync getting-started | V | Validator rejects partial snapshots | none |
| Mobile apps get no Content scope; token needs client secret | Manual Authentication page | V | No auth code written | Enquiry to QF (draft ready, not yet sent) |
| Device-side sync permitted without backend | none found | X | none | QF reply |
| Mushaf 6 = IndoPak 15-line (610 pp), 7 = 16-line (548 pp) | QF page-layout guide; QUL layout list names print publishers | U for edition provenance | Not implemented; UI must say flowing text | QF confirmation + snapshot check |
| Urdu translation source and rights | not researched | X | none | Research (M5) |
| Bayan-ul-Quran source and rights | App store listings credit Markazi Anjuman Khuddam ul Quran Lahore; no public licence for third-party bundling found | U (second-hand) | None: nothing bundled | Official contact, then written permission (M6) |
| Tanzil translation terms: non-commercial only; other use needs translator or publisher permission | Tanzil terms as quoted by the OPUS mirror (not yet read on tanzil.net) | U (second-hand) | None: no translation bundled | Read terms on tanzil.net |
| Maududi Urdu (Tanzil): source edition | not found | X | None | Compare against a printed edition |
| Maududi Urdu: rights holder and redistribution permission | not found | X | None | Primary-source check, then written request |
