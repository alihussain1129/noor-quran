# Noor Quran Foundation Content Sync Gateway

This optional self-hosted service keeps the Quran Foundation Content Sync credential off the Android app. The app downloads a validated IndoPak package from this gateway, installs it in its local database, and then reads it offline.

## Requirements

- Docker Engine and Docker Compose plugin
- An active Quran Foundation Backend/server app with the Production Content Sync read permission
- Production Client ID and Client Secret
- A strong private gateway API key

Do not use the Prelive environment for the complete Quran. Quran Foundation Prelive contains only Surahs 1 and 2; Production provides the complete 114-surah quran_core:1 resource.

## Configure

From this directory:

1. Copy .env.example to .env.
2. Put the Production Client ID and Client Secret in .env.
3. Generate a separate gateway key, for example with: openssl rand -hex 32
4. Set NOOR_SYNC_GATEWAY_API_KEY to that generated value.
5. Keep .env private. Never commit it, send it in chat, or place the Quran Foundation Client Secret in the mobile app.

Start the service:

    docker compose up -d --build

Check health:

    curl http://localhost:8787/health/live

## Endpoints

All application endpoints require the x-noor-sync-key header.

- POST /api/v1/quran/indopak/sync
  - Bootstraps quran_core:1 on first use.
  - Uses the final Content Sync token for subsequent incremental syncs.
  - Follows every returned page and fetches required snapshots.
  - Applies row mutations in sequence order.
  - Persists the new token and cache only after a complete successful sync.
  - Returns the verse count and package checksum.

- GET /api/v1/quran/indopak/snapshot
  - Returns the locally cached, complete IndoPak package.
  - Does not contact Quran Foundation.

Example:

    curl -X POST http://localhost:8787/api/v1/quran/indopak/sync \
      -H "x-noor-sync-key: YOUR_GATEWAY_KEY"

    curl http://localhost:8787/api/v1/quran/indopak/snapshot \
      -H "x-noor-sync-key: YOUR_GATEWAY_KEY"

The Compose file binds port 8787 to `127.0.0.1` by default, so the gateway is reachable only from the Docker host. Put a trusted HTTPS reverse proxy on the host and proxy to `http://127.0.0.1:8787` before connecting a phone. For a reverse proxy running in another container, use a private shared Docker network and an internal service port rather than publishing 8787 on every host interface. Do not expose port 8787 publicly; TLS and the gateway key are both required for internet access. For a local-network phone test, use the HTTPS reverse-proxy hostname and restrict the firewall to your devices.

## Offline behavior

The gateway is needed only to fetch or refresh the content. After Noor installs the package and the compatible font, Quran reading is served from the phone's local database and private font cache. The gateway and internet can then be unavailable.

The gateway stores the Content Sync checkpoint and cached Quran core snapshot in the persistent Docker volume. Back up that volume securely. The OAuth access token is held in memory only and is never written to disk or returned to the app.
