#!/usr/bin/env python3
import importlib.util, json, tempfile, unittest
from pathlib import Path
s = importlib.util.spec_from_file_location("r", Path(__file__).with_name("record_owner_review.py"))
r = importlib.util.module_from_spec(s); s.loader.exec_module(r)

class T(unittest.TestCase):
    def test_writes_review_and_refuses_without_acceptance(self):
        with tempfile.TemporaryDirectory() as d:
            kw = dict(source_id="test_src", source_name="S", licence_name="L", licence_url="U",
                      attribution="A", update_policy="P", out_dir=Path(d))
            with self.assertRaises(SystemExit): r.write_review(accepted=False, **kw)
            self.assertEqual(list(Path(d).iterdir()), [])
            p = r.write_review(accepted=True, **kw)
            j = json.loads(p.read_text())
            self.assertEqual((j["format"], j["category"], j["redistributionAllowed"]), ("noor-owner-review", "tafseer", True))
    def test_bad_id_and_missing_attribution_refused(self):
        with tempfile.TemporaryDirectory() as d:
            for bad in ({"source_id": "BAD ID"}, {"attribution": " "}):
                kw = dict(source_id="test_src", source_name="S", licence_name="L", licence_url="U",
                          attribution="A", update_policy="P", out_dir=Path(d), accepted=True); kw.update(bad)
                with self.assertRaises(SystemExit): r.write_review(**kw)
if __name__ == "__main__": unittest.main(verbosity=2)
