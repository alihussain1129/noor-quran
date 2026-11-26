# Applying this Noor source update safely

This archive is a source update, not an APK. The included `tools/apply_noor_update.sh`
script copies only the files changed in this update and backs up every existing
file it will replace (29 files in this follow-up update) under `~/noor-backups/` first. The Hadith database builder and first-run asset installer are included; the database itself is generated locally. It does not reset Git, delete
build output, touch app databases, or modify signing keys.

From Pop!_OS, extract the ZIP to a separate folder (not over the working project),
then run from the extracted folder:

```bash
bash tools/apply_noor_update.sh "$HOME/Projects/noor"
```

If the extracted folder is elsewhere, `cd` into that extracted folder first.
The script verifies the target's `pubspec.yaml` is the Noor app before copying.

After applying, from the project folder run:

```bash
cd "$HOME/Projects/noor" || exit 1
flutter analyze
flutter test
```

Do not build the APK until the content import and source review are complete.
