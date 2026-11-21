const tanzilSourceId = 'tanzil';
const tanzilVersionId = 'tanzil_uthmani_1_1';
const tanzilAssetPath = 'assets/quran/quran-uthmani.txt';
const tanzilUthmaniSha256 =
    'bf4f57b968d03f4131c070b1e285da9be0e0a108a21c910e872801ca273312c8';
const tanzilExpectedVerses = 6236;

/// SHA-256 of the canonical ordered SQLite rows as `surah|ayah|text\n`.
/// This detects database-side text/harakah changes independently of the
/// bundled source-file checksum.
const tanzilDatabaseSha256 =
    'a0d9cd3755df1570c14a3a2c226b401ede4e4d12df44655f5873c0e1924bdd38';
