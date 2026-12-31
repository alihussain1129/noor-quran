import { createHash, timingSafeEqual } from "node:crypto";
import { createServer } from "node:http";
import { mkdir, readFile, rename, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";

const port = Number(process.env.PORT ?? 8787);
const clientId = process.env.QF_CLIENT_ID ?? "";
const clientSecret = process.env.QF_CLIENT_SECRET ?? "";
const environment = (process.env.QF_ENV ?? "production").toLowerCase();
const gatewayKey = process.env.NOOR_SYNC_GATEWAY_API_KEY ?? "";
const dataDirectory = process.env.DATA_DIR ?? "/data";
const statePath = join(dataDirectory, "quran-core-state.json");
const resourceFilter = "quran_core:1";

if (!["production", "prelive"].includes(environment)) {
  throw new Error("QF_ENV must be production or prelive.");
}

const oauthBase = environment === "production"
  ? "https://oauth2.quran.foundation"
  : "https://prelive-oauth2.quran.foundation";
const contentRoot = environment === "production"
  ? "https://apis.quran.foundation/content"
  : "https://apis-prelive.quran.foundation/content";

let tokenCache = null;
let syncInFlight = null;

async function getToken(force = false) {
  if (!clientId || !clientSecret) {
    throw new Error("Quran Foundation server credentials are not configured.");
  }
  if (!force && tokenCache && tokenCache.expiresAt > Date.now() + 30_000) {
    return tokenCache.value;
  }

  const basic = Buffer.from(clientId + ":" + clientSecret).toString("base64");
  const body = new URLSearchParams({
    grant_type: "client_credentials",
    scope: "content.sync.read",
  });
  const response = await fetch(oauthBase + "/oauth2/token", {
    method: "POST",
    headers: {
      authorization: "Basic " + basic,
      "content-type": "application/x-www-form-urlencoded",
    },
    body,
    signal: AbortSignal.timeout(30_000),
  });
  if (!response.ok) {
    throw new Error("Quran Foundation token request failed (" + response.status + ").");
  }
  const result = await response.json();
  if (typeof result.access_token !== "string" || !Number.isFinite(result.expires_in)) {
    throw new Error("Quran Foundation returned an invalid token response.");
  }
  tokenCache = {
    value: result.access_token,
    expiresAt: Date.now() + Number(result.expires_in) * 1000,
  };
  return tokenCache.value;
}

function contentUrl(path) {
  if (typeof path !== "string" || !path.startsWith("/api/v4/")) {
    throw new Error("Quran Foundation returned an invalid Content Sync path.");
  }
  return contentRoot + path;
}

async function qfGet(path, forceToken = false) {
  const token = await getToken(forceToken);
  const response = await fetch(contentUrl(path), {
    headers: {
      "x-auth-token": token,
      "x-client-id": clientId,
      accept: "application/json",
    },
    signal: AbortSignal.timeout(120_000),
  });
  if (response.status === 401 && !forceToken) {
    tokenCache = null;
    return qfGet(path, true);
  }
  if (!response.ok) {
    throw new Error("Quran Foundation Content Sync request failed (" + response.status + ").");
  }
  return response.json();
}

async function readState() {
  try {
    return JSON.parse(await readFile(statePath, "utf8"));
  } catch (error) {
    if (error?.code === "ENOENT") {
      return { syncToken: null, records: [], syncedAt: null };
    }
    throw error;
  }
}

async function writeState(state) {
  await mkdir(dirname(statePath), { recursive: true });
  const temporary = statePath + ".tmp";
  await writeFile(temporary, JSON.stringify(state), { mode: 0o600 });
  await rename(temporary, statePath);
}

function rowIdentity(row) {
  return String(row?.record_type ?? "") + ":" + String(row?.id ?? "");
}

async function fetchSnapshot(snapshotPath) {
  const snapshot = await qfGet(snapshotPath);
  if (!Array.isArray(snapshot.records)) {
    throw new Error("Quran Foundation returned a snapshot without records.");
  }
  return snapshot.records;
}

async function applyMutation(state, mutation) {
  if (mutation.resource_group !== "quran_core" || Number(mutation.resource_id) !== 1) return;
  switch (mutation.type) {
    case "RESOURCE_CREATE":
    case "RESOURCE_INVALIDATE":
      if (!mutation.snapshot_url) {
        throw new Error("Quran Foundation omitted the required Quran core snapshot URL.");
      }
      state.records = await fetchSnapshot(mutation.snapshot_url);
      break;
    case "RESOURCE_DELETE":
      throw new Error("Quran Foundation marked quran_core:1 unavailable.");
    case "RESOURCE_UPDATE":
      break;
    case "ROW_CREATE":
    case "ROW_UPDATE": {
      if (!mutation.data || !mutation.record_type || mutation.record_key == null) {
        throw new Error("Quran Foundation returned an incomplete Quran core row mutation.");
      }
      const identity = String(mutation.record_type) + ":" + String(mutation.record_key);
      const index = state.records.findIndex((row) => rowIdentity(row) === identity);
      const nextRow = { ...mutation.data, record_type: mutation.record_type };
      if (index < 0) state.records.push(nextRow);
      else state.records[index] = nextRow;
      break;
    }
    case "ROW_DELETE": {
      const identity = String(mutation.record_type ?? "") + ":" + String(mutation.record_key ?? "");
      state.records = state.records.filter((row) => rowIdentity(row) !== identity);
      break;
    }
    default:
      throw new Error("Unsupported Content Sync mutation type: " + mutation.type);
  }
}

async function syncQuranCore() {
  if (syncInFlight) return syncInFlight;
  syncInFlight = (async () => {
    const state = await readState();
    const bootstrap = !state.syncToken;
    let nextPath = bootstrap
      ? "/api/v4/resources/sync?bootstrap=true&resources=" + encodeURIComponent(resourceFilter) + "&per_page=100"
      : "/api/v4/resources/sync?resources=" + encodeURIComponent(resourceFilter) +
        "&sync_token=" + encodeURIComponent(state.syncToken) + "&per_page=100";
    let finalToken = null;

    try {
      while (nextPath) {
        const page = await qfGet(nextPath);
        const sync = page.sync;
        if (!sync || !Array.isArray(sync.mutations)) {
          throw new Error("Quran Foundation returned an invalid Content Sync page.");
        }
        for (const mutation of sync.mutations) {
          await applyMutation(state, mutation);
        }
        finalToken = sync.next_sync_token ?? finalToken;
        nextPath = sync.has_more ? sync.next_page_url : null;
        if (sync.has_more && !nextPath) {
          throw new Error("Quran Foundation omitted next_page_url for a paginated sync.");
        }
      }
    } catch (error) {
      if (!bootstrap && String(error).includes("(410)")) {
        state.syncToken = null;
        state.records = [];
        syncInFlight = null;
        return syncQuranCore();
      }
      throw error;
    }

    if (!finalToken) throw new Error("Quran Foundation did not return a final sync token.");
    if (!state.records.some((row) => row.record_type === "word" && row.text_indopak_nastaleeq)) {
      throw new Error("The Quran core snapshot has no IndoPak Nastaleeq word text.");
    }

    const nextState = {
      syncToken: finalToken,
      records: state.records,
      syncedAt: new Date().toISOString(),
    };
    await writeState(nextState);
    return nextState;
  })().finally(() => {
    syncInFlight = null;
  });
  return syncInFlight;
}

function makeIndopakPackage(state) {
  const verses = new Map();
  for (const row of state.records) {
    if (row.record_type !== "word" || row.char_type_name === "end" || typeof row.text_indopak_nastaleeq !== "string") continue;
    const match = /^(\d{1,3}):(\d{1,3})$/.exec(String(row.verse_key ?? ""));
    if (!match || !Number.isInteger(Number(row.position))) continue;
    const surah = Number(match[1]);
    const ayah = Number(match[2]);
    if (surah < 1 || surah > 114 || ayah < 1) continue;
    const key = surah + ":" + ayah;
    const words = verses.get(key) ?? [];
    words.push({ position: Number(row.position), text: row.text_indopak_nastaleeq });
    verses.set(key, words);
  }

  const records = [];
  for (const [key, words] of verses) {
    const parts = key.split(":").map(Number);
    words.sort((a, b) => a.position - b.position);
    records.push({ surah: parts[0], ayah: parts[1], text: words.map((word) => word.text).join(" ") });
  }
  records.sort((a, b) => a.surah - b.surah || a.ayah - b.ayah);

  if (records.length !== 6236 || records.some((row) => !row.text.trim())) {
    throw new Error("IndoPak package is incomplete: found " + records.length + " of 6236 verses.");
  }

  const canonical = JSON.stringify(records);
  const checksumSha256 = createHash("sha256").update(canonical, "utf8").digest("hex");
  return {
    editionId: "qf_indopak_nastaleeq_1",
    source: "Quran Foundation Content Sync quran_core:1",
    syncedAt: state.syncedAt,
    checksumSha256,
    records,
  };
}

function authorized(request) {
  if (!gatewayKey) return false;
  const supplied = request.headers["x-noor-sync-key"];
  if (typeof supplied !== "string") return false;
  const expected = Buffer.from(gatewayKey);
  const actual = Buffer.from(supplied);
  return expected.length === actual.length && timingSafeEqual(expected, actual);
}

function send(response, status, payload) {
  response.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
  });
  response.end(JSON.stringify(payload));
}

