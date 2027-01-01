import contextlib
import hashlib
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("stage_prebuilt_asset.py")
SPEC = importlib.util.spec_from_file_location("stage_prebuilt_asset", SCRIPT)
stage = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(stage)


class StagePrebuiltAssetTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="noor-tafseer-stage-")
        self.root = Path(self.temp.name)
        self.build = self.root / "build"
        self.review = self.root / "review.json"
        self.output = self.root / "assets"
        self.build.mkdir()

        stage.BUILD = self.build
        stage.REVIEW = self.review
        stage.OUT = self.output
        stage.SOURCE_JSON = self.root / 'source.json'
        self.source_bytes = b'reviewed-source-json-bytes'
        stage.SOURCE_JSON.write_bytes(self.source_bytes)

        self.db = self.build / stage.NAME
        self.manifest = self.build / (stage.NAME + ".manifest.json")
        self.db_bytes = b"isolated-test-database-bytes"
        self.db.write_bytes(self.db_bytes)

    def tearDown(self):
        self.temp.cleanup()

    def write_review(self, approved, **overrides):
        review = {
            "format": "noor-owner-review",
            "v": 1,
            "category": "tafseer",
            "sourceId": stage.SOURCE_ID,
            "sourceName": "QuranEnc Urdu Tafsir al-Sa'di",
            "licenceName": (
                "QuranEnc conditional republication terms"
                if approved else "Pending manual review"
            ),
            "licenceUrl": stage.EXPECTED_LICENCE_URL,
            "attribution": "QuranEnc.com; Abd al-Rahman ibn Nasir al-Sa'di.",
            "updatePolicy": "Preserve the source text exactly and retain attribution.",
            "ownerPersonallyReviewed": approved,
            "acceptTerms": approved,
            "redistributionAllowed": approved,
            "offlineStorageAllowed": approved,
            "verifiedOn": "2026-11-27" if approved else None,
        }
        review.update(overrides)
        self.review.write_text(json.dumps(review), encoding="utf-8")

    def write_manifest(self, digest=None):
        manifest = {
            "packId": stage.SOURCE_ID,
            "sourceId": stage.SOURCE_ID,
            "schemaVersion": 1,
            "sourceFileSha256": hashlib.sha256(self.source_bytes).hexdigest(),
            "dbSha256": digest or hashlib.sha256(self.db_bytes).hexdigest(),
            "dbBytes": len(self.db_bytes),
            "integrityCheck": "ok",
            "blockCount": 7150,
            "emptyTextBlocks": 335,
            "uncoveredAyahCount": 0,
        }
        self.manifest.write_text(json.dumps(manifest), encoding="utf-8")

    def run_main(self):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            result = stage.main()
        return result, output.getvalue()

    def test_pending_review_refuses_without_copying(self):
        self.write_review(False)
        self.write_manifest()

        result, output = self.run_main()

        self.assertEqual(result, 1)
        self.assertIn("owner review", output)
        self.assertFalse(self.output.exists())

    def test_approved_review_and_valid_manifest_copy_files(self):
        self.write_review(True)
        self.write_manifest()

        result, output = self.run_main()

        self.assertEqual(result, 0, output)
        self.assertEqual((self.output / stage.NAME).read_bytes(), self.db_bytes)
        self.assertEqual(
            (self.output / (stage.NAME + ".manifest.json")).read_bytes(),
            self.manifest.read_bytes(),
        )

    def test_source_json_digest_must_match_the_built_database_manifest(self):
        self.write_review(True)
        self.write_manifest()
        manifest = json.loads(self.manifest.read_text(encoding="utf-8"))
        manifest["sourceFileSha256"] = "0" * 64
        self.manifest.write_text(json.dumps(manifest), encoding="utf-8")

        result, output = self.run_main()

        self.assertEqual(result, 1)
        self.assertIn("sourceFileSha256 mismatch", output)
        self.assertFalse(self.output.exists())

    def test_uncovered_ayahs_refuse_staging(self):
        self.write_review(True)
        self.write_manifest()
        manifest = json.loads(self.manifest.read_text(encoding="utf-8"))
        manifest["uncoveredAyahCount"] = 1
        self.manifest.write_text(json.dumps(manifest), encoding="utf-8")

        result, output = self.run_main()

        self.assertEqual(result, 1)
        self.assertIn("uncoveredAyahCount mismatch", output)
        self.assertFalse(self.output.exists())

    def test_corrupt_manifest_hash_refuses_without_copying(self):
        self.write_review(True)
        self.write_manifest(digest="0" * 64)

        result, output = self.run_main()

        self.assertEqual(result, 1)
        self.assertIn("dbSha256 mismatch", output)
        self.assertFalse(self.output.exists())

    def test_empty_structural_blocks_are_allowed_with_full_ayah_coverage(self):
        self.write_review(True)
        self.write_manifest()
        result, output = self.run_main()
        self.assertEqual(result, 0, output)

    def test_invalid_empty_block_count_refuses(self):
        self.write_review(True)
        self.write_manifest()
        manifest = json.loads(self.manifest.read_text(encoding="utf-8"))
        manifest["emptyTextBlocks"] = manifest["blockCount"] + 1
        self.manifest.write_text(json.dumps(manifest), encoding="utf-8")
        result, output = self.run_main()
        self.assertEqual(result, 1)
        self.assertIn("emptyTextBlocks count is outside the pack", output)
        self.assertFalse(self.output.exists())

    def test_zero_block_count_refuses_without_copying(self):
        self.write_review(True)
        self.write_manifest()
        manifest = json.loads(self.manifest.read_text(encoding="utf-8"))
        manifest["blockCount"] = 0
        manifest["emptyTextBlocks"] = 0
        self.manifest.write_text(json.dumps(manifest), encoding="utf-8")

        result, output = self.run_main()

        self.assertEqual(result, 1)
        self.assertIn("empty Tafseer database", output)
        self.assertFalse(self.output.exists())

    def test_wrong_source_or_category_cannot_authorize_staging(self):
        for field, value in (
            ("sourceId", "different_source"),
            ("category", "translation"),
        ):
            with self.subTest(field=field):
                self.write_review(True, **{field: value})
                self.write_manifest()
                result, _ = self.run_main()
                self.assertEqual(result, 1)
                self.assertFalse(self.output.exists())

    def test_incomplete_or_malformed_owner_review_is_rejected(self):
        for field, value in (
            ("offlineStorageAllowed", False),
            ("ownerPersonallyReviewed", False),
            ("verifiedOn", "2026-99-99"),
            ("licenceUrl", "https://example.com/terms"),
            ("updatePolicy", ""),
        ):
            with self.subTest(field=field):
                self.write_review(True, **{field: value})
                self.write_manifest()
                result, _ = self.run_main()
                self.assertEqual(result, 1)
                self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
