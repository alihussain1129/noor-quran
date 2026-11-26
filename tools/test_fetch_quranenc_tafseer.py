"""Offline unit tests for the QuranEnc Tafseer pack exporter helpers."""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).with_name("fetch_quranenc_tafseer.py")
SPEC = importlib.util.spec_from_file_location("noor_fetch_quranenc_tafseer", SCRIPT)
assert SPEC and SPEC.loader
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class ExporterHelperTests(unittest.TestCase):
    def test_surah_ayah_counts_match_the_quran_structure(self):
        self.assertEqual(len(MODULE.SURAH_AYAHS), 114)
        self.assertEqual(sum(MODULE.SURAH_AYAHS), 6236)
        self.assertEqual(MODULE.SURAH_AYAHS[0], 7)
        self.assertEqual(MODULE.SURAH_AYAHS[-1], 6)

    def test_safe_id_normalizes_source_keys(self):
        self.assertEqual(MODULE.safe_id("Urdu-Saadi v1"), "urdu_saadi_v1")

    def test_safe_id_rejects_too_short_identifier(self):
        with self.assertRaises(ValueError):
            MODULE.safe_id("x")

    def test_as_int_accepts_source_numeric_strings(self):
        self.assertEqual(MODULE.as_int("114", "surah"), 114)
        self.assertEqual(MODULE.as_int(1, "surah"), 1)

    def test_as_int_rejects_boolean_and_float(self):
        with self.assertRaises(ValueError):
            MODULE.as_int(True, "surah")
        with self.assertRaises(ValueError):
            MODULE.as_int(1.5, "surah")

    def test_unwraps_api_result_envelope(self):
        self.assertEqual(MODULE.unwrap({"result": [1, 2]}), [1, 2])
        self.assertEqual(MODULE.unwrap([1, 2]), [1, 2])
        self.assertEqual(MODULE.unwrap({"tafsirs": [1, 2]}), [1, 2])
        self.assertEqual(MODULE.unwrap({"data": [1, 2]}), [1, 2])
        self.assertEqual(
            MODULE.unwrap({"result": {"tafsirs": [1, 2]}}),
            {"tafsirs": [1, 2]},
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
