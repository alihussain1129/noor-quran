# IndoPak Nastaleeq integration

## Current implementation

- The bundled Tanzil Uthmani Quran remains the default and is never overwritten.
- Migration 12 adds a separate verse table keyed by script edition.
- IndoPak is registered as a distinct Quran Foundation edition.
- The local installer validates all 6,236 verse positions, rejects duplicates and missing verses, verifies a SHA-256 checksum, and replaces the edition in one transaction.
- The official Quran Foundation IndoPak Nastaleeq TTF can be downloaded on demand, checksum-verified, stored in app-private storage, and loaded again at startup without network access.
- The reader only enables IndoPak when both its complete text and the matching font are installed.

## Official resource requirements

Use the quran_core:1 Content Sync resource for Quran text. Its snapshot contains canonical verse records and word records; the word records expose text_indopak_nastaleeq, verse_key, position, and character type. Do not create a permanent offline copy from ordinary Content API verse responses.

The compatible font is:

- Version: indopak-nastaleeq-waqf-lazim-v4.2.1
- Official TTF: https://verses.quran.foundation/fonts/quran/hafs/nastaleeq/indopak/indopak-nastaleeq-waqf-lazim-v4.2.1.ttf
- SHA-256: 4c8f002e7538ef6351ac676eb0f2c1708ecd17f6f8a5fc4a19dbc8eaf4dddff5

Quran Foundation permits font caching/bundling when the Developer Console account is active and Quran Foundation is credited. The font must not be distributed separately from the app.

## Self-hosted Content Sync gateway

A self-hosted Node.js gateway is included at backend/quran-foundation-sync-gateway. It uses the Content Sync client-credentials flow and the content.sync.read scope. The Flutter app connects to it over HTTPS using a separate gateway access key. The Quran Foundation client secret stays on the gateway server only. The gateway:

1. Keep QF_CLIENT_ID and QF_CLIENT_SECRET in server environment configuration only.
2. Obtain and cache OAuth Client Credentials tokens; never log tokens or credentials.
3. Bootstrap and incrementally sync quran_core:1, following every page and fetching required snapshots before saving the final sync token.
4. Apply mutations in sequence order and retain the last valid snapshot if any page or snapshot fails.
5. Return a validated IndoPak package to the app over HTTPS.
6. Allow the app to install the package locally and continue reading when both the gateway and internet are unavailable.

Use Production for the complete 114-surah dataset. Prelive contains only Surahs 1 and 2 and cannot satisfy the complete Quran package requirement.

## Deployment still required

The app-side storage, installer, reader selection, font download, gateway client, and self-hosted gateway source are in place. IndoPak text remains unavailable in the selector until the gateway is deployed with the private Production credentials, a first Content Sync run succeeds, and the complete package is installed on the phone. This is intentional: the app must never display partial or unverified Quran text.