#!/usr/bin/env python3
"""Offline tests for the Sahih al-Bukhari SQLite builder; fixture text is synthetic."""
import importlib.util
import json
import sqlite3
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).with_name('build_bukhari_db.py')
spec = importlib.util.spec_from_file_location('build_bukhari_db', MODULE_PATH)
module = importlib.util.module_from_spec(spec)
assert spec and spec.loader
spec.loader.exec_module(module)

CONFIRM_PATH = Path(__file__).with_name('confirm_bukhari_source.py')
confirm_spec = importlib.util.spec_from_file_location('confirm_bukhari_source', CONFIRM_PATH)
confirm_module = importlib.util.module_from_spec(confirm_spec)
assert confirm_spec and confirm_spec.loader
confirm_spec.loader.exec_module(confirm_module)


class BukhariBuilderTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='noor-bukhari-test-')
        self.output = Path(self.tmp.name) / 'hadith.db'

    def tearDown(self):
        self.tmp.cleanup()

    def fixture(self):
        # Synthetic fixture strings only; never ship as religious content.
        return json.dumps({
            'metadata': {'sections': {'1': 'Synthetic Book One'}},
            'hadiths': [
                {'hadithnumber': 1, 'text': ' حَدَّثَنَا نَصٌّ تَجْرِيبِيٌّ ',
                 'reference': {'book': 1, 'hadith': 1}},
                {'hadithnumber': 2, 'text': 'نص تجريبي ثانٍ',
                 'reference': {'book': 1, 'hadith': 2},
                 'chapter_title': 'Synthetic Chapter', 'narrator': 'Synthetic narrator'},
            ],
        }, ensure_ascii=False).encode()

    def test_preserves_arabic_ids_references_and_candidate_gate(self):
        result = module.build_database(self.fixture(), 'fixture://synthetic', self.output)
        self.assertEqual(result['records'], 2)
        db = sqlite3.connect(self.output)
        row = db.execute('SELECT id,book,hno,ar,chapter_title,narrator,grade,grade_source FROM hadith ORDER BY sort LIMIT 1').fetchone()
        self.assertEqual(row[0:4], ('1', 1, 1, 'حَدَّثَنَا نَصٌّ تَجْرِيبِيٌّ'))
        self.assertIsNone(row[4])
        self.assertIsNone(row[5])
        self.assertEqual(row[6], 'Sahih')
        self.assertIn('inclusion', row[7])
        meta = dict(db.execute('SELECT key,value FROM meta'))
        self.assertEqual(meta['termsConfirmed'], 'false')
        self.assertEqual(meta['kind'], 'candidate')
        self.assertEqual(json.loads(meta['books_json'])['1'], 'Synthetic Book One')
        self.assertEqual(db.execute('PRAGMA integrity_check').fetchone()[0], 'ok')
        db.close()

    def test_zero_and_invalid_references_remain_unplaced(self):
        data = {
            'metadata': {'sections': {'1': 'Synthetic Book One'}},
            'hadiths': [
                {'hadithnumber': 101, 'text': 'نص تجريبي أول',
                 'reference': {'book': 0, 'hadith': 0}},
                {'hadithnumber': 102, 'text': 'نص تجريبي ثان',
                 'reference': {'book': 0, 'hadith': 7}},
                {'hadithnumber': 103, 'text': 'نص تجريبي ثالث',
                 'reference': {'book': 1, 'hadith': 0}},
                {'hadithnumber': 104, 'text': 'نص تجريبي رابع',
                 'reference': {'book': 1, 'hadith': 4}},
                {'hadithnumber': 105, 'text': 'نص تجريبي خامس',
                 'reference': {'hadith': 8}},
            ],
        }
        module.build_database(
            json.dumps(data, ensure_ascii=False).encode(),
            'fixture://synthetic',
            self.output,
        )
        db = sqlite3.connect(self.output)
        rows = db.execute(
            'SELECT id,book,hno,book_source FROM hadith ORDER BY sort'
        ).fetchall()
        db.close()

        self.assertEqual(rows, [
            ('101', None, None, None),
            ('102', None, None, None),
            ('103', 1, None, 'reference'),
            ('104', 1, 4, 'reference'),
            ('105', None, None, None),
        ])

    def test_optional_chapter_and_narrator_are_imported_only_if_present(self):
        module.build_database(self.fixture(), 'fixture://synthetic', self.output)
        db = sqlite3.connect(self.output)
        row = db.execute('SELECT chapter_title,narrator FROM hadith WHERE id="2"').fetchone()
        self.assertEqual(row, ('Synthetic Chapter', 'Synthetic narrator'))
        db.close()

    def test_refuses_to_overwrite_existing_database(self):
        self.output.write_bytes(b'preserve-me')
        with self.assertRaises(FileExistsError):
            module.build_database(self.fixture(), 'fixture://synthetic', self.output)
        self.assertEqual(self.output.read_bytes(), b'preserve-me')

    def test_duplicate_source_ids_are_rejected_without_leaving_output(self):
        data = json.loads(self.fixture())
        data['hadiths'][1]['hadithnumber'] = 1
        with self.assertRaises(ValueError):
            module.build_database(json.dumps(data, ensure_ascii=False).encode(), 'fixture://synthetic', self.output)
        self.assertFalse(self.output.exists())

    def test_owner_confirmation_requires_explicit_acceptance_and_valid_corpus(self):
        data = {
            'metadata': {'sections': {'1': 'Synthetic Book'}},
            'hadiths': [
                {'hadithnumber': i, 'text': f'synthetic arabic text {i}',
                 'reference': {'book': 1, 'hadith': i}}
                for i in range(1, 6001)
            ],
        }
        module.build_database(json.dumps(data).encode(), 'fixture://synthetic', self.output)
        with self.assertRaises(SystemExit):
            confirm_module.confirm(self.output, False)
        self.assertEqual(confirm_module.confirm(self.output, True), 6000)
        db = sqlite3.connect(self.output)
        meta = dict(db.execute('SELECT key,value FROM meta'))
        db.close()
        self.assertEqual(meta['termsConfirmed'], 'true')
        self.assertEqual(meta['kind'], 'verified')


if __name__ == '__main__':
    unittest.main(verbosity=2)
