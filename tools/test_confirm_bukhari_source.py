#!/usr/bin/env python3
"""Tests for tools/confirm_bukhari_source.py using synthetic fixtures only."""
import importlib.util, json, sqlite3, tempfile, unittest
from pathlib import Path

HERE = Path(__file__).parent
def load(name):
    spec = importlib.util.spec_from_file_location(name, HERE / f"{name}.py")
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); return m
build = load("build_bukhari_db"); confirm = load("confirm_bukhari_source")


class ConfirmTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.db = Path(self.tmp.name) / "hadith.db"
        data = {"metadata": {"sections": {"1": "B"}},
                "hadiths": [{"hadithnumber": i, "text": f"synthetic {i}",
                             "reference": {"book": 1, "hadith": i}} for i in range(1, 6001)]}
        build.build_database(json.dumps(data).encode(), "fixture://x", self.db)

    def tearDown(self): self.tmp.cleanup()

    def meta(self):
        c = sqlite3.connect(self.db); m = dict(c.execute("SELECT key,value FROM meta")); c.close(); return m

    def backups(self): return list(Path(self.tmp.name).glob("hadith.db.*.bak"))

    def test_requires_flag(self):
        with self.assertRaises(SystemExit): confirm.confirm(self.db, False)
        self.assertEqual(self.meta()["termsConfirmed"], "false")
        self.assertEqual(self.backups(), [])

    def test_confirms_fixes_note_and_backs_up(self):
        confirm.confirm(self.db, True)
        m = self.meta()
        self.assertEqual(m["kind"], "verified"); self.assertEqual(m["termsConfirmed"], "true")
        self.assertNotIn("before confirmation", m["licenceNote"])
        self.assertNotIn("owner review required", m["licence"])
        self.assertEqual(len(self.backups()), 1)

    def test_idempotent_no_second_backup_or_change(self):
        confirm.confirm(self.db, True)
        before = confirm.sha256_file(self.db)
        confirm.confirm(self.db, True)
        self.assertEqual(confirm.sha256_file(self.db), before)
        self.assertEqual(len(self.backups()), 1)

    def test_repairs_already_confirmed_db_keeping_acceptance_record(self):
        c = sqlite3.connect(self.db)
        c.executemany("INSERT OR REPLACE INTO meta VALUES(?,?)", [
            ("termsConfirmed", "true"), ("kind", "verified"),
            ("ownerLicenceAcceptance", "orig"), ("ownerLicenceAcceptedUtc", "2026-11-01 00:00:00")])
        c.commit(); c.close()
        confirm.confirm(self.db, True)
        m = self.meta()
        self.assertEqual(m["ownerLicenceAcceptance"], "orig")
        self.assertEqual(m["ownerLicenceAcceptedUtc"], "2026-11-01 00:00:00")
        self.assertNotIn("before confirmation", m["licenceNote"])

    def test_wrong_collection_refused_untouched(self):
        c = sqlite3.connect(self.db); c.execute("UPDATE meta SET value='X' WHERE key='collection'"); c.commit(); c.close()
        h = confirm.sha256_file(self.db)
        with self.assertRaises(SystemExit): confirm.confirm(self.db, True)
        self.assertEqual(confirm.sha256_file(self.db), h); self.assertEqual(self.backups(), [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
