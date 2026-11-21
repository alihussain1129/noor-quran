#!/usr/bin/env bash
# Records the Tanzil licence review in the app, then builds and installs.
cd ~/Projects/noor || { echo "STOP: project folder not found"; exit 1; }
F=assets/quran/quran-uthmani.txt
[ -s "$F" ] || { echo "STOP: $F missing. Run: bash scripts/fetch_tanzil.sh"; exit 1; }
SHA=$(sha256sum "$F" | cut -d' ' -f1)
[ "$SHA" = "bf4f57b968d03f4131c070b1e285da9be0e0a108a21c910e872801ca273312c8" ] \
  || { echo "STOP: the file changed (sha256 $SHA). Do not record a review."; exit 1; }

echo "Terms written inside the Tanzil file:"
echo "-------------------------------------"
grep '^#' "$F" | head -n 40
echo "-------------------------------------"
echo "Also read the terms on https://tanzil.net yourself."
echo
if [ -n "$1" ]; then ans="$1"; echo "Confirmation given on the command line."; else read -r -p "To record the Tanzil licence as verified, type exactly: I VERIFIED TANZIL  > " ans; fi
ans_norm=$(echo "$ans" | tr "[:lower:]" "[:upper:]" | sed "s/^ *//;s/ *$//")
[ "$ans_norm" = "I VERIFIED TANZIL" ] || { echo "Cancelled. I received: [$ans]. Nothing was changed."; exit 1; }

cat > lib/core/content/registry_reviews.dart <<'DART'
import 'package:sqflite/sqflite.dart';

/// Licence decisions made by the project owner after reading the provider's
/// terms. Each review applies once, only to a licence still pending.
Future<void> applyRegistryReviews(Database db) async {
  await db.update(
    'content_licence',
    {
      'licence_name': 'Creative Commons Attribution 3.0',
      'licence_url': 'https://creativecommons.org/licenses/by/3.0/',
      'attribution':
          'Tanzil Quran Text (Uthmani, Version 1.1). Copyright (C) 2007-2026 Tanzil Project. tanzil.net',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
      'update_policy':
          'Text must stay verbatim. Credit the Tanzil Project, link to tanzil.net, keep the copyright notice.',
      'verification_status': 'verified',
      'verified_on': '2026-11-21',
      'notes':
          'Reviewed by the project owner from the terms inside the downloaded file (sha256 bf4f57b9...12c8) and tanzil.net.',
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_tanzil', 'licence_pending'],
  );
}
DART
echo "Review recorded in lib/core/content/registry_reviews.dart"
bash scripts/ship.sh full "feat(m3): quran text import and reader, Tanzil licence recorded"
