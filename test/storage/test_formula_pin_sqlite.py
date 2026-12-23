"""Host SQLite verification of the exact Dart repository DDL and access predicates.

This exercises the SQL statements, not the native sqflite plugin or OS lifecycle.
"""
import re
import sqlite3
import unittest
from pathlib import Path

SOURCE = (Path(__file__).resolve().parents[2] /
          "lib/features/canvas/data/canvas_repository.dart").read_text()
NOTES = re.search(r"'''\s*(CREATE TABLE canvas_notes \(.*?\))\s*'''", SOURCE, re.S).group(1)
PINS = re.search(r"'''\s*(CREATE TABLE IF NOT EXISTS note_formula_pins \(.*?\))\s*'''", SOURCE, re.S).group(1)
INDEX = re.search(r"'(CREATE INDEX IF NOT EXISTS note_formula_pins_note.*?)'", SOURCE).group(1)
LIST = re.search(r"'''\s*(SELECT p.id, p.payload, p.created_at.*?)\s*'''", SOURCE, re.S).group(1)
VISIBLE = re.search(r"where: '(id = \? AND \(owner_user_id IS NULL OR owner_user_id = \?\))'", SOURCE).group(1)
CLAIM = re.search(r"where: '(note_id = \? AND owner_user_id IS NULL)'", SOURCE).group(1)
REMOVE = re.search(r"where: '(note_id = \? AND id = \? AND owner_user_id IS \?)'", SOURCE).group(1)


class FormulaStorage(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.db.execute(NOTES)
        self.db.execute("PRAGMA user_version=4")
        self.db.execute("INSERT INTO canvas_notes(id,owner_user_id,title,strokes_json,flashcards_json,recognized_text,created_at,updated_at) VALUES ('a',NULL,'Original','[1]','[2]','F=mg',1,1)")
        self.before=self.db.execute("SELECT * FROM canvas_notes").fetchall()

    def migrate(self):
        self.db.execute(PINS)
        self.db.execute(INDEX)
        self.db.execute("PRAGMA user_version=5")

    def records(self, note, owner):
        return self.db.execute(LIST, (note,owner)).fetchall()

    def test_v4_rows_survive_additive_schema_and_note_replace(self):
        self.migrate()
        self.assertEqual(self.before, self.db.execute("SELECT * FROM canvas_notes").fetchall())
        self.db.execute("INSERT INTO note_formula_pins VALUES ('pin-a','a',NULL,'payload',100)")
        self.db.execute("INSERT OR REPLACE INTO canvas_notes(id,owner_user_id,title,strokes_json,flashcards_json,recognized_text,created_at,updated_at) VALUES ('a',NULL,'Renamed','[1]','[2]','F=mg',1,2)")
        self.assertEqual(self.records('a',None), [('pin-a','payload',100)])
        self.assertEqual(self.db.execute("SELECT strokes_json,flashcards_json FROM canvas_notes").fetchone(), ('[1]','[2]'))

    def test_guest_claim_and_account_isolation(self):
        self.migrate()
        self.db.execute("INSERT INTO note_formula_pins VALUES ('pin-a','a',NULL,'payload',100)")
        self.assertEqual(self.records('a',None), [('pin-a','payload',100)])
        self.db.execute(f"UPDATE note_formula_pins SET owner_user_id=? WHERE {CLAIM}", ('alice','a'))
        self.db.execute("UPDATE canvas_notes SET owner_user_id='alice' WHERE id='a'")
        self.assertEqual(self.records('a','alice'), [('pin-a','payload',100)])
        self.assertEqual(self.records('a',None), [])
        self.assertEqual(self.records('a','bob'), [])
        self.assertEqual(self.db.execute(f"SELECT id FROM canvas_notes WHERE {VISIBLE}", ('a','bob')).fetchall(), [])
        # If a conflicting cloud row with same id is inserted, old pins do
        # not become visible to that account and are not destroyed.
        self.db.execute("UPDATE canvas_notes SET owner_user_id='bob' WHERE id='a'")
        self.assertEqual(self.records('a','bob'), [])
        self.assertEqual(self.db.execute("SELECT owner_user_id FROM note_formula_pins").fetchone(), ('alice',))

    def test_remove_scope_and_original_note_preservation(self):
        self.migrate()
        self.db.execute("INSERT INTO note_formula_pins VALUES ('pin-a','a',NULL,'payload',100)")
        self.db.execute("INSERT INTO note_formula_pins VALUES ('pin-other','b',NULL,'else',101)")
        self.db.execute(f"DELETE FROM note_formula_pins WHERE {REMOVE}", ('a','pin-other',None))
        self.assertEqual(self.db.execute("SELECT count(*) FROM note_formula_pins").fetchone(), (2,))
        self.db.execute(f"DELETE FROM note_formula_pins WHERE {REMOVE}", ('a','pin-a',None))
        self.assertEqual(self.records('a',None), [])
        self.assertEqual(self.before, self.db.execute("SELECT * FROM canvas_notes").fetchall())
        self.assertEqual(self.db.execute("SELECT count(*) FROM note_formula_pins").fetchone(), (1,))

if __name__ == '__main__':
    unittest.main()