const server = createServer(async (request, response) => {
  const url = new URL(request.url ?? "/", "http://" + (request.headers.host ?? "localhost"));
  if (request.method === "GET" && url.pathname === "/health/live") {
    return send(response, 200, { status: "ok" });
  }
  if (!authorized(request)) return send(response, 401, { error: "Gateway authentication failed." });

  try {
    if (request.method === "POST" && url.pathname === "/api/v1/quran/indopak/sync") {
      const state = await syncQuranCore();
      const pack = makeIndopakPackage(state);
      return send(response, 200, {
        status: "synced",
        syncedAt: state.syncedAt,
        verseCount: pack.records.length,
        checksumSha256: pack.checksumSha256,
      });
    }
    if (request.method === "GET" && url.pathname === "/api/v1/quran/indopak/snapshot") {
      const state = await readState();
      if (!state.syncToken || !Array.isArray(state.records) || state.records.length === 0) {
        return send(response, 409, { error: "No Content Sync snapshot is installed. Run sync first." });
      }
      return send(response, 200, makeIndopakPackage(state));
    }
    return send(response, 404, { error: "Not found." });
  } catch (error) {
    return send(response, 502, {
      error: error instanceof Error ? error.message : "Content Sync failed.",
    });
  }
});

server.listen(port, "0.0.0.0", () => {
  console.log("Noor Quran Foundation sync gateway listening on port " + port + ".");
});
