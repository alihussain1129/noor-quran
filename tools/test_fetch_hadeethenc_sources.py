import sqlite3
import tempfile
import unittest
import zipfile
from pathlib import Path

from tools.fetch_hadeethenc_sources import inspect_sqlite, safe_extract_sqlite


class HadeethEncStagingTests(unittest.TestCase):
    def test_extracts_one_sqlite_and_preserves_original_archive(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            db_path = root / 'edition.sqlite'
            with sqlite3.connect(db_path) as db:
                db.execute('CREATE TABLE hadith (id TEXT PRIMARY KEY, text TEXT)')
                db.execute('INSERT INTO hadith VALUES (?, ?)', ('1', 'sample'))
            archive = root / 'edition.zip'
            with zipfile.ZipFile(archive, 'w') as zf:
                zf.write(db_path, 'nested/edition.sqlite')
            original_hash = archive.read_bytes()
            output = safe_extract_sqlite(archive, root / 'out')
            self.assertEqual(len(output), 1)
            self.assertTrue(archive.exists())
            self.assertEqual(archive.read_bytes(), original_hash)
            report = inspect_sqlite(output[0])
            self.assertEqual(report['integrity_check'], 'ok')
            self.assertEqual(report['tables']['hadith']['rows'], 1)
            self.assertIn('text', report['tables']['hadith']['columns'])

    def test_rejects_archive_with_multiple_sqlite_files(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / 'two.zip'
            with zipfile.ZipFile(archive, 'w') as zf:
                zf.writestr('a.sqlite', b'not a database')
                zf.writestr('b.db', b'not a database')
            with self.assertRaises(RuntimeError):
                safe_extract_sqlite(archive, root / 'out')

    def test_refuses_to_overwrite_existing_extracted_database(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            archive = root / 'one.zip'
            with zipfile.ZipFile(archive, 'w') as zf:
                zf.writestr('edition.sqlite', b'fixture')
            destination = root / 'out'
            destination.mkdir()
            (destination / 'edition.sqlite').write_bytes(b'user-data')
            with self.assertRaises(FileExistsError):
                safe_extract_sqlite(archive, destination)
            self.assertEqual((destination / 'edition.sqlite').read_bytes(), b'user-data')


if __name__ == '__main__':
    unittest.main()
