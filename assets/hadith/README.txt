Noor Sahih al-Bukhari data

The actual database is generated locally by:
  python3 tools/build_bukhari_db.py

It is written to content-staging/hadith/hadith.db (not bundled in the app) and remains a candidate until the
owner reviews the Unlicense and explicitly runs:
  python3 tools/confirm_bukhari_source.py --accept-unlicense

Do not add sample or test records as religious content. The Arabic source is
attributed to fawazahmed0/hadith-api. See docs/SAHIH_AL_BUKHARI_OFFLINE.md.
No Urdu or English translation is bundled by the Arabic-only importer.
