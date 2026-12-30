# Contributing to Noor Quran

Noor is designed to grow feature by feature while keeping its offline-first behavior and existing user data safe.

## Before changing code

1. Read [the architecture guide](docs/ARCHITECTURE.md) and the relevant feature documentation.
2. Inspect the current implementation and tests before editing.
3. Keep the change focused; avoid unrelated formatting, file moves, or cleanup.
4. Do not commit secrets, signing keys, local backups, generated build output, or private user data.
5. Do not add bundled Quran, Hadith, tafseer, translation, font, or wallpaper content until provenance, attribution, licence, and redistribution rights have been reviewed.

## Adding a feature

- Place feature-owned code under `lib/features/<feature_slug>/`.
- Keep app composition in `lib/app/`, cross-feature infrastructure in `lib/core/`, and genuinely shared UI in `lib/shared/`.
- Add tests under the matching `test/features/` area.
- Document offline behavior, permissions, background work, persistence, and failure states where relevant.
- Prefer existing dependencies and patterns. Add a package only when there is a concrete need.

## Data and migrations

Treat existing user data as valuable. Prefer additive migrations, test upgrades from supported prior schemas, and provide a recovery strategy. Do not silently delete, reset, or rewrite user data.

## Verification

Run the relevant focused tests while developing, then run the full project checks before a milestone or release:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test --reporter expanded
python3 -m unittest discover -s tools -p 'test_*.py' -v
```

For Android release packaging, use the repository workflow so signing is handled through protected Actions secrets. Never place signing material in the repository.

## Releases

Distributable APKs are published as GitHub Release assets. Preserve signing continuity, tag provenance, release notes, and previous public downloads. A CI build is not a substitute for physical-device verification.
