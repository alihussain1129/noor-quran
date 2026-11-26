#!/usr/bin/env python3
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "review", Path(__file__).with_name("record_owner_review.py")
)
review_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(review_module)


class ReviewTests(unittest.TestCase):
    def kwargs(self, directory):
        return dict(
            source_id="test_src",
            source_name="Test source",
            licence_name="Example licence",
            licence_url="https://example.org/terms",
            attribution="Required attribution",
            update_policy="Preserve content and attribution.",
            accepted=True,
            owner_personally_reviewed=True,
            redistribution_allowed=True,
            offline_storage_allowed=True,
            out_dir=Path(directory),
        )

    def test_requires_personal_review_and_explicit_permissions(self):
        with tempfile.TemporaryDirectory() as directory:
            kw = self.kwargs(directory)
            kw["owner_personally_reviewed"] = False
            with self.assertRaises(SystemExit):
                review_module.write_review(**kw)
            kw = self.kwargs(directory)
            kw["offline_storage_allowed"] = False
            with self.assertRaises(SystemExit):
                review_module.write_review(**kw)
            self.assertEqual(list(Path(directory).iterdir()), [])

    def test_writes_explicit_attestations(self):
        with tempfile.TemporaryDirectory() as directory:
            path = review_module.write_review(**self.kwargs(directory))
            data = json.loads(path.read_text(encoding="utf-8"))
            self.assertIs(data["ownerPersonallyReviewed"], True)
            self.assertIs(data["acceptTerms"], True)
            self.assertIs(data["redistributionAllowed"], True)
            self.assertIs(data["offlineStorageAllowed"], True)

    def test_refuses_placeholder_and_overwrite(self):
        with tempfile.TemporaryDirectory() as directory:
            kw = self.kwargs(directory)
            kw["licence_name"] = "YOUR OWN WORDS FROM TERMS"
            with self.assertRaises(SystemExit):
                review_module.write_review(**kw)
            kw = self.kwargs(directory)
            path = review_module.write_review(**kw)
            with self.assertRaises(SystemExit):
                review_module.write_review(**kw)
            kw["replace_existing"] = True
            review_module.write_review(**kw)
            self.assertTrue(list(Path(directory).glob("*.backup-*")))

    def test_invalid_source_id_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            kw = self.kwargs(directory)
            kw["source_id"] = "INVALID ID"
            with self.assertRaises(SystemExit):
                review_module.write_review(**kw)


if __name__ == "__main__":
    unittest.main(verbosity=2)
