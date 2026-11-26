#!/usr/bin/env python3
import importlib.util, json, sqlite3, tempfile, unittest
from pathlib import Path
H = Path(__file__).parent
def load(n):
    s = importlib.util.spec_from_file_location(n, H / f"{n}.py"); m = importlib.util.module_from_spec(s); s.loader.exec_module(m); return m
build = load("build_bukhari_db"); imp = load("import_bukhari_translation")

class T(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory(); d = Path(self.t.name)
        self.db = d / "h.db"; self.src = d / "t.json"
        ar = {"metadata": {}, "hadiths": [{"hadithnumber": i, "text": f"ar {i}", "reference": {"book": 1, "hadith": i}} for i in range(1, 101)]}
        build.build_database(json.dumps(ar).encode(), "fixture://x", self.db)
    def tearDown(self): self.t.cleanup()
    def write(self, nums):
        self.src.write_text(json.dumps({"hadiths": [{"hadithnumber": i, "text": f"tr {i}"} for i in nums]}))
    def args(self, **k):
        a = dict(db_path=self.db, source=self.src, lang="en", attribution="A", licence_note="L", accepted=True); a.update(k); return a
    def test_joins_by_exact_number_and_enables(self):
        self.write(range(1, 101)); r = imp.import_translation(**self.args())
        self.assertEqual(r["matched"], 100)
        c = sqlite3.connect(self.db)
        self.assertEqual(c.execute("SELECT en FROM hadith WHERE id='7'").fetchone()[0], "tr 7")
        self.assertEqual(dict(c.execute("SELECT key,value FROM meta"))["en_enabled"], "true")
    def test_refuses_without_acceptance_or_notes(self):
        self.write(range(1, 101))
        for bad in ({"accepted": False}, {"attribution": ""}, {"licence_note": " "}):
            with self.assertRaises(SystemExit): imp.import_translation(**self.args(**bad))
        c = sqlite3.connect(self.db); self.assertIsNone(c.execute("SELECT en FROM hadith WHERE id='1'").fetchone()[0])
    def test_refuses_mismatched_numbering(self):
        self.write(range(500, 600))
        with self.assertRaises(SystemExit): imp.import_translation(**self.args())
if __name__ == "__main__": unittest.main(verbosity=2)
