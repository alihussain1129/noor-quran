# Noor offline-first content contract

## Product requirement

Noor must remain useful with airplane mode enabled. Network access is an optional content-acquisition and refresh path, never a runtime requirement for reading or using content that is already installed.

The app must read from local storage first. A refresh runs in the background and must never blank, replace, or make the last valid local copy unavailable while a request is pending or failing.

## Offline behavior by area

| Area | Required offline behavior | Optional online behavior |
|---|---|---|
| Quran reader | Installed Arabic script, translations, bookmarks, reading position, reading plans, and installed tafseer remain readable. | Download/sync additional approved script editions, translations, tafseer, and corrections. |
| Audio | Every completed audio download remains playable locally; word-timing metadata is local with its exact recording identity. | Search, stream, and download recitations; check for updated catalog/timing metadata. |
| Prayer | Calculate prayer times locally from saved coordinates, date, timezone, and calculation settings; alarms and reminders use local scheduling. | Obtain location once with permission, refresh location/timezone data, and optionally verify calculation settings. |
| Wallpapers | Built-in, gallery-imported, and successfully downloaded images remain available; automatic rotation and occasion rules run locally. | Search and download licensed images and optional new wallpaper packs. |
| Islamic libraries | Installed duas, Hadith, and other licensed packs remain searchable and readable. | Discover, download, validate, and install additional packs. |
| Personal data | Settings, bookmarks, progress, preferences, downloads, and user imports remain local and are included in backup where supported. | Optional encrypted backup/export or user-configured sync; never require an account for core offline use. |

## Storage and installation rules

1. Treat the local database and app-private files as the runtime source of truth for installed content.
2. Keep built-in assets available on first launch without network access.
3. Download to a temporary file or staging database. Validate format, size, checksum, source identity, edition, coverage, and licence before installation.
4. Install transactionally. Update the active version only after all validation succeeds.
5. Retain the last valid installed version until its replacement is fully installed. A failed or cancelled download must not damage it.
6. Persist download progress and allow retry/cancel. Never mark a partial file as installed.
7. Show which content is installed, available to download, currently downloading, needs refresh, or failed to refresh.
8. Provide per-item deletion and a clear storage-usage view. Never silently remove a user's downloaded audio, wallpapers, imports, or reading data to make room.
9. Back up user data and installed content where the backup format and source terms permit. Preserve source attribution and licence metadata with imported content.
10. Do not fetch from the network merely to open a reader, display a downloaded wallpaper, play a completed audio download, or calculate prayer times.

## Quran Foundation-specific requirements

- Never embed a confidential Content API client secret in the Android application.
- Quran Foundation Content APIs require a backend/server integration for confidential Content API requests. A mobile public client with PKCE is not a substitute for Content API credentials.
- For resources supported by Content Sync, obtain and maintain the offline copy through Content Sync, not by converting ordinary Content API responses into a permanent database.
- Apply incremental changes and perform the next Content Sync at least every seven days when connectivity to Quran Foundation permits. If offline for longer, continue serving the last valid local copy and sync promptly when connectivity returns.
- Content Sync is not blanket permission to distribute a prepackaged database in the APK. Bundled content must have its own explicit redistribution permission.
- Font and Mushaf image bundling/caching have their own terms and attribution requirements. Do not treat font permission as permission to bundle Quran text.
- Keep the existing Tanzil Uthmani edition intact. Do not label it Indo-Pak or silently substitute a different script/font.
- Indo-Pak Nastaleeq must only become selectable after its exact text edition, compatible font, edition mapping, licence, and integrity checks are installed and verified.

## Network architecture

The Flutter app must not contain a Quran Foundation confidential secret. Any Quran Foundation Content Sync integration must call a trusted backend/sync gateway that owns the confidential credentials and performs the upstream Content Sync protocol. The gateway may be self-hosted or otherwise explicitly configured by the app owner; it must not become a mandatory Noor-operated central service for unrelated offline features.

The app stores the resulting permitted local copy and reads it without contacting the gateway. If the gateway or upstream provider is unavailable, previously installed content remains available.

Other sources remain independent: audio providers, Wikimedia Commons wallpapers, prayer-time/location providers, and optional content catalogues may be contacted directly where their terms and API security permit. Completed downloads are retained locally.

## Implementation sequence

1. Audit every feature's current local persistence, download validation, and network-at-open behavior.
2. Build one content inventory/status surface over the existing registry and download stores; do not duplicate existing feature screens.
3. Standardize safe download staging, checksum validation, cancellation, retry, atomic install, and preservation of the previous valid version.
4. Integrate source-specific sync adapters. Quran Foundation Content Sync is separate from ordinary audio/wallpaper downloads.
5. Add offline-mode tests that disable network access after installation and verify reader, audio, prayer alarms, wallpaper rotation, and installed libraries.
6. Add upgrade/restore tests to verify downloaded content and metadata survive app updates and backup/restore.
7. Keep any feature requiring external credentials or source-owner approval visibly pending; never fake a successful sync or licence review.

## Verified upstream references

- Quran Foundation Content Sync offline cache patterns: https://api-docs.quran.foundation/docs/tutorials/content-sync/offline-cache-patterns/
- Quran Foundation Content Sync getting started: https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/
- Quran Foundation Developer Terms: https://api-docs.quran.foundation/legal/developer-terms/
- Content API OAuth2 quickstart: https://api-docs.quran.foundation/docs/quickstart/
- Manual Content API authentication: https://api-docs.quran.foundation/docs/quickstart/manual-authentication/
