# Noor Quran architecture

This guide describes the current repository boundaries and the conventions to follow as Noor grows. It is intentionally evolutionary: new features should fit the existing structure without requiring a large rewrite or premature abstraction.

## High-level boundaries

```text
lib/
  app/          App composition: startup, router, shell, theme, design system
  core/         Cross-feature infrastructure and shared policies
  features/     Independently understandable product capabilities
  shared/       Small reusable UI components shared by multiple features
assets/         Bundled content, fonts, and visual resources
backend/        Optional self-hosted supporting services
tool/           Project checks, release validation, Quran metadata generators
tools/          Content import, source review, build, validation, and staging
scripts/        Retained project shell workflows and historical helpers
test/           Automated tests
docs/           Maintained guides, specifications, and audit records
```

## Responsibilities

### `lib/app/`

Owns application composition: startup, navigation, app shell, global theme/design tokens, and locale setup. Keep feature business rules out of the app shell. The router may connect features, but should not become a place to implement their workflows.

### `lib/core/`

Owns infrastructure and policies that multiple features need, including database access/migrations, storage, backup/restore, localization, fonts, content handling, and optional synchronization.

Only move code into `core` when it is truly cross-feature infrastructure or a shared policy. A helper used by one feature should normally remain inside that feature.

### `lib/features/<feature>/`

Each product capability owns its UI and feature-specific data access/state. Existing feature folders use areas such as `data/`, `presentation/`, and, where useful, `audio/`.

For a new feature:
1. Create a focused folder under `lib/features/<feature_slug>/`.
2. Keep feature-specific models, repositories, providers, services, and persistence adapters inside that feature.
3. Put screens and widgets in `presentation/`.
4. Add a `domain/` layer only when meaningful business rules or use cases justify it; do not create empty layers just for symmetry.
5. Keep public interactions with other features narrow and explicit.
6. Add tests under a matching `test/features/` path.

Feature slugs should be stable, lowercase, and use underscores only where the existing Dart folder convention requires them.

### `lib/shared/`

Use for small presentation components reused by more than one feature. Do not use it as a general dumping ground for unrelated helpers or feature-specific widgets.

### Assets and content

- `assets/fonts/` contains bundled font files.
- `assets/wallpapers/` contains bundled wallpaper backgrounds and their catalog/manifest.
- `assets/quran/`, `assets/hadith/`, `assets/duas/`, and `assets/content/` contain app content and content packs.
- `tools/content_sources/` contains source material used by content preparation workflows; it is not a general application runtime folder.

Before adding or updating content, verify its provenance, attribution, redistribution rights, format, integrity, and offline behavior. Never remove or regenerate a content database simply because it is large.

### Project tooling

- `tool/` contains project-level checks, release validation, and generators for Quran metadata. See [tool/README.md](../tool/README.md) before running these commands.
- `tools/` contains content preparation, source review, import, validation, and staging workflows. See [tools/README.md](../tools/README.md).
- `scripts/` contains retained shell workflows. Some are historical and may be tied to old workspace paths; read [scripts/README.md](../scripts/README.md) before use.

Keep these responsibilities explicit rather than mixing project checks, content preparation, and historical shell workflows. Do not move or remove source data or scripts until their references and current use have been checked.

### Backend and optional services

Keep optional self-hosted services under `backend/`, with their own README, configuration example, and validation. The app must continue to handle already-installed offline content when an optional service is unavailable.

### Tests

- App composition/navigation tests belong under `test/app/`.
- Shared infrastructure tests belong under `test/core/`.
- Product behavior tests belong under `test/features/`.
- Content/tooling tests belong beside the relevant tool or under the established tooling test location.

Prefer tests that assert observable behavior and important invariants. Keep fixtures deterministic and avoid depending on live network services in ordinary unit tests.

## Rules for future growth

1. **Feature-first ownership:** a feature owns its screens, state, repositories, and feature-only models.
2. **Shared only after reuse:** do not extract abstractions based on hypothetical future reuse.
3. **Stable boundaries:** avoid importing another feature's internal implementation directly. Expose a small interface or move a genuinely shared capability to core only when needed.
4. **Offline-first:** new features must state what works offline, what needs network access, and how failure is presented.
5. **Content integrity:** content changes require source and licence review, validation, and tests appropriate to the format.
6. **No secrets in source:** credentials, keystores, signing properties, and private tokens belong in secure local configuration or GitHub Actions secrets.
7. **No generated build output in Git:** build products, caches, local backups, and temporary staging files should remain ignored.
8. **Avoid premature infrastructure:** introduce a new package, service, database, background queue, or abstraction only when a concrete requirement justifies it.
9. **Preserve user data:** migrations must be additive and tested; destructive data changes require explicit review and a recovery plan.
10. **Keep release provenance:** distributable APKs belong in GitHub Releases, not committed into the source tree. Preserve signing continuity and release notes.

## When to reorganize

Reorganize a folder only when it has a real navigation or ownership problem, not merely because it has many files. Before moving files, search for imports, asset paths, workflow references, scripts, documentation links, and test fixtures. Make moves in a focused commit and run the full analysis/test workflow afterward.
